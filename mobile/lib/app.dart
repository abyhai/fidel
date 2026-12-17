import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/curriculum/fidel_catalog.dart';

class FidelKidsApp extends StatefulWidget {
  const FidelKidsApp({super.key});
  @override
  State<FidelKidsApp> createState() => _FidelKidsAppState();
}

class _FidelKidsAppState extends State<FidelKidsApp> {
  bool amharic = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fidel Kids',
    locale: Locale(amharic ? 'am' : 'en'),
    supportedLocales: const [Locale('en'), Locale('am')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7954C9)),
      scaffoldBackgroundColor: const Color(0xFFFFF9EE),
    ),
    home: Scaffold(
      appBar: AppBar(title: const Text('Fidel Kids · ፊደል ልጆች'),
        actions: [TextButton(onPressed: () => setState(() => amharic = !amharic),
          child: Text(amharic ? 'English' : 'አማርኛ'))]),
      body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 180, mainAxisExtent: 100,
            crossAxisSpacing: 12, mainAxisSpacing: 12),
          itemCount: FidelCatalog.families.length,
          itemBuilder: (context, index) {
            final family = FidelCatalog.families[index];
            return Card(child: InkWell(
              onTap: () => showDialog<void>(context: context, builder: (context) =>
                AlertDialog(title: Text(family.orders.first),
                  content: Wrap(spacing: 16, runSpacing: 16,
                    children: [for (final glyph in family.orders)
                      Text(glyph, style: const TextStyle(fontSize: 32))]),
                  actions: [TextButton(onPressed: () => Navigator.pop(context),
                    child: Text(amharic ? 'ዝጋ' : 'Close'))])),
              child: Center(child: Text(family.orders.first,
                style: const TextStyle(fontSize: 40))),
            ));
          },
        );
      })),
    ),
  );
}
