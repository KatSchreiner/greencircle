import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/features/location/models/stay.dart';
import 'package:greencircle/core/theme/app_colors.dart';

/// Выбор дня в карточке истории
enum _DayTab { today, yesterday }

/// Минимальная длительность, чтобы интервал считался «местом, где был».
/// Незрелые места (меньше этого порога) всё равно показываются в списке
/// как «сейчас», чтобы интерфейс не выглядел зависшим
const _minStayDuration = Duration(minutes: 5);

/// Контент нижней панели.
/// Пока участник выбран, панель никогда не пустая:
/// в свёрнутом состоянии показывает компактную шапку,
/// в раскрытом — статус «сейчас» (только на «Сегодня»),
/// список мест с интервалами «с … до …» и кнопкой перехода к большой карте.
///
/// Места группируются по всей истории, поэтому стоянка через полночь
/// («дома с 21:00 до 08:00») — одно место: на «Вчера» виден её вечерний
/// кусок, на «Сегодня» — утренний.
/// Если центр места лежит внутри зоны — показывается имя зоны,
/// иначе строка геокодера.
/// В списке мест показываются созревшие стоянки от 5 минут,
/// а текущее незрелое место — сразу, с меткой «сейчас».
/// Контент НЕ прокручивается сам — скроллит внешний
/// CustomScrollView панели.
class MemberSheetContent extends StatefulWidget {
  const MemberSheetContent({
    super.key,
    required this.repository,
    required this.isPlacingZone,
    required this.openMemberIndex,
    required this.selectedMemberIndex,
    required this.memberPoint,
    required this.onSelectMember,
    this.historyPoints = const [],
    this.stays = const [],
  });

  final FamilyRepository repository;
  final bool isPlacingZone;

  /// Полностью раскрытая карточка (вторая ступень и выше)
  final int? openMemberIndex;

  /// Выбранный участник — шапка видна даже на свернутой панели
  final int? selectedMemberIndex;

  final LatLng? memberPoint;
  final void Function(int index)? onSelectMember;

  /// История участника за всё время, от старых к новым.
  /// Фильтрацию по дню панель делает сама
  final List<HistoryPoint> historyPoints;

  /// Места, где участник стоял от 5 минут — для меток на большой карте
  final List<Stay> stays;

  @override
  State<MemberSheetContent> createState() => _MemberSheetContentState();
}

class _MemberSheetContentState extends State<MemberSheetContent> {
  _DayTab _selectedDay = _DayTab.today;

  FamilyRepository get repository => widget.repository;
  List<HistoryPoint> get historyPoints => widget.historyPoints;
  List<Stay> get stays => widget.stays;

  @override
  Widget build(BuildContext context) {
    if (widget.isPlacingZone) {
      return _buildHint('Коснись карты, чтобы поставить зону');
    }

    final openIndex = widget.openMemberIndex;
    if (openIndex != null && openIndex < repository.members.length) {
      return _buildMemberCard(
          context, repository.members[openIndex], openIndex);
    }

    final collapsedIndex = widget.selectedMemberIndex;
    if (collapsedIndex != null && collapsedIndex < repository.members.length) {
      return _buildCollapsedHeader(
        repository.members[collapsedIndex],
        collapsedIndex,
      );
    }

    return const SizedBox.shrink();
  }

  // --- Места по дням ---------------------------------------------------------

  DateTime get _selectedDate {
    final now = DateTime.now();
    return switch (_selectedDay) {
      _DayTab.today => now,
      _DayTab.yesterday => now.subtract(const Duration(days: 1)),
    };
  }

