import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/games/game_screen.dart';
import 'features/reading/reading_screen.dart';
import 'features/home/adventure_home.dart';
import 'core/design/fidel_theme.dart';
import 'core/localization/fidel_strings.dart';
import 'features/library/fidel_library.dart';
import 'features/profiles/profile_screen.dart';

class FidelKidsApp extends StatefulWidget {
  const FidelKidsApp({super.key});
  @override
  State<FidelKidsApp> createState() => _FidelKidsAppState();
}

class _FidelKidsAppState extends State<FidelKidsApp> {
  bool amharic = false;
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(amharic);
    final labels = [strings.home, strings.learn, strings.play, strings.read];
    const icons = [Icons.home_rounded, Icons.school_rounded,
      Icons.sports_esports_rounded, Icons.auto_stories_rounded];
    void select(int index) => setState(() => selected = index);
    return MaterialApp(
      title: 'Fidel Kids',
      locale: Locale(amharic ? 'am' : 'en'),
      supportedLocales: const [Locale('en'), Locale('am')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: fidelTheme(),
      home: Scaffold(
        appBar: AppBar(title: const Text('Fidel Kids · ፊደል ልጆች'),
          actions: [Builder(builder: (context) => IconButton(tooltip: 'Family profiles', icon: const Icon(Icons.people_outline),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen())))), TextButton(onPressed: () => setState(() => amharic = !amharic),
            child: Text(amharic ? 'English' : 'አማርኛ'))]),
        body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 800;
          final page = switch (selected) {
            0 => AdventureHome(strings: strings, onSelect: select),
            1 => FidelLibrary(strings: strings),
            2 => GameScreen(amharic: amharic),
            _ => ReadingScreen(amharic: amharic),
          };
          if (!wide) return page;
          return Row(children: [
            NavigationRail(selectedIndex: selected, onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              destinations: [for (var i = 0; i < labels.length; i++)
                NavigationRailDestination(icon: Icon(icons[i]), label: Text(labels[i]))]),
            Expanded(child: page),
          ]);
        })),
        bottomNavigationBar: LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth >= 800) return const SizedBox.shrink();
          return NavigationBar(selectedIndex: selected, onDestinationSelected: select,
            destinations: [for (var i = 0; i < labels.length; i++)
              NavigationDestination(icon: Icon(icons[i]), label: labels[i])]);
        }),
      ),
    );
  }
}
