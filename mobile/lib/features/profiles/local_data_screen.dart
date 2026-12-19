import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/localization/fidel_strings.dart';

/// Factual preview data information, not a legal compliance certification.
class LocalDataScreen extends ConsumerWidget {
  const LocalDataScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback =
        ref.watch(journeyProvider).snapshot?.preferences.language ==
            AppLanguage.am;
    final strings =
        FidelStrings(FidelLanguageScope.amharicOf(context, fallback: fallback));
    return Scaffold(
        appBar: AppBar(title: Text(strings.message('privacy.title'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          for (final key in const [
            'privacy.records',
            'privacy.retention',
            'privacy.backups',
            'privacy.deletion',
            'privacy.exports',
            'privacy.network',
            'privacy.shared_device'
          ])
            Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(strings.message(key))),
        ]));
  }
}