  /// Места выбранного дня: спаны истории, пересекающие этот день.
  /// Стоянка через полночь показывается на обеих вкладках:
  /// на «Вчера» — вечерний кусок, на «Сегодня» — утренний.
  /// Границы, попавшие в полночь, подписываются как 00:00 / 23:59.
  /// Свежие — сверху.
  /// Текущий незрелый спан (меньше 5 минут) тоже попадает в список
  /// сразу — иначе после переезда список минуту-другую выглядит
  /// так, будто не заметил смену адреса
  List<_DayPlace> get _dayPlaces {
    final day = _selectedDate;
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final spans = _groupedHistory(historyPoints);
    final result = <_DayPlace>[];

    for (final span in spans) {
      final overlaps = span.end.timestamp.isAfter(dayStart) &&
          span.start.timestamp.isBefore(dayEnd);
      if (!overlaps) {
        continue;
      }

      final clippedStart = span.start.timestamp.isBefore(dayStart)
          ? dayStart
          : span.start.timestamp;
      final clippedEnd =
      span.end.timestamp.isAfter(dayEnd) ? dayEnd : span.end.timestamp;

      final duration = clippedEnd.difference(clippedStart);
      if (duration < _minStayDuration) {
        continue;
      }

      result.add(_DayPlace(
        span: span,
        start: clippedStart,
        end: clippedEnd,
        startsBeforeDay: span.start.timestamp.isBefore(dayStart),
        endsAfterDay: span.end.timestamp.isAfter(dayEnd),
      ));
    }

    // Текущее место — самый свежий спан, если он сегодня и ещё
    // не созрел: показываем сразу, без ожидания 5 минут.
    // Конец интервала — «прямо сейчас», участник всё ещё там.
    // Если спан уже созрел, он выше попал в список как обычное
    // место — дубля не будет
    if (spans.isNotEmpty) {
      final last = spans.last;
      final overlaps = last.end.timestamp.isAfter(dayStart) &&
          last.start.timestamp.isBefore(dayEnd);
      final matured = last.duration >= _minStayDuration;
      if (overlaps && !matured) {
        result.add(_DayPlace(
          span: last,
          start: last.start.timestamp.isBefore(dayStart)
              ? dayStart
              : last.start.timestamp,
          end: DateTime.now(),
          startsBeforeDay: last.start.timestamp.isBefore(dayStart),
          endsAfterDay: false,
          isCurrent: true,
        ));
      }
    }

    return result.reversed.toList();
  }

  // --- Свёрнутая панель: компактная шапка участника -------------------------

