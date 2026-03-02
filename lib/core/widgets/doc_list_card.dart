// lib/core/widgets/doc_list_card.dart
import 'package:flutter/material.dart';

class DocMetaChip {
  const DocMetaChip({required this.label, this.icon, this.color});

  final String label;
  final IconData? icon;
  final Color? color;
}

class DocListCard extends StatelessWidget {
  const DocListCard({
    super.key,
    required this.title,
    required this.onTap,
    required this.leadingIcon,
    this.subtitle,
    this.chips = const [],
    this.bottom,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final IconData leadingIcon;
  final List<DocMetaChip> chips;
  final Widget? bottom;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;
    final hasAnyChips = chips.isNotEmpty || hasSubtitle;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(leadingIcon, color: scheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                      ),
                      if (trailing != null) trailing!,
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (hasAnyChips)
                    SizedBox(
                      height: 34,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final c in chips) ...[
                              _Chip(
                                label: c.label,
                                icon: c.icon,
                                color: c.color,
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (hasSubtitle)
                              _Chip(
                                label: subtitle!.trim(),
                                icon: Icons.note_alt_outlined,
                                color: scheme.onSurfaceVariant,
                                maxLabelWidth: 260,
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (bottom != null) ...[
                    const SizedBox(height: 8),
                    bottom!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    this.icon,
    this.color,
    this.maxLabelWidth,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final double? maxLabelWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = color?.withValues(alpha: 0.14) ?? scheme.secondaryContainer.withValues(alpha: 0.6);
    final fg = color ?? scheme.onSecondaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxLabelWidth ?? 180),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
