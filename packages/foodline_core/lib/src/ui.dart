import 'package:flutter/material.dart';

import 'theme.dart';

/// The green-to-brown headline card with a gold hairline.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.margin = const EdgeInsets.fromLTRB(16, 8, 16, 8)});
  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: brand.hero,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: brand.gold.withValues(alpha: 0.55)),
        boxShadow: const [BoxShadow(color: Color(0x33241A0E), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: brand.onHero),
        child: IconTheme.merge(data: IconThemeData(color: brand.onHero), child: child),
      ),
    );
  }
}

/// A number with its label, for the dashboard grid.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color, this.onTap});
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = color ?? theme.colorScheme.primary;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBadge(icon, color: tone),
              const SizedBox(height: 12),
              FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: theme.textTheme.headlineSmall)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

/// An icon on a soft tinted square.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color, this.size = 40});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: tone, size: size * 0.55),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 6),
        child: Row(
          children: [
            Container(width: 3, height: 14, decoration: BoxDecoration(color: Brand.of(context).gold, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
            ?trailing,
          ],
        ),
      );
}

/// A card holding a list of rows separated by hairlines.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[if (i > 0) const Divider(indent: 18, endIndent: 18), child],
            ],
          ),
        ),
      );
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// The wordmark used on sign-in screens.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.subtitle, this.icon = Icons.restaurant});
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            gradient: brand.hero,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: brand.gold, width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x33241A0E), blurRadius: 24, offset: Offset(0, 10))],
          ),
          child: Icon(icon, size: 40, color: brand.onHero),
        ),
        const SizedBox(height: 16),
        Text('Foodline', style: theme.textTheme.headlineMedium),
        Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// A grid of large icon buttons, for menus that would otherwise be long lists.
class IconGrid extends StatelessWidget {
  const IconGrid(this.items, {super.key});
  final List<({IconData icon, String label, VoidCallback onTap})> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 520 ? 5 : 3;
            final width = box.maxWidth / columns;
            return Wrap(
              children: [
                for (final item in items)
                  SizedBox(
                    width: width,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: item.onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                        child: Column(
                          children: [
                            IconBadge(item.icon, size: 52),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: Text(item.label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(height: 1.3, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
