import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/fidel_icon.dart';
import '../../../core/design/fidel_theme.dart';
import '../../../core/games/framework/game_registry.dart';
import '../family_train_screen.dart';
import '../matching_framework_providers.dart';
import '../personalized_practice.dart';
import 'game_presentation_catalog.dart';

/// Presentation composition follows the same registry override as round launch.
/// Screens retain their existing layout and own all guarded starts/navigation.
final gamePresentationCatalogProvider = Provider<GamePresentationCatalog>(
    (ref) => currentGamePresentationCatalog(ref.watch(gameRegistryProvider)));

GamePresentationCatalog currentGamePresentationCatalog(GameRegistry registry) =>
    GamePresentationCatalog(registry: registry, entries: [
      GamePresentation(
        definitionId: 'detective',
        title: GamePresentationText.localized('s_a7e5d5ee8e0a'),
        subtitle: GamePresentationText.localized('s_1f0fa3d8f005'),
        icon: FidelIconType.search,
        color: FidelColors.sky,
        placement: GamePlacement.playFeatured,
        destination: const FeaturedGameDestination(),
      ),
      GamePresentation(
        definitionId: 'family-train',
        title: GamePresentationText.localized('s_cfa312857a98'),
        subtitle: GamePresentationText.localized('s_ace2caec89db'),
        icon: FidelIconType.train,
        color: FidelColors.peach,
        placement: GamePlacement.playAdventure,
        destination: AdventureGameDestination(
            createWidget: ({required amharic}) =>
                FamilyTrainScreen(amharic: amharic)),
      ),
      GamePresentation(
        definitionId: 'personalized-practice',
        title: GamePresentationText.localized('s_ccdca2bce8bb'),
        subtitle: GamePresentationText.localized('s_5a038d059421'),
        icon: FidelIconType.leaf,
        color: FidelColors.mint,
        placement: GamePlacement.playAdventure,
        destination: AdventureGameDestination(
            createWidget: ({required amharic}) =>
                PersonalizedPractice(amharic: amharic)),
      ),
      GamePresentation(
        definitionId: 'word-builder',
        title: GamePresentationText.localized('s_2ee29de9dfb9'),
        subtitle: GamePresentationText.localized('s_fcca6881d25b'),
        icon: FidelIconType.read,
        color: FidelColors.sky,
        placement: GamePlacement.readEmbedded,
        destination: const EmbeddedReadGameDestination(),
      ),
    ]);
