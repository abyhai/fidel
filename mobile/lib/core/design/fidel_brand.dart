import "package:flutter/material.dart";
import "fidel_theme.dart";
import '../localization/fidel_strings.dart';

class FidelBrand extends StatelessWidget {
  const FidelBrand({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(
        Localizations.maybeLocaleOf(context)?.languageCode == 'am');
    return Semantics(
        label: strings.message('brand.name'),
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
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(strings.message('brand.wordmark'),
                            style: const TextStyle(
                                fontSize: 27,
                                height: 1,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.5)),
                        const SizedBox(height: 4),
                        Text(strings.message('brand.tagline'),
                            style: const TextStyle(
                                fontSize: 5.7,
                                letterSpacing: .8,
                                fontWeight: FontWeight.w800,
                                color: FidelColors.muted)),
                      ]),
                ]))));
  }
}
