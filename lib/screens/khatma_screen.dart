import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../services/khatma_service.dart';
import '../theme/app_theme.dart';

/// A khatma plan: reading the whole Qur'an over a chosen number of days, with
/// the juz he has finished kept, and a plain word when he is behind.
class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({super.key});

  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  final _service = KhatmaService.instance;
  KhatmaPlan? _plan;
  int _streak = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final plan = await _service.load();
    final streak = plan == null ? 0 : await _service.streak(plan);
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _streak = streak;
      _loading = false;
    });
  }

  Future<void> _start(int days) async {
    final plan = await _service.start(days);
    if (!mounted) return;
    setState(() => _plan = plan);
  }

  Future<void> _toggle(int juz) async {
    final plan = _plan;
    if (plan == null) return;
    final next = await _service.markJuz(plan, juz);
    final streak = await _service.streak(next);
    if (!mounted) return;
    setState(() {
      _plan = next;
      _streak = streak;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(L.pick('خطة الختمة', 'Khatma plan')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _plan == null
              ? _startView(theme)
              : _planView(theme, _plan!),
    );
  }

  Widget _startView(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(
            L.pick('اقرأ القرآن كامل في كام يوم؟', 'How many days for the whole Qur\'an?'),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            L.pick('هتقدر تتابع تقدمك، ولو فاتك يوم تقدر تلحقه.',
                'You will see your progress, and a missed day can be made up.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 13, color: theme.hintColor),
          ),
          const SizedBox(height: 24),
          for (final days in [30, 60, 90])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  side: BorderSide(color: theme.colorScheme.primary, width: 1.5),
                ),
                onPressed: () => _start(days),
                child: Text(
                  L.pick(
                    '$days يوم — ${(30 / days).ceil()} جزء في اليوم',
                    '$days days — ${(30 / days).ceil()} juz a day',
                  ),
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _planView(ThemeData theme, KhatmaPlan plan) {
    final next = plan.nextJuz;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: CircularProgressIndicator(
                          value: plan.progress,
                          strokeWidth: 8,
                          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                        ),
                      ),
                      Text(
                        '${(plan.progress * 100).round()}%',
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L.pick('اليوم ${plan.dayNumber} من ${plan.days}',
                            'Day ${plan.dayNumber} of ${plan.days}'),
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        L.pick('خلصت ${plan.done} من 30 جزء', '${plan.done} of 30 juz read'),
                        style: GoogleFonts.cairo(fontSize: 13, color: theme.hintColor),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        next.isEmpty
                            ? L.pick('خلصت الختمة، تقبل الله', 'The khatma is complete')
                            : L.pick('دورك النهاردة: جزء ${next.join(' و')}',
                                "Today's portion: juz ${next.join(' and ')}"),
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (plan.behind) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: theme.colorScheme.error),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    L.pick(
                      'متأخر شوية: المفروض تكون خلصت ${plan.expectedByNow} جزء. علّم جزء زيادة تلحق.',
                      'A little behind: ${plan.expectedByNow} juz should be done. Mark one extra to catch up.',
                    ),
                    style: GoogleFonts.cairo(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          L.pick('الأجزاء', 'The juz'),
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: 30,
          itemBuilder: (context, index) {
            final juz = index + 1;
            final done = plan.doneJuz.contains(juz);
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _toggle(juz),
              child: Container(
                decoration: BoxDecoration(
                  color: done
                      ? theme.colorScheme.primary
                      : theme.colorScheme.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: done ? 1 : 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$juz',
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    color: done ? Colors.white : theme.colorScheme.primary,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        if (_streak > 0)
          Center(
            child: Text(
              L.pick('$_streak يوم ورا بعض', '$_streak days in a row'),
              style: GoogleFonts.cairo(color: theme.colorScheme.primary),
            ),
          ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () async {
            await _service.clear();
            if (!mounted) return;
            setState(() => _plan = null);
          },
          child: Text(
            L.pick('ابدأ ختمة جديدة', 'Start a new khatma'),
            style: GoogleFonts.cairo(color: theme.hintColor),
          ),
        ),
      ],
    );
  }
}