  Widget _buildCollapsedHeader(Member member, int index) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.mint, width: 1.5),
            ),
            child: Text(
              member.initials,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          _buildBattery(member.battery),
          const SizedBox(width: 8),
          const Icon(
            Icons.expand_less,
            color: AppColors.darkGray,
          ),
        ],
      ),
    );
  }

  // --- Карточка участника ---------------------------------------------------

  Widget _buildMemberCard(BuildContext context, Member member, int index) {
    final places = _dayPlaces;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Шапка: всегда видна, даже когда панель полураскрыта
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.mint.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.mint, width: 1.5),
                ),
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              _buildBattery(member.battery),
            ],
          ),

          // Статус «сейчас»: переход или текущее место.
          // Показывается только на вкладке «Сегодня» —
          // на «Вчера» он уже не актуален
          ...switch (_todayStatus) {
            null => [],
            final status => [
              const SizedBox(height: 8),
              status.isMove
                  ? _buildMoveCard(status.previous!, status.current)
                  : _buildCurrentPlaceCard(status.current),
            ],
          },

          const SizedBox(height: 8),

          // Кнопка сразу после шапки: видна уже на первой ступени
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openHistoryMap(context, member),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.mint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.map_outlined, size: 20),
              label: const Text(
                'Открыть карту',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Переключатель дня: Сегодня / Вчера
          Row(
            children: [
              _buildDayChip('Сегодня', _DayTab.today),
              const SizedBox(width: 8),
              _buildDayChip('Вчера', _DayTab.yesterday),
            ],
          ),

          const SizedBox(height: 12),

          // Список мест: созревшие стоянки и текущее место «сейчас»
          if (places.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _selectedDay == _DayTab.today
                    ? 'Мест, где ты был подольше, пока не набралось — '
                    'подвигайся, история запишется сама'
                    : 'За вчера постоянных мест нет',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),
            )
          else
            for (var i = 0; i < places.length; i++)
              _buildTimelineItem(places[i], isLast: i == places.length - 1),
        ],
      ),
    );
  }

  Widget _buildDayChip(String label, _DayTab tab) {
    final selected = _selectedDay == tab;

    return GestureDetector(
      onTap: () {
        if (_selectedDay != tab) {
          setState(() {
            _selectedDay = tab;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.mint
              : AppColors.mint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.mint : AppColors.lightGray,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.darkGray,
          ),
        ),
      ),
    );
  }

  /// Подряд идущие точки в пределах 100 метров от ПЕРВОЙ точки —
  /// одно место. Якорь — начало места: как только участник ушла
  /// дальше 100 метров от него, место заканчивается.
  /// Так дорога и переезд не «затягивают» старую запись в новый адрес
  List<_HistorySpan> _groupedHistory(List<HistoryPoint> points) {
    const placeRadius = 100.0; // метров

    final distance = const Distance();
    final spans = <_HistorySpan>[];

    for (final item in points) {
      final last = spans.isNotEmpty ? spans.last : null;
      if (last != null &&
          distance(last.start.point, item.point) <= placeRadius) {
        last.add(item);
      } else {
        spans.add(_HistorySpan(item));
      }
    }

    return spans;
  }

  /// Адрес места для показа: если центр лежит внутри зоны —
  /// имя зоны («Дом», «Школа»), иначе строка геокодера.
  /// Зоны стабильнее геокодера и не зависят от формулировок адресов
  String _displayAddress(_HistorySpan span) {
    for (final zone in repository.zones) {
      if (zone.contains(span.center)) {
        return zone.name;
      }
    }
    return span.address;
  }

  /// Статус «сейчас» для вкладки «Сегодня».
  /// Текущее место — самый свежий спан истории, пока его последняя
  /// точка не старше 3 минут: он показывается сразу, без порога 5 минут.
  /// Если свежих точек давно не было — берём последнее созревшее место.
  /// Спан может начаться вчера — тогда плашка честно покажет «с 21:00».
  /// На «Вчера» статуса нет
  _TodayStatus? get _todayStatus {
    if (_selectedDay != _DayTab.today) {
      return null;
    }

    final spans = _groupedHistory(historyPoints);
    if (spans.isEmpty) {
      return null;
    }

    final now = DateTime.now();
    const freshLimit = Duration(minutes: 3);

    var current = spans.last;
    if (now.difference(current.end.timestamp) > freshLimit) {
      // Свежих точек давно не было — текущим становится
      // последнее созревшее место
      _HistorySpan? matured;
      for (final span in spans.reversed) {
        if (span.duration >= _minStayDuration) {
          matured = span;
          break;
        }
      }
      if (matured == null) {
        return null;
      }
      current = matured;
    }

    // Без точек за сегодня статуса нет — показывать вчерашнее
    // место как «сейчас» было бы неправдой
    final day = _selectedDate;
    final dayStart = DateTime(day.year, day.month, day.day);
    if (current.end.timestamp.isBefore(dayStart)) {
      return null;
    }

    // «Откуда»: последнее созревшее место перед текущим
    // с другим адресом — иначе перехода по смыслу нет.
    // Текущий спан пропускаем (continue), а не прерываем перебор:
    // он последний в списке, и break здесь съел бы поиск навсегда
    _HistorySpan? previous;
    for (final span in spans.reversed) {
      if (identical(span, current)) {
        continue;
      }
      if (span.duration >= _minStayDuration &&
          span.address != current.address) {
        previous = span;
        break;
      }
    }

    return _TodayStatus(current, previous);
  }

  // --- Карточка перехода: Где был → Где сейчас -------------------------------

  Widget _buildMoveCard(_HistorySpan from, _HistorySpan to) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      // IntrinsicHeight задаёт строке конечную высоту по самому
      // высокому ребёнку — иначе Align сжался бы до иконки
      // и остался прижатым к верху
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Где был: адрес и когда ушёл
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Где был',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGray,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _displayAddress(from),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ушёл в ${_formatTime(from.end.timestamp)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.darkGray,
                    ),
                  ),
                ],
              ),
            ),

            // Стрелка — по вертикальной середине строки:
            // Align растянут на высоту Row и центрует иконку
            Align(
              alignment: Alignment.center,
              widthFactor: 1,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: AppColors.mint,
                ),
              ),
            ),

            // Где сейчас: адрес и когда пришёл
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Где сейчас',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGray,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _displayAddress(to),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'с ${_formatTime(to.start.timestamp)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.darkGray,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Участник на одном месте: адрес и время, с которого он там
  Widget _buildCurrentPlaceCard(_HistorySpan current) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Где сейчас',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.darkGray,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _displayAddress(current),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'с ${_formatTime(current.start.timestamp)}',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.darkGray,
            ),
          ),
        ],
      ),
    );
  }

  // --- Список мест: точка + время сверху, адрес под ними, линия вниз --------

  Widget _buildTimelineItem(_DayPlace place, {required bool isLast}) {
    // Границы, срезанные полночью, подписываем как 00:00 / 23:59 —
    // так понятно, что место продолжается с других суток
    final startText =
    place.startsBeforeDay ? '00:00' : _formatTime(place.start);
    final endText = place.endsAfterDay ? '23:59' : _formatTime(place.end);

    // Текущее незрелое место — живая строка: вместо конечного
    // времени метка «сейчас» мятным, чтобы было видно,
    // что место ещё формируется и адрес может уточниться
    final Widget timeWidget;
    if (place.isCurrent) {
      timeWidget = Row(
        children: [
          Text(
            'с $startText',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.mint,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'сейчас',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.mint,
              ),
            ),
          ),
        ],
      );
    } else {
      timeWidget = Text(
        '$startText – $endText',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.darkGray,
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Колонка точки и соединительной линии
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(top: 3),
                decoration: BoxDecoration(
                  color: place.isCurrent
                      ? AppColors.mint
                      : AppColors.mint,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: AppColors.mint.withValues(alpha: 0.3),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 12),

          // Время и адрес
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  timeWidget,
                  const SizedBox(height: 2),
                  Text(
                    _displayAddress(place.span),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.primaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void _openHistoryMap(BuildContext context, Member member) {
    // На большую карту уходит история именно выбранного дня
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MemberHistoryMapScreen(
          memberName: member.name,
          currentPoint: widget.memberPoint,
          history: _dayHistoryForMap(),
          stays: stays,
        ),
      ),
    );
  }

  /// Точки выбранного дня для карты: от старых к новым
  List<HistoryPoint> _dayHistoryForMap() {
    final day = _selectedDate;
    return [
      for (final item in historyPoints)
        if (item.timestamp.year == day.year &&
            item.timestamp.month == day.month &&
            item.timestamp.day == day.day)
          item,
    ];
  }

  Widget _buildBattery(int level) {
    final IconData icon;
    final Color color;

    if (level >= 50) {
      icon = Icons.battery_full;
      color = AppColors.mint;
    } else if (level >= 20) {
      icon = Icons.battery_4_bar;
      color = Colors.orange;
    } else {
      icon = Icons.battery_1_bar;
      color = AppColors.danger;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        Text(
          '$level%',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildHint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.darkGray,
        ),
      ),
    );
  }
}

