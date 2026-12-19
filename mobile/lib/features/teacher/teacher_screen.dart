import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/curriculum/curriculum_metadata.dart';
import '../../core/curriculum/versioned_fidel_catalog.dart';
import '../../core/design/fidel_status_panel.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/documents/local_document_export.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';
import '../../core/learning/evidence_providers.dart';
import '../../core/progress/adaptive_plan.dart';
import '../../core/progress/matching_recommendations.dart';
import 'fidel_worksheet.dart';
import '../../core/content/content_providers.dart';
import '../games/personalized_practice.dart';
import 'content_package_screen.dart';

final teacherPlanProvider =
    FutureProvider.family<AdaptivePlan?, String>((ref, id) async {
  ref.watch(matchingSummaryRevisionProvider);
  final snapshot = ref.watch(journeyProvider).snapshot;
  final child = snapshot?.profiles.where((p) => p.id == id).firstOrNull;
  if (child == null) return null;
  final evidence = await ref.watch(learningEvidenceRepositoryProvider.future);
  return matchingRecommendations(await evidence.evidenceSummary(id),
      child.ageBand, ref.read(journeyClockProvider)());
});

/// Opened from unlocked Family controls; never writes observations from browsing.
class TeacherScreen extends ConsumerStatefulWidget {
  const TeacherScreen({super.key});
  @override
  ConsumerState<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends ConsumerState<TeacherScreen> {
  String? learnerId, notice;
  bool exporting = false;
  bool get am =>
      ref.read(journeyProvider).snapshot?.preferences.language ==
      AppLanguage.am;
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(am).message(key, args);
  Future<void> worksheet(int root) async {
    if (exporting || ref.read(learningStorageBusyProvider)) return;
    setState(() {
      exporting = true;
      notice = null;
    });
    try {
      final bytes = await buildFidelWorksheet(root: root, amharic: am);
      if (!mounted) return;
      final result = await exportLocalDocument(
          'fidel-family-${root.toRadixString(16)}-${am ? 'am' : 'en'}.pdf',
          'application/pdf',
          bytes);
      if (mounted) {
        setState(() => notice = switch (result) {
              DocumentExportResult.exported => tr('s_3d38bb23fd25'),
              DocumentExportResult.cancelled => tr('s_9df2eff5b43f'),
              DocumentExportResult.unavailable => tr('s_6341e2bb8e64'),
            });
      }
    } catch (_) {
      if (mounted) {
        setState(() => notice = tr('s_d3f225304427'));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(journeyProvider).snapshot;
    final content = ref.watch(contentSelectionProvider);
    final catalog = content.valueOrNull?.active?.toCatalog() ??
        VersionedFidelCatalog.current;
    catalog.requireValid();
    final profiles = snapshot?.profiles ?? [];
    final selected = profiles.any((p) => p.id == learnerId)
        ? learnerId
        : snapshot?.activeProfile?.id;
    final busy = ref.watch(learningStorageBusyProvider) || exporting;
    return Scaffold(
        appBar: AppBar(title: Text(tr('s_fae2d32edd34'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(tr('s_911d745d71ac'),
              style: Theme.of(context).textTheme.titleLarge),
          Text(tr('s_3ebfbf26db64')),
          OutlinedButton(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const ContentPackageScreen())),
              child: Text(tr('content.title'))),
          if (profiles.isNotEmpty) ...[
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
                isExpanded: true,
                itemHeight: null,
                value: selected,
                decoration: InputDecoration(labelText: tr('s_1b0c0b40d60a')),
                items: [
                  for (var i = 0; i < profiles.length; i++)
                    DropdownMenuItem(
                        value: profiles[i].id,
                        child: Text(tr('s_6d0b3c9c51f2', [i + 1])))
                ],
                onChanged:
                    busy ? null : (value) => setState(() => learnerId = value)),
            if (selected != null)
              ref.watch(teacherPlanProvider(selected)).when(
                  loading: () => Text(tr('s_f9081b73c1a7')),
                  error: (_, __) => TextButton(
                      onPressed: busy
                          ? null
                          : () => ref.invalidate(teacherPlanProvider(selected)),
                      child: Text(tr('s_b3d009fb2bea'))),
                  data: (plan) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            Text(tr('s_967eec53ceb9')),
                            if (plan != null) ...[
                              Text(tr('s_4b5f67ef009a', [plan.choices])),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                for (final item in plan.recommendations)
                                  Container(
                                      constraints:
                                          const BoxConstraints(maxWidth: 240),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                          color: FidelColors.lavender,
                                          borderRadius:
                                              BorderRadius.circular(14)),
                                      child: Text(
                                          '${String.fromCharCode(int.parse(item.target.item.itemId.split('.u').last, radix: 16))} · ${switch (item.reason) {
                                        AdaptiveReason.newTarget =>
                                          tr('s_c1d75c760f96'),
                                        AdaptiveReason.dueReview =>
                                          tr('s_be427b43912b'),
                                        AdaptiveReason.recovery =>
                                          tr('s_2dd3aef06ef1'),
                                      }}'))
                              ]),
                            ],
                          ])),
          ],
          const SizedBox(height: 24),
          Text(tr('s_32a3402df2cf'),
              style: Theme.of(context).textTheme.titleLarge),
          if (catalog.approvedLessons.isEmpty &&
              ref
                      .watch(contentSelectionProvider)
                      .valueOrNull
                      ?.active
                      ?.approvedLessons
                      .isNotEmpty !=
                  true)
            Text(tr('s_96765d8bcc81')),
          ref.watch(contentSelectionProvider).when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => Text(tr('content.failed')),
              data: (selection) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selection.recovered) Text(tr('content.recovered')),
                        if (selection.active != null) ...[
                          Text(tr('content.active', [
                            selection.active!.id,
                            selection.active!.version
                          ])),
                          Text(tr('content.active_learner')),
                          for (final lesson
                              in selection.active!.approvedLessons)
                            if ((lesson.data['ageBands'] as List).contains(
                                snapshot?.activeProfile?.ageBand.name))
                              OutlinedButton(
                                  onPressed: busy ||
                                          selected == null ||
                                          selected !=
                                              snapshot?.activeProfile?.id
                                      ? null
                                      : () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                              builder: (_) => PersonalizedPractice(
                                                  contentHash: selection
                                                      .active!.contentHash,
                                                  lessonId: lesson.id,
                                                  lessonLearnerId: selected))),
                                  child:
                                      Text(tr('content.lesson_start', [lesson.title(am)]))),
                        ],
                      ])),
          for (final lesson in catalog.approvedLessons)
            Text(lesson.items
                .map((r) => switch (catalog.resolve(r)) {
                      FidelGlyphDefinition(:final glyph) => glyph,
                      FidelFamilyDefinition(:final rootCodePoint) =>
                        String.fromCharCode(rootCodePoint),
                      FidelOrderDefinition(:final ordinal) => '$ordinal',
                      _ => throw StateError('Unresolved lesson reference'),
                    })
                .join(' ')),
          const SizedBox(height: 24),
          Text(tr('s_789b0f099707'),
              style: Theme.of(context).textTheme.titleLarge),
          for (final family in catalog.families)
            ExpansionTile(
                title: Text(family.glyphReferences
                    .map((r) =>
                        (catalog.resolve(r) as FidelGlyphDefinition).glyph)
                    .join('  ')),
                subtitle: Text(
                    family.metadata.status == CurriculumReviewStatus.approved
                        ? tr('s_9a342afa0cad')
                        : tr('s_bb0786c2417b')),
                children: [
                  Text(tr('s_0cea9e1e4ba0', [catalog.version])),
                  OutlinedButton(
                      onPressed:
                          busy ? null : () => worksheet(family.rootCodePoint),
                      child: Text(tr('s_547e1441e6b3')))
                ]),
          if (notice != null)
            Semantics(
                liveRegion: true,
                child: Text(notice!,
                    style: const TextStyle(color: FidelColors.ink))),
          if (exporting) const FidelStatusPanel(message: '…', loading: true),
        ]));
  }
}
