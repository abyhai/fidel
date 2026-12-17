import 'package:flutter/material.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/localization/fidel_strings.dart';

class AdventureHome extends StatelessWidget {
  const AdventureHome({super.key, required this.strings, required this.onSelect});
  final FidelStrings strings;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final am = strings.amharic;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [FidelColors.lavender, Color(0xFFFFF9EE)]),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(strings.welcome, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(am ? 'ፊደል እንማር!' : 'A little learning, a big adventure!'),
          ])),
          const MascotImage(mascot: FidelMascot.buna, size: 88),
        ]),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: () => onSelect(1),
        icon: const Icon(Icons.school_rounded), label: Text(strings.explore)),
      const SizedBox(height: 20),
      Text(am ? 'የትምህርት ጉዞ' : 'Adventure worlds',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth >= 650 ? 3 :
          constraints.maxWidth >= 420 ? 2 : 1;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          SizedBox(width: width, child: _WorldCard(
            title: am ? 'የፊደል ተራራ' : 'Fidel Mountain',
            subtitle: am ? 'ፊደል' : 'Discover letters',
            mascot: FidelMascot.tera, color: FidelColors.lavender,
            icon: Icons.terrain, onTap: () => onSelect(1))),
          SizedBox(width: width, child: _WorldCard(
            title: am ? 'የጨዋታ ገበያ' : 'Magic Market',
            subtitle: strings.play, mascot: FidelMascot.anbessa,
            color: FidelColors.sunshine, icon: Icons.storefront,
            onTap: () => onSelect(2))),
          SizedBox(width: width, child: _WorldCard(
            title: am ? 'የንባብ ደን' : 'Story Forest',
            subtitle: strings.read, mascot: FidelMascot.buna,
            color: FidelColors.green, icon: Icons.park,
            onTap: () => onSelect(3))),
        ]);
      }),
    ]);
  }
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({required this.title, required this.subtitle,
    required this.mascot, required this.color, required this.icon,
    required this.onTap});
  final String title, subtitle;
  final FidelMascot mascot;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: color, clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: InkWell(onTap: onTap, child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Icon(icon, color: const Color(0xFF24334B), size: 28),
          MascotImage(mascot: mascot, size: 72),
        ]),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(0xFF24334B))),
      ]),
    )),
  );
}
