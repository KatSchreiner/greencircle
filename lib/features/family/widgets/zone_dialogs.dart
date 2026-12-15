import 'package:material_ui/material_ui.dart';

import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/location/models/safe_zone.dart';
import 'package:greencircle/core/theme/app_colors.dart';

// Пресеты названий — только для новой зоны, подставляют имя,
// радиус выбирается отдельно
const _zoneNamePresets = ['Дом', 'Школа', 'Работа', 'Спортзал', 'Магазин'];

// Пресеты радиуса, метров. Шаг слайдера — 50, поэтому значения кратны ему
const _radiusPresets = [50, 100, 150, 200, 300, 500, 1000];

const double _minRadius = 50;
const double _maxRadius = 1000;

String _radiusHint(int meters) {
  if (meters <= 100) {
    return 'Дом, двор или конкретное здание';
  }
  if (meters <= 300) {
    return 'Двор с площадкой и парковкой';
  }
  if (meters <= 500) {
    return 'Квартал вокруг места';
  }
  return 'Несколько кварталов — широкая зона';
}

// Ячейка-пилюля для пресетов. Выбранная заливается мятным,
// остальные — белые с тонкой обводкой
class _PresetCell extends StatelessWidget {
  const _PresetCell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.mint : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.mint : Colors.black12,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.primaryText,
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoneDialogContent extends StatelessWidget {
  const _ZoneDialogContent({
    required this.nameController,
    required this.radius,
    required this.onRadiusChanged,
    required this.showNamePresets,
    this.onNameSelected,
  });

  final TextEditingController nameController;
  final double radius;
  final ValueChanged<double> onRadiusChanged;

  // Пресеты названий показываем только при создании зоны
  final bool showNamePresets;

  // Вызывается при тапе по имени-пресету: диалогу нужно перестроиться,
  // чтобы подсветить выбранную ячейку
  final void Function(String name)? onNameSelected;

  @override
  Widget build(BuildContext context) {
    final rounded = radius.round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: nameController,
          maxLength: 24,
          decoration: const InputDecoration(
            hintText: 'Например: Школа',
            counterText: '',
          ),
        ),
        if (showNamePresets) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in _zoneNamePresets)
                _PresetCell(
                  label: name,
                  selected: nameController.text == name,
                  onTap: () => onNameSelected?.call(name),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Радиус: $rounded м',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        Slider(
          value: radius,
          min: _minRadius,
          max: _maxRadius,
          divisions: 19,
          onChanged: onRadiusChanged,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in _radiusPresets)
              _PresetCell(
                label: '$preset м',
                selected: rounded == preset,
                onTap: () => onRadiusChanged(preset.toDouble()),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _radiusHint(rounded),
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black45,
          ),
        ),
      ],
    );
  }
}

Future<void> showZoneCreateDialog({
  required BuildContext context,
  required LatLng point,
  required void Function(String name, int radiusMeters) onSave,
}) {
  final nameController = TextEditingController();
  var radius = 200.0;

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Новая зона'),
        content: _ZoneDialogContent(
          nameController: nameController,
          radius: radius,
          showNamePresets: true,
          onRadiusChanged: (value) => setDialogState(() => radius = value),
          onNameSelected: (name) =>
              setDialogState(() => nameController.text = name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onSave(nameController.text.trim(), radius.round());
            },
            child: const Text(
              'Сохранить',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> showZoneEditDialog({
  required BuildContext context,
  required SafeZone zone,
  required void Function(String name, int radiusMeters) onSave,
  required VoidCallback onStartMoving,
  required VoidCallback onRemove,
}) {
  final nameController = TextEditingController(text: zone.name);
  // Ровно текущий радиус зоны: никаких автоподстановок при открытии
  var radius = zone.radiusMeters.toDouble();

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Редактировать зону'),
        content: _ZoneDialogContent(
          nameController: nameController,
          radius: radius,
          showNamePresets: false,
          onRadiusChanged: (value) => setDialogState(() => radius = value),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onRemove();
            },
            child: const Text(
              'Убрать',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onStartMoving();
            },
            child: const Text('Передвинуть'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onSave(nameController.text.trim(), radius.round());
            },
            child: const Text(
              'Сохранить',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> showZoneRemoveDialog({
  required BuildContext context,
  required SafeZone zone,
  required VoidCallback onRemove,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Убрать зону «${zone.name}»?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            onRemove();
          },
          child: const Text(
            'Убрать',
            style: TextStyle(color: Colors.redAccent),
          ),
        ),
      ],
    ),
  );
}
