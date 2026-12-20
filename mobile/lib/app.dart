import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/audio/audio_preference_scope.dart';
import 'core/audio/audio_providers.dart';
import 'core/journey/journey_controller.dart';
import 'core/journey/journey_preferences.dart';
import 'core/learning/evidence_providers.dart';
import 'core/design/fidel_icon.dart';
import 'core/design/fidel_brand.dart';
import 'core/design/fidel_theme.dart';
import 'core/localization/fidel_strings.dart';
import 'core/localization/fidel_language_scope.dart';
import 'features/games/game_screen.dart';
import 'features/games/life_play_screen.dart';
import 'features/games/learner_switch_providers.dart';
import 'features/home/adventure_home.dart';
import 'features/adventure/adventure_providers.dart';
import 'features/library/fidel_library.dart';
import 'features/profiles/profile_screen.dart';
import 'features/reading/reading_screen.dart';
import 'features/journey/journey_landing.dart';
import 'features/journey/companion_picker.dart';

class FidelKidsApp extends ConsumerStatefulWidget {
  const FidelKidsApp({super.key});
  @override
  ConsumerState<FidelKidsApp> createState() => _FidelKidsAppState();
}

class _FidelKidsAppState extends ConsumerState<FidelKidsApp>
    with WidgetsBindingObserver {
  late final AudioContextController audioContext;
  late final FamilySwitchRequesterRegistry switchRequesters;
  bool get amharic =>
      ref.read(journeyProvider).snapshot?.preferences.language ==
      AppLanguage.am;
  int selected = 0;
  final visited = <int>{0};
  var journeyKey = GlobalKey(debugLabel: 'learning-journey');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    audioContext = ref.read(audioContextControllerProvider);
    switchRequesters = ref.read(familySwitchRequesterRegistryProvider);
    audioContext.setSoundEnabled(
        ref.read(journeyProvider).snapshot?.preferences.soundEnabled ?? true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    audioContext.contextChanged();
    switchRequesters.exposureChanged();
    super.dispose();
  }

  void select(int index) {
    if (!mounted || selected == index) return;
    if (index == 0) {
      ref.invalidate(homeRecommendationProvider);
      ref.invalidate(adventureViewProvider);
    }
    audioContext.contextChanged();
    switchRequesters.exposureChanged();
    setState(() {
      selected = index;
      visited.add(index);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(homeRecommendationProvider);
      ref.invalidate(adventureViewProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(restoredJourneyRevisionProvider, (previous, next) {
      if (previous == next) return;
      audioContext.contextChanged();
      switchRequesters.exposureChanged();
      setState(() {
        selected = 0;
        visited
          ..clear()
          ..add(0);
        journeyKey = GlobalKey(debugLabel: 'restored-learning-journey');
      });
      ref.invalidate(homeRecommendationProvider);
      ref.invalidate(adventureViewProvider);
    });
    ref.listen(
        journeyProvider.select((state) => state.snapshot?.activeProfile?.id),
        (previous, next) {
      if (previous != next) audioContext.contextChanged();
    });
    ref.listen(
        journeyProvider
            .select((state) => state.snapshot?.preferences.soundEnabled),
        (_, enabled) => audioContext.setSoundEnabled(enabled ?? true));
    final journey = ref.watch(journeyProvider);
    final storageBusy = ref.watch(learningStorageBusyProvider);
    final preferences = journey.snapshot?.preferences ?? const AppPreferences();
    final activeJourney = journey.snapshot?.activeProfile != null;
    final strings = FidelStrings(amharic);
    final labels = [strings.home, strings.learn, strings.play, strings.read];
    const icons = [
      FidelIconType.home,
      FidelIconType.learn,
      FidelIconType.play,
      FidelIconType.read
    ];
    return MaterialApp(
      title: strings.message('app.title'),
      debugShowCheckedModeBanner: false,
      locale: Locale(amharic ? 'am' : 'en'),
      supportedLocales: const [Locale('en'), Locale('am')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: fidelTheme(),
      navigatorObservers: [
        audioContext.navigatorObserver,
        switchRequesters.navigatorObserver
      ],
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              disableAnimations: preferences.effectiveReduceMotion(
                  MediaQuery.disableAnimationsOf(context))),
          child: FidelLanguageScope(
              amharic: amharic,
              child: AudioPreferenceScope(
                  soundEnabled: preferences.soundEnabled, child: child!))),
      home:
          JourneyLanding(child: LayoutBuilder(builder: (context, constraints) {
        // The rail needs room for both its destinations and the encouragement
        // card. Short landscape windows and large text use the bottom bar.
        final wide = constraints.maxWidth >= 900 &&
            constraints.maxHeight >= 600 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;
        final stack = IndexedStack(
            key: journeyKey,
            index: selected,
            children: [
              AudioVisibilityScope(
                  visible: activeJourney && selected == 0,
                  child: AdventureHome(
                      strings: strings,
                      onSelect: select,
                      lifeWorldsEnabled: activeJourney && !storageBusy,
                      onOpenLifeWorld: (homeContext, world) {
                        if (!mounted ||
                            selected != 0 ||
                            ModalRoute.of(homeContext)?.isCurrent != true ||
                            ref.read(learningStorageBusyProvider)) {
                          return;
                        }
                        final profile =
                            ref.read(journeyProvider).snapshot?.activeProfile;
                        if (profile == null) return;
                        Navigator.of(homeContext).push(MaterialPageRoute<void>(
                          builder: (_) => LifePlayScreen(
                              profile: profile,
                              amharic: amharic,
                              initialWorld: world),
                        ));
                      },
                      companion: mascotFor(journey
                              .snapshot?.activeLearnerPreferences?.companion ??
                          JourneyCompanion.buna),
                      onCompanionSelected: storageBusy
                          ? null
                          : (friend) {
                              final id = journey.snapshot?.activeProfile?.id;
                              if (id != null) {
                                ref.read(journeyProvider.notifier).companion(
                                    id,
                                    JourneyCompanion.values
                                        .byName(friend.name));
                              }
                            },
                      recommendation: ref.watch(homeRecommendationProvider),
                      onRetryRecommendation: storageBusy
                          ? null
                          : () async {
                              if (ref.read(learningStorageBusyProvider)) return;
                              await ref
                                  .read(journeyProvider.notifier)
                                  .retry(reopen: true);
                              if (mounted) {
                                ref.invalidate(homeRecommendationProvider);
                              }
                            })),
              if (visited.contains(1))
                AudioVisibilityScope(
                    visible: activeJourney && selected == 1,
                    child: FidelLibrary(strings: strings))
              else
                const SizedBox.shrink(),
              if (visited.contains(2))
                AudioVisibilityScope(
                    visible: activeJourney && selected == 2,
                    child: GameScreen(
                        key: const ValueKey('games-surface'), amharic: amharic))
              else
                const SizedBox.shrink(),
              if (visited.contains(3))
                AudioVisibilityScope(
                    visible: activeJourney && selected == 3,
                    child: ReadingScreen(
                        key: const ValueKey('reading-surface'),
                        amharic: amharic))
              else
                const SizedBox.shrink(),
            ]
                .asMap()
                .entries
                .map((entry) => ExcludeFocus(
                      excluding: selected != entry.key,
                      child: FocusTraversalGroup(
                          policy: ReadingOrderTraversalPolicy(),
                          child: entry.value),
                    ))
                .toList());
        final content = Column(children: [
          _header(context, wide),
          if (journey.failure != null)
            Material(
                color: FidelColors.peach,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: Row(children: [
                      Expanded(
                          child: Semantics(
                              liveRegion: true,
                              child: Text(FidelStrings(amharic)
                                  .message('s_de8accfb65f6')))),
                      TextButton(
                          onPressed: journey.busy
                              ? null
                              : () =>
                                  ref.read(journeyProvider.notifier).retry(),
                          child: Text(
                              FidelStrings(amharic).message('s_2e9970ae4100'))),
                    ]))),
          Expanded(
              child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: stack))),
        ]);
        return Scaffold(
          body: SafeArea(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                          Container(
                              width: 190,
                              decoration: const BoxDecoration(
                                  color: FidelColors.paper,
                                  border: Border(
                                      right: BorderSide(
                                          color: FidelColors.border))),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Padding(
                                        padding:
                                            EdgeInsets.fromLTRB(28, 30, 24, 32),
                                        child: FidelBrand()),
                                    Expanded(
                                        child: NavigationRail(
                                      extended: true,
                                      minExtendedWidth: 188,
                                      selectedIndex: selected,
                                      onDestinationSelected: select,
                                      groupAlignment: -1,
                                      destinations: [
                                        for (var i = 0; i < labels.length; i++)
                                          NavigationRailDestination(
                                            icon: _NavigationIcon(icons[i],
                                                index: i),
                                            selectedIcon: _NavigationIcon(
                                                icons[i],
                                                index: i,
                                                selected: true),
                                            label: Text(labels[i],
                                                style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                          )
                                      ],
                                    )),
                                    Padding(
                                        padding: const EdgeInsets.all(22),
                                        child: Container(
                                          padding: const EdgeInsets.all(17),
                                          decoration: BoxDecoration(
                                              color: FidelColors.mint
                                                  .withValues(alpha: .6),
                                              borderRadius:
                                                  BorderRadius.circular(20)),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const FidelIcon(
                                                    FidelIconType.sun,
                                                    size: 28),
                                                const SizedBox(height: 12),
                                                Text(
                                                    FidelStrings(amharic)
                                                        .message(
                                                            's_5313254aeb86'),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        height: 1.5)),
                                                const SizedBox(height: 6),
                                                Text(
                                                    FidelStrings(amharic)
                                                        .message(
                                                            's_883b6836ad04'),
                                                    style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            FidelColors.muted,
                                                        height: 1.6)),
                                              ]),
                                        )),
                                  ])),
                          Expanded(child: content),
                        ])
                  : content),
          bottomNavigationBar: wide
              ? null
              : DecoratedBox(
                  decoration: const BoxDecoration(
                      border:
                          Border(top: BorderSide(color: FidelColors.border))),
                  child: NavigationBar(
                      selectedIndex: selected,
                      onDestinationSelected: select,
                      destinations: [
                        for (var i = 0; i < labels.length; i++)
                          NavigationDestination(
                            icon: _NavigationIcon(icons[i], index: i),
                            selectedIcon: _NavigationIcon(icons[i],
                                index: i, selected: true),
                            label: labels[i],
                          )
                      ]),
                ),
        );
      })),
    );
  }

  Widget _header(BuildContext context, bool wide) => Container(
        constraints: const BoxConstraints(minHeight: 78),
        padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 20, vertical: 10),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: FidelColors.border))),
        child: Row(children: [
          if (!wide)
            const Expanded(
                child:
                    Align(alignment: Alignment.centerLeft, child: FidelBrand()))
          else
            Expanded(
                child: Text(FidelStrings(amharic).message('s_63825adf921b'),
                    style: const TextStyle(
                        fontSize: 13, color: FidelColors.muted))),
          TextButton(
              onPressed: ref.watch(journeyProvider).busy
                  ? null
                  : () => ref.read(journeyProvider.notifier).preferences(
                      AppPreferencesPatch(
                          language: amharic ? AppLanguage.en : AppLanguage.am)),
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12)),
              child: Text(FidelStrings(amharic).message('s_d9652d0b5098'),
                  style: const TextStyle(
                      fontFamily: 'NotoSansEthiopic', fontSize: 13))),
          const SizedBox(width: 6),
          if (wide)
            OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen())),
                icon: const FidelIcon(FidelIconType.people, size: 18),
                label:
                    Text(FidelStrings(amharic).message('nav.family_profiles')),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16)))
          else
            IconButton(
                tooltip: FidelStrings(amharic).message('nav.family_profiles'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen())),
                icon: const FidelIcon(FidelIconType.people, size: 23),
                style: IconButton.styleFrom(backgroundColor: FidelColors.mint)),
        ]),
      );
}

class _NavigationIcon extends StatelessWidget {
  const _NavigationIcon(this.type,
      {required this.index, this.selected = false});
  final FidelIconType type;
  final int index;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: const [
            FidelColors.lavender,
            FidelColors.sky,
            FidelColors.sunbeam,
            FidelColors.mint
          ][index],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? FidelColors.primary : Colors.transparent,
              width: 1.5),
        ),
        alignment: Alignment.center,
        child: FidelIcon(type,
            size: 25, color: selected ? FidelColors.primary : FidelColors.ink),
      );
}
