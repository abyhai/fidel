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
  String tr(String en, String am) => this.am ? am : en;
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
              DocumentExportResult.exported => tr(
                  'Worksheet export requested. Check your chosen destination.',
                  'ወረቀቱ እንዲላክ ተጠይቋል። የመረጡትን ቦታ ይፈትሹ።'),
              DocumentExportResult.cancelled =>
                tr('Export cancelled.', 'መላክ ተሰርዟል።'),
              DocumentExportResult.unavailable => tr(
                  'Document export is unavailable on this device.',
                  'በዚህ መሣሪያ ሰነድ መላክ አይገኝም።'),
            });
      }
    } catch (_) {
      if (mounted) {
        setState(() => notice = tr(
            'Worksheet could not be exported. Please retry.',
            'ወረቀቱን መላክ አልተቻለም። እንደገና ይሞክሩ።'));
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(journeyProvider).snapshot;
    final catalog = VersionedFidelCatalog.current..requireValid();
    final profiles = snapshot?.profiles ?? [];
    final selected = profiles.any((p) => p.id == learnerId)
        ? learnerId
        : snapshot?.activeProfile?.id;
    final busy = ref.watch(learningStorageBusyProvider) || exporting;
    return Scaffold(
        appBar: AppBar(title: Text(tr('Teacher Academy', 'የአስተማሪ አካዳሚ'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(
              tr('Explore the curriculum with a grown-up',
                  'ከአዋቂ ጋር የትምህርት ይዘቱን ይመልከቱ'),
              style: Theme.of(context).textTheme.titleLarge),
          Text(tr(
              'The inherited letter inventory is draft. Pronunciation, stroke order and beginner lesson sequences await educator review. Browsing and worksheets do not earn learning progress.',
              'የፊደል ዝርዝሩ ረቂቅ ነው። አጠራር፣ የአጻጻፍ ቅደም ተከተልና የጀማሪ ትምህርቶች የአስተማሪ ግምገማ ይጠብቃሉ። ማሰስና ወረቀቶች የመማር እድገት አይጨምሩም።')),
          if (profiles.isNotEmpty) ...[
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
                isExpanded: true,
                itemHeight: null,
                value: selected,
                decoration: InputDecoration(
                    labelText: tr('Learner starting point', 'የተማሪ መነሻ')),
                items: [
                  for (var i = 0; i < profiles.length; i++)
                    DropdownMenuItem(
                        value: profiles[i].id,
                        child: Text(tr('Explorer ${i + 1}', 'ተጫዋች ${i + 1}')))
                ],
                onChanged:
                    busy ? null : (value) => setState(() => learnerId = value)),
            if (selected != null)
              ref.watch(teacherPlanProvider(selected)).when(
                  loading: () => Text(tr('Opening saved observations…',
                      'የተቀመጡ ምልከታዎችን በመክፈት ላይ…')),
                  error: (_, __) => TextButton(
                      onPressed: busy
                          ? null
                          : () => ref.invalidate(teacherPlanProvider(selected)),
                      child:
                          Text(tr('Retry starting point', 'መነሻውን እንደገና ክፈት'))),
                  data: (plan) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            Text(tr(
                                'Visual matching only - provisional suggestion, not a reading placement.',
                                'በእይታ ማዛመድ ብቻ - ጊዜያዊ ሀሳብ ነው፤ የንባብ ደረጃ አይደለም።')),
                            if (plan != null) ...[
                              Text(tr(
                                  '${plan.choices} choices per prompt; allow hints and stop whenever comfortable.',
                                  'በእያንዳንዱ ጥያቄ ${plan.choices} ምርጫዎች፤ ፍንጭ ይፍቀዱ፣ ሲፈልጉ ያቁሙ።')),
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
                                          tr('Explore', 'ይመልከቱ'),
                                        AdaptiveReason.dueReview =>
                                          tr('Review', 'ክለሳ'),
                                        AdaptiveReason.recovery =>
                                          tr('Supported practice', 'በእገዛ ልምምድ'),
                                      }}'))
                              ]),
                            ],
                          ])),
          ],
          const SizedBox(height: 24),
          Text(tr('Reviewed lessons', 'የተገመገሙ ትምህርቶች'),
              style: Theme.of(context).textTheme.titleLarge),
          if (catalog.approvedLessons.isEmpty)
            Text(tr('No educator-approved lessons are bundled yet.',
                'እስካሁን በአስተማሪ የጸደቁ ትምህርቶች አልተካተቱም።')),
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
          Text(tr('Letter reference and copy sheets', 'የፊደል ማጣቀሻና የመቅጃ ወረቀቶች'),
              style: Theme.of(context).textTheme.titleLarge),
          for (final family in catalog.families)
            ExpansionTile(
                title: Text(family.glyphReferences
                    .map((r) =>
                        (catalog.resolve(r) as FidelGlyphDefinition).glyph)
                    .join('  ')),
                subtitle: Text(
                    family.metadata.status == CurriculumReviewStatus.approved
                        ? tr('Reviewed', 'የተገመገመ')
                        : tr('Draft - review pending', 'ረቂቅ - ግምገማ ይጠብቃል')),
                children: [
                  Text(tr('Reference snapshot: ${catalog.version}',
                      'የማጣቀሻ ስሪት፦ ${catalog.version}')),
                  OutlinedButton(
                      onPressed:
                          busy ? null : () => worksheet(family.rootCodePoint),
                      child: Text(
                          tr('Export draft copy sheet', 'ረቂቅ የመቅጃ ወረቀት ላክ')))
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
