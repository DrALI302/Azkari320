/// The prayer-azkar categories, in the order he listed them.
///
/// Every entry carries its own source string, and the source is shown on the
/// card, so nothing appears in the app without a citation next to it. Entries
/// are filled from a sourced text (see licenses/) and never typed from memory.
class PrayerZekr {
  /// The zekr itself, as it is said.
  final String text;

  /// How many times it is said, when the source says.
  final int repeat;

  /// Where the text comes from: the collection and the reference, in the same
  /// words the source uses.
  final String source;

  const PrayerZekr({
    required this.text,
    this.repeat = 1,
    required this.source,
  });
}

class PrayerZekrCategory {
  final String id;
  final String title;
  final List<PrayerZekr> entries;

  const PrayerZekrCategory({
    required this.id,
    required this.title,
    this.entries = const [],
  });

  bool get isEmpty => entries.isEmpty;
}

/// The categories in his order. Text is added per category as it is sourced;
/// a category with no entries is shown as still being prepared rather than
/// opening on an empty page.
const List<PrayerZekrCategory> kPrayerZekrCategories = [
  PrayerZekrCategory(id: 'adhan', title: 'أذكار الأذان'),
  PrayerZekrCategory(id: 'khalaa_in', title: 'دعاء دخول الخلاء'),
  PrayerZekrCategory(id: 'khalaa_out', title: 'دعاء الخروج من الخلاء'),
  PrayerZekrCategory(id: 'wudu_before', title: 'الذكر قبل الوضوء'),
  PrayerZekrCategory(id: 'wudu_after', title: 'الذكر بعد الفراغ من الوضوء'),
  PrayerZekrCategory(id: 'home_out', title: 'الذكر عند الخروج من المنزل'),
  PrayerZekrCategory(id: 'home_in', title: 'الذكر عند دخول المنزل'),
  PrayerZekrCategory(id: 'mosque_go', title: 'دعاء الذهاب إلى المسجد'),
  PrayerZekrCategory(id: 'mosque_in', title: 'دعاء دخول المسجد'),
  PrayerZekrCategory(id: 'mosque_out', title: 'دعاء الخروج من المسجد'),
  PrayerZekrCategory(id: 'istiftah', title: 'دعاء الاستفتاح'),
  PrayerZekrCategory(id: 'ruku', title: 'دعاء الركوع'),
  PrayerZekrCategory(id: 'ruku_rise', title: 'دعاء الرفع من الركوع'),
  PrayerZekrCategory(id: 'sujud', title: 'دعاء السجود'),
  PrayerZekrCategory(id: 'jalsa', title: 'دعاء الجلسة بين السجدتين'),
  PrayerZekrCategory(id: 'tilawa', title: 'دعاء سجود التلاوة'),
  PrayerZekrCategory(id: 'tashahhud', title: 'التشهد'),
  PrayerZekrCategory(id: 'salawat_after', title: 'الصلاة على النبي بعد التشهد'),
  PrayerZekrCategory(id: 'before_salam', title: 'الدعاء بعد التشهد الأخير قبل السلام'),
  PrayerZekrCategory(id: 'after_salam', title: 'أذكار بعد السلام من الصلاة'),
  PrayerZekrCategory(id: 'istikhara', title: 'دعاء صلاة الاستخارة'),
  PrayerZekrCategory(id: 'qunut', title: 'دعاء قنوت الوتر'),
  PrayerZekrCategory(id: 'witr_after', title: 'الذكر عقب السلام من الوتر'),
];
