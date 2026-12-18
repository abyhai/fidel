import 'package:flutter/widgets.dart';
import '../../../core/localization/fidel_strings.dart';

import '../../../core/design/fidel_icon.dart';
import '../../../core/games/framework/game_registry.dart';

enum GamePlacement { playFeatured, playAdventure, readEmbedded }

/// Existing display copy, not a curriculum, skill or persisted activity ID.
final class GamePresentationText {
  factory GamePresentationText.localized(String key) => GamePresentationText(
      english: FidelStrings(false).message(key),
      amharic: FidelStrings(true).message(key));
  GamePresentationText({required this.english, required this.amharic}) {
    if (english.trim().isEmpty || amharic.trim().isEmpty) {
      throw const FormatException(
          'Both game presentation languages are required');
    }
  }
  final String english, amharic;

  String resolve({required bool amharic}) => amharic ? this.amharic : english;
}

sealed class GamePresentationDestination {
  const GamePresentationDestination();
}

/// The owner keeps its featured artwork, configuration and explicit Start flow.
final class FeaturedGameDestination extends GamePresentationDestination {
  const FeaturedGameDestination();
}

typedef LocalGameWidgetFactory = Widget Function({required bool amharic});

/// Builds only a local widget. It must never navigate, start a game or access
/// storage. The owner invokes it only after its fresh lifecycle/retirement guard.
final class AdventureGameDestination extends GamePresentationDestination {
  const AdventureGameDestination({required LocalGameWidgetFactory createWidget})
      : _createWidget = createWidget;
  final LocalGameWidgetFactory _createWidget;

  Widget build({required bool amharic}) => _createWidget(amharic: amharic);
}

/// Word Builder stays in the existing Read surface; this exposes no new route.
final class EmbeddedReadGameDestination extends GamePresentationDestination {
  const EmbeddedReadGameDestination();
}

final class GamePresentation {
  const GamePresentation({
    required this.definitionId,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.placement,
    required this.destination,
  });
  final String definitionId;
  final GamePresentationText title, subtitle;
  final FidelIconType icon;
  final Color color;
  final GamePlacement placement;
  final GamePresentationDestination destination;
}

/// Complete, ordered local presentation mappings for the supplied registry.
/// New renderings of an existing assessed task need a registration and mapping;
/// new assessed task kinds still need intentional evidence/storage contracts.
final class GamePresentationCatalog {
  GamePresentationCatalog({
    required GameRegistry registry,
    required Iterable<GamePresentation> entries,
  }) : entries = List.unmodifiable(entries) {
    final mapped = <String, GamePresentation>{};
    for (final entry in this.entries) {
      registry.require(entry.definitionId);
      if (mapped.containsKey(entry.definitionId)) {
        throw ArgumentError.value(
            entry.definitionId, 'definitionId', 'Duplicate game presentation');
      }
      final validDestination = switch (entry.placement) {
        GamePlacement.playFeatured =>
          entry.destination is FeaturedGameDestination,
        GamePlacement.playAdventure =>
          entry.destination is AdventureGameDestination,
        GamePlacement.readEmbedded =>
          entry.destination is EmbeddedReadGameDestination,
      };
      if (!validDestination) {
        throw ArgumentError('Game placement and destination disagree');
      }
      mapped[entry.definitionId] = entry;
    }
    if (registry.definitions.keys.any((id) => !mapped.containsKey(id))) {
      throw ArgumentError('Every registered game needs a presentation mapping');
    }
    final featuredEntries = this
        .entries
        .where((entry) => entry.placement == GamePlacement.playFeatured)
        .toList();
    if (featuredEntries.length != 1) {
      throw ArgumentError(
          'The Play surface requires exactly one featured game');
    }
    byId = Map.unmodifiable(mapped);
    featured = featuredEntries.single;
    adventures = List.unmodifiable(this
        .entries
        .where((entry) => entry.placement == GamePlacement.playAdventure));
    embeddedRead = List.unmodifiable(this
        .entries
        .where((entry) => entry.placement == GamePlacement.readEmbedded));
  }
  final List<GamePresentation> entries;
  late final Map<String, GamePresentation> byId;
  late final GamePresentation featured;
  late final List<GamePresentation> adventures, embeddedRead;

  GamePresentation require(String definitionId) =>
      byId[definitionId] ??
      (throw ArgumentError.value(
          definitionId, 'definitionId', 'Unknown game presentation'));
}
