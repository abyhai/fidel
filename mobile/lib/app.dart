import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/design/adventure_card.dart';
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
            0 => ListView(padding: const EdgeInsets.all(20), children: [
              Text(strings.welcome, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              GridView(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: wide ? 3 : (constraints.maxWidth < 360 ? 1 : 2),
                  mainAxisExtent: 220.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0).toDouble(),
                  crossAxisSpacing: 12, mainAxisSpacing: 12,
                ),
                children: [
                  AdventureCard(title: strings.explore, icon: icons[1],
                    color: FidelColors.lavender, onTap: () => select(1)),
                  AdventureCard(title: strings.play, icon: icons[2],
                    color: FidelColors.sunshine, onTap: () => select(2)),
                  AdventureCard(title: strings.read, icon: icons[3],
                    color: FidelColors.green, onTap: () => select(3)),
                ]),
            ]),
            1 => FidelLibrary(strings: strings),
            _ => Center(child: Text(strings.pending)),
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
