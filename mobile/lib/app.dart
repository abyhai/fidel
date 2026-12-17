import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/design/fidel_icon.dart';
import 'core/design/fidel_theme.dart';
import 'core/localization/fidel_strings.dart';
import 'features/games/game_screen.dart';
import 'features/home/adventure_home.dart';
import 'features/library/fidel_library.dart';
import 'features/profiles/profile_screen.dart';
import 'features/reading/reading_screen.dart';

class FidelKidsApp extends StatefulWidget {
  const FidelKidsApp({super.key});
  @override
  State<FidelKidsApp> createState() => _FidelKidsAppState();
}

class _FidelKidsAppState extends State<FidelKidsApp> {
  bool amharic = false;
  int selected = 0;
  final visited = <int>{0};
  final journeyKey = GlobalKey(debugLabel: 'learning-journey');

  void select(int index) => setState(() {
        selected = index;
        visited.add(index);
      });

  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(amharic);
    final labels = [strings.home, strings.learn, strings.play, strings.read];
    const icons = [
      FidelIconType.home,
      FidelIconType.learn,
      FidelIconType.play,
      FidelIconType.read
    ];
    return MaterialApp(
      title: 'Fidel Kids · ፊደል ልጆች',
      debugShowCheckedModeBanner: false,
      locale: Locale(amharic ? 'am' : 'en'),
      supportedLocales: const [Locale('en'), Locale('am')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: fidelTheme(),
      home: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final stack = IndexedStack(key: journeyKey, index: selected, children: [
          AdventureHome(strings: strings, onSelect: select),
          if (visited.contains(1))
            FidelLibrary(strings: strings)
          else
            const SizedBox.shrink(),
          if (visited.contains(2))
            GameScreen(amharic: amharic)
          else
            const SizedBox.shrink(),
          if (visited.contains(3))
            ReadingScreen(amharic: amharic)
          else
            const SizedBox.shrink(),
        ]);
        final content = Column(children: [
          _header(context, wide),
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
                                        child: _Brand()),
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
                                                    amharic
                                                        ? 'በደስታ እንደግ።'
                                                        : 'You’ve got this!',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        height: 1.5)),
                                                const SizedBox(height: 6),
                                                Text(
                                                    amharic
                                                        ? 'ፊደል ልጆች'
                                                        : 'Let’s find something fun.',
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
      }),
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
                child: Align(alignment: Alignment.centerLeft, child: _Brand()))
          else
            Expanded(
                child: Text(amharic ? 'ፊደል እንማር!' : 'Ready, set, explore!',
                    style: const TextStyle(
                        fontSize: 13, color: FidelColors.muted))),
          TextButton(
              onPressed: () => setState(() => amharic = !amharic),
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12)),
              child: Text(amharic ? 'English' : 'አማርኛ',
                  style: const TextStyle(
                      fontFamily: 'NotoSansEthiopic', fontSize: 13))),
          const SizedBox(width: 6),
          if (wide)
            OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen())),
                icon: const FidelIcon(FidelIconType.people, size: 18),
                label: const Text('Family profiles'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16)))
          else
            IconButton(
                tooltip: 'Family profiles',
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

class _Brand extends StatelessWidget {
  const _Brand();
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Fidel Kids',
      child: SizedBox(
          width: 128,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 38,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: FidelColors.primary,
                        borderRadius: BorderRadius.circular(13)),
                    child: const Text('ፊ',
                        style: TextStyle(
                            fontFamily: 'NotoSansEthiopic',
                            fontSize: 26,
                            color: FidelColors.gold,
                            fontWeight: FontWeight.w700))),
                const SizedBox(width: 9),
                const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('fidel',
                          style: TextStyle(
                              fontSize: 27,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.5)),
                      SizedBox(height: 4),
                      Text('LITTLE ROOTS. BIG WORLDS.',
                          style: TextStyle(
                              fontSize: 5.7,
                              letterSpacing: .8,
                              fontWeight: FontWeight.w800,
                              color: FidelColors.muted)),
                    ]),
              ]))));
}
