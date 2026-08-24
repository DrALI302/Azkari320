import 'zekr.dart';

class Section {
  final String id;
  String name;
  List<Zekr> azkar;

  Section({
    required this.id,
    required this.name,
    List<Zekr>? azkar,
  }) : azkar = azkar ?? [];

  int get completedCount => azkar.where((z) => z.isCompleted).length;

  int get totalCount => azkar.length;

  double get overallProgress {
    if (azkar.isEmpty) return 0;
    return completedCount / totalCount;
  }

  Section copyWith({
    String? id,
    String? name,
    List<Zekr>? azkar,
  }) {
    return Section(
      id: id ?? this.id,
      name: name ?? this.name,
      azkar: azkar ?? List<Zekr>.from(this.azkar),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'azkar': azkar.map((z) => z.toJson()).toList(),
      };

  factory Section.fromJson(Map<String, dynamic> json) {
    return Section(
      id: json['id'] as String,
      name: json['name'] as String,
      azkar: (json['azkar'] as List<dynamic>?)
              ?.map((e) => Zekr.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