/// Место пребывания: подряд идущие точки в пределах радиуса.
/// Хранит все свои точки — адрес берёт из самой свежей, у которой он есть
class _HistorySpan {
  _HistorySpan(HistoryPoint first) {
    add(first);
  }

  final List<HistoryPoint> items = [];

  double latSum = 0;
  double lonSum = 0;

  void add(HistoryPoint item) {
    items.add(item);
    latSum += item.point.latitude;
    lonSum += item.point.longitude;
  }

  HistoryPoint get start => items.first;
  HistoryPoint get end => items.last;

  LatLng get center =>
      LatLng(latSum / items.length, lonSum / items.length);

  Duration get duration =>
      end.timestamp.difference(start.timestamp);

  /// Самый свежий известный адрес среди точек места.
  /// Если место чуть «ползло» в пределах радиуса,
  /// карточка покажет актуальный адрес, а не первоначальный
  String get address {
    for (final item in items.reversed) {
      final value = item.address;
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return 'Адрес уточняется';
  }
}

/// Место в разрезе выбранного дня: тот же спан истории,
/// но с границами, подрезанными по суткам
class _DayPlace {
  const _DayPlace({
    required this.span,
    required this.start,
    required this.end,
    required this.startsBeforeDay,
    required this.endsAfterDay,
    this.isCurrent = false,
  });

