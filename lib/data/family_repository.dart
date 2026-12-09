import 'package:latlong2/latlong.dart';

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
}

/// Мок-реализация: данные живут в памяти процесса.
/// Когда появится бэкенд — сигнатуры методов останутся,
/// поменяются только источники данных.
class FamilyRepository {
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

  List<Member> get members => List.unmodifiable(_members);

  final List<CustomLabel> _labels = [];

  List<CustomLabel> get labels => List.unmodifiable(_labels);

  int _nextLabelId = 0;

  CustomLabel addLabel(String name, LatLng point) {
    final label = CustomLabel(
      id: 'label_${_nextLabelId++}',
      name: name.isEmpty ? 'Метка' : name,
      point: point,
    );
    _labels.add(label);
    return label;
  }

  void removeLabel(String id) {
    _labels.removeWhere((label) => label.id == id);
  }
}
