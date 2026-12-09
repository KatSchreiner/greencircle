import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.initials,
    required this.isChild,
    required this.battery,
    required this.address,
    required this.point,
  });

  final String id;
  final String name;
  final String initials;
  final bool isChild;
  final int battery;
  final String address;
  final LatLng? point;
}

class CustomLabel {
  const CustomLabel({
    required this.id,
    required this.name,
    required this.point,
  });

  final String id;
  final String name;
  final LatLng point;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': point.latitude,
    'lng': point.longitude,
  };

  factory CustomLabel.fromJson(Map<String, dynamic> json) => CustomLabel(
    id: json['id'] as String,
    name: json['name'] as String,
    point: LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
  );
}

/// Мок-реализация: участники — в памяти, метки — в локальном хранилище.
/// Когда появится бэкенд — сигнатуры методов останутся,
/// поменяются только источники данных.
class FamilyRepository {
  static const _labelsKey = 'custom_labels';

  final List<Member> _members = const [
    Member(
      id: 'self',
      name: 'Ты',
      initials: 'Я',
      isChild: false,
      battery: 87,
      address: 'Невский проспект, 28',
      point: null,
    ),
    Member(
      id: 'mom',
      name: 'Мама',
      initials: 'М',
      isChild: false,
      battery: 68,
      address: 'ул. Некрасова, 14',
      point: LatLng(59.9343, 30.3351),
    ),
    Member(
      id: 'dad',
      name: 'Папа',
      initials: 'П',
      isChild: false,
      battery: 23,
      address: 'Синоперская набережная, 72',
      point: LatLng(59.9390, 30.3158),
    ),
    Member(
      id: 'sasha',
      name: 'Саша',
      initials: 'С',
      isChild: true,
      battery: 41,
      address: 'ул. Достоевского, 3',
      point: LatLng(59.9410, 30.3300),
    ),
  ];

  final List<CustomLabel> _labels = [];

  List<Member> get members => List.unmodifiable(_members);

  List<CustomLabel> get labels => List.unmodifiable(_labels);

  int _nextLabelId = 0;

  /// Загружает сохранённые метки. Вызвать один раз при старте экрана,
  /// до первого кадра с картой.
  Future<void> loadLabels() async {
    final prefs = await SharedPreferences.getInstance();

    final raw = prefs.getString(_labelsKey);
    if (raw == null) {
      return;
    }

    try {
      final list = jsonDecode(raw) as List<dynamic>;

      _labels
        ..clear()
        ..addAll([
          for (final item in list)
            CustomLabel.fromJson(item as Map<String, dynamic>),
        ]);

      // Продолжаем нумерацию id, чтобы не было коллизий
      final maxId = _labels.fold(0, (acc, label) {
        final match = RegExp(r'(\d+)$').firstMatch(label.id);
        final value = match == null ? 0 : int.parse(match.group(1)!);
        return value > acc ? value : acc;
      });
      _nextLabelId = maxId + 1;
    } catch (_) {
      // Повреждённые данные игнорируем и начинаем с пустого списка
      _labels.clear();
    }
  }

  CustomLabel addLabel(String name, LatLng point) {
    final label = CustomLabel(
      id: 'label_${_nextLabelId++}',
      name: name.isEmpty ? 'Метка' : name,
      point: point,
    );
    _labels.add(label);
    _saveLabels();
    return label;
  }

  void removeLabel(String id) {
    _labels.removeWhere((label) => label.id == id);
    _saveLabels();
  }

  Future<void> _saveLabels() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _labelsKey,
      jsonEncode([for (final label in _labels) label.toJson()]),
    );
  }
}