  final _HistorySpan span;

  /// Начало и конец в пределах выбранных суток
  final DateTime start;
  final DateTime end;

  /// Место началось до полуночи — на этой вкладке видно
  /// только его «утреннюю» часть
  final bool startsBeforeDay;

  /// Место продолжается после полуночи — на этой вкладке видно
  /// только его «вечернюю» часть
  final bool endsAfterDay;

  /// Текущее незрелое место: участник всё ещё здесь,
  /// конец интервала «ползёт» до следующей точки
  final bool isCurrent;
}

/// Статус «сейчас» для вкладки «Сегодня»:
/// либо текущее место (previous == null), либо переход «откуда → куда»
class _TodayStatus {
  const _TodayStatus(this.current, this.previous);

  final _HistorySpan current;

  /// Предыдущее место дня — если переход был
  final _HistorySpan? previous;

  bool get isMove => previous != null;
}

/// Кластер точек истории в пределах радиуса — место долгого пребывания.
/// Хранит все свои точки, чтобы соседние кластеры одного места
/// можно было слить в один
class _StayCluster {
  final List<HistoryPoint> items = [];

  double latSum = 0;
  double lonSum = 0;
  int count = 0;
  DateTime? start;
  DateTime? end;

  void add(HistoryPoint item) {
    items.add(item);
    latSum += item.point.latitude;
    lonSum += item.point.longitude;
    count++;
    if (start == null || item.timestamp.isBefore(start!)) {
      start = item.timestamp;
    }
    if (end == null || item.timestamp.isAfter(end!)) {
      end = item.timestamp;
    }
  }

  LatLng get center => LatLng(latSum / count, lonSum / count);

  Duration get duration =>
      start == null || end == null ? Duration.zero : end!.difference(start!);
}

/// Большая карта с историей: маршрут за выбранный день и кругляшки
/// на местах, где участник стоял долго. Места вычисляются из самой
/// истории — соседние точки в пределах 50 метров и дольше 5 минут.
/// Пока карта открыта, кластеры и трек пересчитываются раз в 30 секунд,
/// а текущая позиция продлевает последний кластер — метка «я здесь уже
/// N минут» появляется, даже если геолокатор молчит
class _MemberHistoryMapScreen extends StatefulWidget {
  const _MemberHistoryMapScreen({
    required this.memberName,
    required this.currentPoint,
    required this.history,
    required this.stays,
  });

  final String memberName;
  final LatLng? currentPoint;
  final List<HistoryPoint> history;

  /// Стоянки из репозитория — запасной источник меток
  final List<Stay> stays;

  @override
  State<_MemberHistoryMapScreen> createState() =>
      _MemberHistoryMapScreenState();
}

class _MemberHistoryMapScreenState extends State<_MemberHistoryMapScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    // Кластеры и трек пересчитываются, пока карта открыта
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  List<LatLng> get _trackPoints => [
    for (final p in widget.history) p.point,
  ];

