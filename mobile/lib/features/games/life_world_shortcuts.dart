import 'package:flutter/material.dart';

import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/games/life_play.dart';
import '../../core/localization/fidel_strings.dart';

/// Direct destinations: one tap from Home or Play, without a chooser route.
class LifeWorldShortcuts extends StatelessWidget {
  const LifeWorldShortcuts({
    super.key,
    required this.amharic,
    required this.onOpen,
    this.legacyKitchenKey = false,
  });

  final bool amharic;
  final ValueChanged<LifeWorld>? onOpen;
  final bool legacyKitchenKey;

  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(amharic);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.message('life.title'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          final horizontal = box.maxWidth >= 270 &&
              MediaQuery.textScalerOf(context).scale(16) <= 21;
          final width = horizontal ? (box.maxWidth - 16) / 3 : box.maxWidth;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final world in LifeWorld.values)
                SizedBox(
                  key: legacyKitchenKey && world == LifeWorld.kitchen
                      ? const ValueKey('open-life-play')
                      : null,
                  width: width,
                  child: _WorldShortcut(
                    world: world,
                    label: strings.message('life.shortcut.${world.name}'),
                    horizontal: horizontal,
                    onTap: onOpen == null ? null : () => onOpen!(world),
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }
}

class _WorldShortcut extends StatelessWidget {
  const _WorldShortcut({
    required this.world,
    required this.label,
    required this.horizontal,
    required this.onTap,
  });
  final LifeWorld world;
  final String label;
  final bool horizontal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (world) {
      LifeWorld.kitchen => FidelColors.peach,
      LifeWorld.kindness => FidelColors.mint,
      LifeWorld.technology => FidelColors.sky,
    };
    final mascot = switch (world) {
      LifeWorld.kitchen => FidelMascot.buna,
      LifeWorld.kindness => FidelMascot.tera,
      LifeWorld.technology => FidelMascot.anbessa,
    };
    final icon = switch (world) {
      LifeWorld.kitchen => Icons.restaurant_rounded,
      LifeWorld.kindness => Icons.local_florist_rounded,
      LifeWorld.technology => Icons.smart_toy_rounded,
    };
    final art = Stack(
      alignment: Alignment.bottomRight,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: MascotImage(mascot: mascot, size: 68),
        ),
        DecoratedBox(
          decoration:
              const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(icon, size: 18, color: FidelColors.forest)),
        ),
      ],
    );
    final title = Text(label,
        textAlign: horizontal ? TextAlign.center : TextAlign.start,
        style: const TextStyle(
            fontWeight: FontWeight.w800, color: FidelColors.forest));
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white, width: 2)),
      child: InkWell(
        key: ValueKey('life-shortcut-${world.name}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: horizontal
              ? Column(children: [
                  art,
                  const SizedBox(height: 4),
                  title,
                  const Icon(Icons.play_arrow_rounded,
                      size: 18, color: FidelColors.forest)
                ])
              : Row(children: [
                  art,
                  const SizedBox(width: 10),
                  Expanded(child: title),
                  const Icon(Icons.play_arrow_rounded,
                      size: 24, color: FidelColors.forest)
                ]),
        ),
      ),
    );
  }
}
