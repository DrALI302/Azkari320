import 'package:flutter/material.dart';

/// One dhikr for a situation: the words, how many times, and why.
class SituationZekr {
  final String text;
  final int repeat;
  final String note;

  const SituationZekr(this.text, this.repeat, {this.note = ''});
}

/// A situation and the adhkar that belong to it.
class Situation {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<SituationZekr> azkar;

  const Situation({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.azkar,
  });
}

/// «أذكار المواقف»: the dhikr for the moment he is actually in, instead of a
/// list he has to search for while he is upset, ill, travelling or waiting for
/// an exam result.
class SituationalAzkar {
  SituationalAzkar._();

  static const List<Situation> all = [
    Situation(
      id: 'hamm',
      title: 'الهمّ والحزن',
      subtitle: 'لما يضيق صدرك',
      icon: Icons.cloud_rounded,
      azkar: [
        SituationZekr(
          'لَا إِلَهَ إِلَّا اللهُ الْعَظِيمُ الْحَلِيمُ، لَا إِلَهَ إِلَّا اللهُ رَبُّ الْعَرْشِ الْعَظِيمِ، '
          'لَا إِلَهَ إِلَّا اللهُ رَبُّ السَّمَاوَاتِ وَرَبُّ الْأَرْضِ وَرَبُّ الْعَرْشِ الْكَرِيمِ',
          1,
          note: 'دعاء الكرب',
        ),
        SituationZekr(
          'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، '
          'وَالْبُخْلِ وَالْجُبْنِ، وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ',
          1,
        ),
        SituationZekr('حَسْبِيَ اللهُ وَنِعْمَ الْوَكِيلُ', 7),
        SituationZekr('اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَافِيَةَ', 3),
      ],
    ),
    Situation(
      id: 'marad',
      title: 'المرض',
      subtitle: 'لك أو لحد بتحبه',
      icon: Icons.healing_rounded,
      azkar: [
        SituationZekr(
          'أَسْأَلُ اللهَ الْعَظِيمَ رَبَّ الْعَرْشِ الْعَظِيمِ أَنْ يَشْفِيَكَ',
          7,
          note: 'لمن تعوده، سبع مرات',
        ),
        SituationZekr(
          'اللَّهُمَّ رَبَّ النَّاسِ، أَذْهِبِ الْبَاسَ، اشْفِ أَنْتَ الشَّافِي، '
          'لَا شَافِيَ إِلَّا أَنْتَ، اشْفِهِ شِفَاءً لَا يُغَادِرُ سَقَمًا',
          3,
        ),
        SituationZekr(
          'بِسْمِ اللهِ (ثلاثًا) أَعُوذُ بِكَلِمَاتِ اللهِ التَّامَّاتِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ',
          7,
          note: 'لو عندك وجع في جسمك',
        ),
      ],
    ),
    Situation(
      id: 'safar',
      title: 'السفر',
      subtitle: 'قبل ما تتحرك',
      icon: Icons.flight_takeoff_rounded,
      azkar: [
        SituationZekr(
          'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ، وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
          1,
        ),
        SituationZekr(
          'اللَّهُمَّ إِنَّا نَسْأَلُكَ فِي سَفَرِنَا هَذَا الْبِرَّ وَالتَّقْوَى، وَمِنَ الْعَمَلِ مَا تَرْضَى، '
          'اللَّهُمَّ هَوِّنْ عَلَيْنَا سَفَرَنَا هَذَا وَاطْوِ عَنَّا بُعْدَهُ',
          1,
        ),
        SituationZekr(
          'أَعُوذُ بِكَلِمَاتِ اللهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
          1,
          note: 'لما تنزل مكان في الطريق',
        ),
        SituationZekr('اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ وَعْثَاءِ السَّفَرِ وَكَآبَةِ الْمَنْظَرِ', 1),
      ],
    ),
    Situation(
      id: 'emthan',
      title: 'الامتحان والدراسة',
      subtitle: 'قبل ما تدخل',
      icon: Icons.menu_book_rounded,
      azkar: [
        SituationZekr(
          'رَبِّ اشْرَحْ لِي صَدْرِي، وَيَسِّرْ لِي أَمْرِي، وَاحْلُلْ عُقْدَةً مِنْ لِسَانِي، يَفْقَهُوا قَوْلِي',
          1,
        ),
        SituationZekr(
          'اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا، وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا',
          3,
        ),
        SituationZekr(
          'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا',
          1,
        ),
        SituationZekr('اللَّهُمَّ ذَكِّرْنِي مَا نَسِيتُ، وَعَلِّمْنِي مَا جَهِلْتُ', 3),
      ],
    ),
    Situation(
      id: 'karb',
      title: 'الكرب والضيق',
      subtitle: 'لما تحس إنك مش قادر',
      icon: Icons.water_drop_rounded,
      azkar: [
        SituationZekr(
          'لَا إِلَهَ إِلَّا اللهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، '
          'وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
          10,
        ),
        SituationZekr('أَسْتَغْفِرُ اللهَ وَأَتُوبُ إِلَيْهِ', 100),
        SituationZekr('اللَّهُمَّ رَحْمَتَكَ أَرْجُو، فَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ', 3),
      ],
    ),
    Situation(
      id: 'farah',
      title: 'الفرح والشكر',
      subtitle: 'لما ربنا يكرمك',
      icon: Icons.favorite_rounded,
      azkar: [
        SituationZekr('الْحَمْدُ لِلَّهِ الَّذِي بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ', 10),
        SituationZekr('اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ', 3),
        SituationZekr('اللَّهُمَّ بَارِكْ لِي فِيمَا أَعْطَيْتَنِي', 3),
      ],
    ),
  ];
}
