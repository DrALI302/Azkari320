import '../l10n/app_strings.dart';

/// The dhikr the widget shows for the day: a short one, rotating with the date
/// so the tile is not the same sentence forever. All of them are from the
/// authentic texts already in the app.
class DailyDhikr {
  DailyDhikr._();

  static const List<String> _list = [
    'سُبْحَانَ اللهِ وَبِحَمْدِهِ، سُبْحَانَ اللهِ العَظِيم',
    'لَا إِلَهَ إِلَّا اللهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ المُلْكُ وَلَهُ الحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِير',
    'أَسْتَغْفِرُ اللهَ العَظِيمَ وَأَتُوبُ إِلَيْه',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّد',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِالله',
    'سُبْحَانَ اللهِ وَالحَمْدُ لِلَّهِ وَلَا إِلَهَ إِلَّا اللهُ وَاللهُ أَكْبَر',
    'حَسْبِيَ اللهُ وَنِعْمَ الوَكِيل',
    'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِك',
    'رَضِيتُ بِاللهِ رَبًّا، وَبِالإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا',
    'اللَّهُمَّ إِنِّي أَسْأَلُكَ العَافِيَة',
  ];

  /// The day's line. The date is the seed, so it changes at midnight and stays
  /// the same all day, in both languages the app ships.
  static String today({DateTime? now}) {
    final d = now ?? DateTime.now();
    final dayOfYear = d
        .difference(DateTime(d.year, 1, 1))
        .inDays;
    if (!L.isArabic) return _english[dayOfYear % _english.length];
    return _list[dayOfYear % _list.length];
  }

  static const List<String> _english = [
    'Glory be to Allah and praise be to Him; glory be to Allah, the Most Great',
    'There is no god but Allah alone, with no partner; His is the dominion and His is the praise',
    'I seek the forgiveness of Allah the Most Great and turn to Him in repentance',
    'O Allah, send blessings and peace upon our Prophet Muhammad',
    'There is no power and no strength except with Allah',
    'Glory be to Allah, praise be to Allah, there is no god but Allah, and Allah is the Greatest',
    'Allah is sufficient for me, and He is the best disposer of affairs',
    'O Allah, help me to remember You, to thank You and to worship You well',
    'I am pleased with Allah as my Lord, Islam as my religion, and Muhammad as my Prophet',
    'O Allah, I ask You for wellbeing',
  ];
}
