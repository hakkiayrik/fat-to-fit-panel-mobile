import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Zamanlayıcı kullanan ya da sonsuz dönen animasyon yok; hepsi "hareketi azalt" ayarına uyar.

/// Kartların sırayla, aşağıdan kayarak belirmesi.
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Yalnız ilk ekrandaki öğeler canlanır; kaydırırken gelenler beklemez.
    if (index > 7 || MediaQuery.disableAnimationsOf(context)) return child;

    final total = 350 + index * 60;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(index * 60 / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
    );
  }
}

/// 0'dan hedef değere sayan sayı.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    tween: IntTween(begin: 0, end: value),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (context, current, _) => Text(
      '$current',
      // Sayarken rakam genişliği değişip yazı titremesin.
      style: (style ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      semanticsLabel: '$value',
    ),
  );
}

/// Onay/tamamlama sonrası ekran ortasında kısa kutlama ve titreşim.
void celebrate(OverlayState overlay) {
  if (!overlay.mounted) return;
  HapticFeedback.mediumImpact();
  if (MediaQuery.disableAnimationsOf(overlay.context)) return;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Celebration(
      onDone: () {
        entry.remove();
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class _Celebration extends StatelessWidget {
  const _Celebration({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IgnorePointer(
      child: ExcludeSemantics(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            onEnd: onDone,
            builder: (context, t, _) {
              final pop = Curves.elasticOut.transform((t / 0.7).clamp(0, 1));
              final fade = 1 - Curves.easeIn.transform(((t - 0.7) / 0.3).clamp(0, 1));

              return Opacity(
                opacity: fade,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Dışa doğru yayılan halka.
                    Container(
                      width: 96 + 140 * Curves.easeOut.transform(t),
                      height: 96 + 140 * Curves.easeOut.transform(t),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.primary.withValues(alpha: 1 - t), width: 3),
                      ),
                    ),
                    Transform.scale(
                      scale: pop,
                      child: CircleAvatar(
                        radius: 48,
                        backgroundColor: scheme.primary,
                        child: Icon(Icons.check_rounded, size: 56, color: scheme.onPrimary),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
