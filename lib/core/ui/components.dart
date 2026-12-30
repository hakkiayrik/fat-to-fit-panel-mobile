import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Addan baş harfler; renk ada göre tema tonlarından seçilir.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = [
      (scheme.primaryContainer, scheme.onPrimaryContainer),
      (scheme.secondaryContainer, scheme.onSecondaryContainer),
      (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    ];
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = [
      if (words.isNotEmpty) words.first.characters.first,
      if (words.length > 1) words.last.characters.first,
    ].join().toUpperCase();
    final (background, foreground) = tones[name.length % tones.length];

    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: background,
        child: Text(
          initials.isEmpty ? '?' : initials,
          textScaler: TextScaler.noScaling,
          style: TextStyle(color: foreground, fontSize: size * 0.36, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Kurum renginde degrade başlık kartı.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child});

  final Widget child;

  /// Koyu temada `primary` çok açık bir ton olduğu için kap rengi kullanılır.
  static Color background(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark ? scheme.primaryContainer : scheme.primary;

  static Color foreground(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark ? scheme.onPrimaryContainer : scheme.onPrimary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget bubble(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: foreground(scheme).withValues(alpha: 0.08)),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [background(scheme), Color.lerp(background(scheme), Colors.black, 0.3)!],
        ),
        boxShadow: [
          BoxShadow(color: background(scheme).withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(top: -50, right: -30, child: bubble(160)),
          Positioned(bottom: -60, right: 60, child: bubble(120)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: foreground(scheme)),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Takvim yaprağı: gün ve kısa ay adı.
class DateBadge extends StatelessWidget {
  const DateBadge(this.iso, {super.key});

  final String? iso;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateTime.tryParse(iso ?? '')?.toLocal();

    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(14)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(date == null ? '-' : '${date.day}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(date == null ? '' : DateFormat.MMM('tr').format(date), style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Randevu durumu: renk tek başına anlam taşımasın diye ikon ve yazı birlikte.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});

  final String? status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, background, foreground) = switch (status) {
      'waiting' => (Icons.schedule, scheme.tertiaryContainer, scheme.onTertiaryContainer),
      'approved' => (Icons.check_circle_outline, scheme.primaryContainer, scheme.onPrimaryContainer),
      'completed' => (Icons.done_all, scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (Icons.cancel_outlined, scheme.errorContainer, scheme.onErrorContainer),
    };

    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground)),
        ],
      ),
    );
  }
}

/// Başlıklı kart; satırlar arasına ince ayraç koyar.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
          child: Text(title!, style: Theme.of(context).textTheme.titleMedium),
        ),
      Card(
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
              child,
            ],
          ],
        ),
      ),
    ],
  );
}

/// İlk yüklemede liste iskeleti; hareket azaltma açıksa sabit durur.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key});

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Yükleniyor',
    child: FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, _) => Container(
          height: 76,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ),
  );
}
