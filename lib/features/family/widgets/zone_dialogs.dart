import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/location/models/safe_zone.dart';
import 'package:greencircle/core/theme/app_colors.dart';

const _zonePresets = [
  (name: 'Дом', radiusMeters: 200),
  (name: 'Школа', radiusMeters: 300),
  (name: 'Работа', radiusMeters: 400),
  (name: 'Спортзал', radiusMeters: 200),
  (name: 'Магазин', radiusMeters: 100),
];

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

class _ZoneDialogContent extends StatelessWidget {
  const _ZoneDialogContent({
    required this.nameController,
    required this.radius,
    required this.onRadiusChanged,
    required this.onPresetSelected,
  });

  final TextEditingController nameController;
  final double radius;
  final ValueChanged<double> onRadiusChanged;
  final void Function(String name, int radiusMeters) onPresetSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: nameController,
          maxLength: 24,
          decoration: const InputDecoration(
            hintText: 'Например: Школа',
            counterText: '',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in _zonePresets)
              ActionChip(
                label: Text(preset.name),
                onPressed: () => onPresetSelected(
                  preset.name,
                  preset.radiusMeters,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Радиус: ${radius.round()} м',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        Slider(
          value: radius,
          min: 50,
          max: 1000,
          divisions: 19,
          onChanged: onRadiusChanged,
        ),
        Text(
          _radiusHint(radius.round()),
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
          onRadiusChanged: (value) => setDialogState(() => radius = value),
          onPresetSelected: (name, meters) => setDialogState(() {
            nameController.text = name;
            radius = meters.toDouble();
          }),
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
  var radius = zone.radiusMeters.toDouble();

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Редактировать зону'),
        content: _ZoneDialogContent(
          nameController: nameController,
          radius: radius,
          onRadiusChanged: (value) => setDialogState(() => radius = value),
          onPresetSelected: (name, meters) => setDialogState(() {
            nameController.text = name;
            radius = meters.toDouble();
          }),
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
