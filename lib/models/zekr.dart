class Zekr {
  final String id;
  String title;
  String text;
  int repeat;
  int remaining;

  Zekr({
    required this.id,
    required this.title,
    required this.text,
    required this.repeat,
    int? remaining,
  }) : remaining = remaining ?? repeat;

  bool get isCompleted => remaining <= 0;

  double get progress {
    if (repeat <= 0) return 1.0;
    return ((repeat - remaining) / repeat).clamp(0.0, 1.0);
  }

  Zekr copyWith({
    String? id,
    String? title,
    String? text,
    int? repeat,
    int? remaining,
  }) {
    return Zekr(
      id: id ?? this.id,
      title: title ?? this.title,
      text: text ?? this.text,
      repeat: repeat ?? this.repeat,
      remaining: remaining ?? this.remaining,
    );
  }

  void decrement() {
    if (remaining > 0) remaining--;
  }

  void increment() {
    if (remaining < repeat) remaining++;
  }

  void resetCounter() {
    remaining = repeat;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'text': text,
        'repeat': repeat,
        'remaining': remaining,
      };

  factory Zekr.fromJson(Map<String, dynamic> json) {
    final repeat = (json['repeat'] as num?)?.toInt() ?? 1;
    return Zekr(
      id: json['id'] as String,
      title: json['title'] as String,
      text: json['text'] as String,
      repeat: repeat,
      remaining: (json['remaining'] as num?)?.toInt() ?? repeat,
    );
  }
}
