import 'package:flutter/material.dart';

import '../../../core/design/fidel_icon.dart';
import '../../../core/design/fidel_theme.dart';
import 'game_presentation_catalog.dart';

/// A presentation-only grid. The owner handles fresh stamps, pending saves and
/// exact retirement before navigation. Rendering never calls a widget factory.
class GameAdventureGrid extends StatelessWidget {
  const GameAdventureGrid({
    super.key,
    required this.catalog,
    required this.amharic,
    required this.onOpen,
  });
  final GamePresentationCatalog catalog;
  final bool amharic;
  final ValueChanged<GamePresentation>? onOpen;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth >= 600
            ? (constraints.maxWidth - 16) / 2
            : constraints.maxWidth;
        return Wrap(spacing: 16, runSpacing: 14, children: [
          for (final entry in catalog.adventures)
            SizedBox(
              width: width,
              child: _AdventureCard(
                key: ValueKey('game-adventure-${entry.definitionId}'),
                entry: entry,
                amharic: amharic,
                onTap: onOpen == null ? null : () => onOpen!(entry),
              ),
            ),
        ]);
      });
}

/// Existing ExploreCard dimensions, typography, tactile border and palette.
class _AdventureCard extends StatelessWidget {
  const _AdventureCard({
    super.key,
    required this.entry,
    required this.amharic,
    required this.onTap,
  });
  final GamePresentation entry;
  final bool amharic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          enabled: onTap != null,
          child: Material(
            color: FidelColors.paper,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: FidelColors.border)),
                child: Row(children: [
                  Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: entry.color,
                          borderRadius: BorderRadius.circular(18)),
                      child: FidelIcon(entry.icon,
                          size: 28, color: FidelColors.primary)),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(entry.title.resolve(amharic: amharic),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 17)),
                        const SizedBox(height: 5),
                        Text(entry.subtitle.resolve(amharic: amharic),
                            style: const TextStyle(
                                color: FidelColors.muted, fontSize: 13)),
                      ])),
                ]),
              ),
            ),
          ),
        ),
      );
}