  /// Группируем подряд идущие точки: пока соседние в пределах 50 метров —
  /// одна стоянка. Сливаем кластеры, центры которых совпали
  /// (отошёл на 30 м и вернулся), и оставляем только те,
  /// что длятся дольше 5 минут
  List<_StayCluster> _buildClusters() {
    const clusterRadius = 50.0; // метров
    const minDuration = Duration(minutes: 5);

    final distance = const Distance();
    final clusters = <_StayCluster>[];

    _StayCluster? current;
    for (final item in widget.history) {
      if (current == null) {
        current = _StayCluster()..add(item);
        continue;
      }

      // Якорь — первая точка кластера: ушла дальше 50 метров —
      // кластер закончился, дорога не затягивается в одну стоянку
      final drift = distance(current.items.first.point, item.point);
      if (drift <= clusterRadius) {
        current.add(item);
      } else {
        if (current.duration >= minDuration) {
          clusters.add(current);
        }
        current = _StayCluster()..add(item);
      }
    }
    if (current != null && current.duration >= minDuration) {
      clusters.add(current);
    }

    // Стоим на месте прямо сейчас: последний кластер продлеваем
    // до текущего момента, даже если новых точек ещё не было
    final now = DateTime.now();
    final currentPoint = widget.currentPoint;
    if (currentPoint != null && clusters.isNotEmpty) {
      final last = clusters.last;
      if (distance(last.items.first.point, currentPoint) <= clusterRadius) {
        last.add(HistoryPoint(point: currentPoint, timestamp: now));
      }
    }

    // Кластеры, центры которых ближе clusterRadius — одно и то же место.
    // Сливаем, иначе плашки налезают друг на друга
    final merged = <_StayCluster>[];
    for (final cluster in clusters) {
      if (merged.isNotEmpty &&
          distance(merged.last.center, cluster.center) <= clusterRadius) {
        for (final item in cluster.items) {
          merged.last.add(item);
        }
      } else {
        merged.add(cluster);
      }
    }

    merged.removeWhere((c) => c.duration < minDuration);
    return merged;
  }

  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Длительность пребывания: «45 мин», «2 ч 10 мин»
  String _formatDuration(Duration duration) {
    final total = duration.inMinutes;
    if (total < 60) {
      return '$total мин';
    }
    final hours = total ~/ 60;
    final minutes = total % 60;
    return minutes == 0 ? '$hours ч' : '$hours ч $minutes мин';
  }

  /// Метка места долгого пребывания: иконка + плашка с длительностью
  Widget _buildStayMarker(String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primaryText,
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.location_on_outlined,
            size: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            border: Border.all(color: AppColors.lightGray, width: 1),
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
      ],
    );
  }

  void _showStayDetails({
    required Duration duration,
    required DateTime start,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Стоянка ${_formatDuration(duration)} — с ${_formatTime(start)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasTrack = _trackPoints.length > 1;

    final clusters = _buildClusters();
    final showClusterMarkers = clusters.isNotEmpty;

    final center = widget.currentPoint ??
        (_trackPoints.isNotEmpty
            ? _trackPoints.first
            : (widget.stays.isNotEmpty
            ? widget.stays.first.point
            : const LatLng(59.9343, 30.3351)));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        title: Text(
          'История: ${widget.memberName}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.primaryText),
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: center,
          initialZoom: 15,
          initialCameraFit: hasTrack
              ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(_trackPoints),
            padding: const EdgeInsets.all(48),
          )
              : null,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.green_circle',
          ),
          PolylineLayer(
            polylines: [
              if (hasTrack)
                Polyline(
                  points: _trackPoints,
                  strokeWidth: 5,
                  color: AppColors.mint,
                ),
            ],
          ),
          MarkerLayer(
            markers: [
              // Места долгого пребывания из кластеров истории
              if (showClusterMarkers)
                for (final cluster in clusters)
                  Marker(
                    point: cluster.center,
                    width: 130,
                    height: 50,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => _showStayDetails(
                        duration: cluster.duration,
                        start: cluster.start!,
                      ),
                      child: _buildStayMarker(
                        '${_formatDuration(cluster.duration)} · '
                            '${_formatTime(cluster.start!)}',
                      ),
                    ),
                  ),

              // Запасной вариант: стоянки из репозитория
              if (!showClusterMarkers)
                for (final stay in widget.stays)
                  Marker(
                    point: stay.point,
                    width: 130,
                    height: 50,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => _showStayDetails(
                        duration: stay.end.difference(stay.start),
                        start: stay.start,
                      ),
                      child: _buildStayMarker(
                        '${_formatDuration(stay.end.difference(stay.start))} · '
                            '${_formatTime(stay.start)}',
                      ),
                    ),
                  ),

              // Текущая позиция — ПОСЛЕДНЕЙ в списке, чтобы быть
              // НАД метками стоянок. С подписью «Вы здесь»:
              // без неё неточка с точкой легко путается с метками мест
              if (widget.currentPoint != null)
                Marker(
                  point: widget.currentPoint!,
                  width: 90,
                  height: 50,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppColors.mint,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          border: Border.all(
                            color: AppColors.lightGray,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: const Text(
                          'Вы здесь',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

        ],
      ),
    );
  }
}
