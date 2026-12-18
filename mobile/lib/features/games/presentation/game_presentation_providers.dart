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
        title: GamePresentationText(
            english: 'Fidel Detective', amharic: 'ፊደል ፈልግ'),
        subtitle: GamePresentationText(
            english: 'Can you find the same letter?',
            amharic: 'ተመሳሳይ ፊደል ፈልግ።'),
        icon: FidelIconType.search,
        color: FidelColors.sky,
        placement: GamePlacement.playFeatured,
        destination: const FeaturedGameDestination(),
      ),
      GamePresentation(
        definitionId: 'family-train',
        title:
            GamePresentationText(english: 'Family Train', amharic: 'የፊደል ባቡር'),
        subtitle: GamePresentationText(
            english: 'Put the seven letters in order.',
            amharic: 'ፊደሎቹን በቅደም ተከተል ምረጥ።'),
        icon: FidelIconType.train,
        color: FidelColors.peach,
        placement: GamePlacement.playAdventure,
        destination: AdventureGameDestination(
            createWidget: ({required amharic}) =>
                FamilyTrainScreen(amharic: amharic)),
      ),
      GamePresentation(
        definitionId: 'personalized-practice',
        title:
            GamePresentationText(english: 'My practice', amharic: 'የእኔ ልምምድ'),
        subtitle: GamePresentationText(
            english: 'A little review, just for you.', amharic: 'የፊደል ልምምድ።'),
        icon: FidelIconType.leaf,
        color: FidelColors.mint,
        placement: GamePlacement.playAdventure,
        destination: AdventureGameDestination(
            createWidget: ({required amharic}) =>
                PersonalizedPractice(amharic: amharic)),
      ),
      GamePresentation(
        definitionId: 'word-builder',
        title: GamePresentationText(
            english: 'Reading Academy', amharic: 'የንባብ ትምህርት'),
        subtitle: GamePresentationText(
            english: 'Pick a picture. Build its word!',
            amharic: 'ፊደሎቹን በቅደም ተከተል ምረጥ'),
        icon: FidelIconType.read,
        color: FidelColors.sky,
        placement: GamePlacement.readEmbedded,
        destination: const EmbeddedReadGameDestination(),
      ),
    ]);
