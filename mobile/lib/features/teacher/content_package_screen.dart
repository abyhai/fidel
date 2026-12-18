import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/content/content_package.dart';
import '../../core/content/content_providers.dart';
import '../../core/content/content_repository.dart';
import '../../core/content/content_review.dart';
import '../../core/documents/local_document_export.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/localization/fidel_strings.dart';
import '../../core/journey/journey_controller.dart';
import '../../core/journey/journey_preferences.dart';

/// Reached from grown-up-unlocked Teacher controls. No clipboard is read until
/// requested. Explicit confirmation precedes activation/rollback.
class ContentPackageScreen extends ConsumerStatefulWidget {
  const ContentPackageScreen({super.key});
  @override
  ConsumerState<ContentPackageScreen> createState() =>
      _ContentPackageScreenState();
}

class _ContentPackageScreenState extends ConsumerState<ContentPackageScreen> {
  final text = TextEditingController();
  ContentPackage? preview;
  String? notice;
  bool busy = false;
  bool get am => FidelLanguageScope.amharicOf(context,
      fallback: ref.read(journeyProvider).snapshot?.preferences.language ==
          AppLanguage.am);
  String tr(String key, [List<Object?> args = const []]) =>
      FidelStrings(am).message(key, args);
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<bool> confirm(String key) async =>
      await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  scrollable: true,
                  title: Text(tr(key)),
                  content: Text(tr('content.confirm_body')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(tr('content.cancel'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(tr('content.confirm')))
                  ])) ??
      false;

  Future<void> operation(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => notice = tr('content.failed'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> paste() => operation(() async {
        final value = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
        if (!mounted) return;
        if (value == null ||
            value.length > ContentPackage.maximumBytes ||
            utf8.encode(value).length > ContentPackage.maximumBytes) {
          throw const FormatException('Invalid clipboard content');
        }
        text.text = value;
        setState(() => preview = null);
      });
  void inspect() {
    if (busy) return;
    try {
      final value = ContentPackage.decode(text.text);
      setState(() {
        preview = value;
        notice = null;
      });
    } catch (_) {
      setState(() {
        preview = null;
        notice = tr('content.invalid');
      });
    }
  }

  Future<void> install() => operation(() async {
        final package = preview;
        if (package == null) return;
        requireLessonRuntime(package);
        if (!await confirm('content.activate') || !mounted) return;
        final repository = await ref.read(contentRepositoryProvider.future);
        await repository.activate(package.encode());
        if (mounted) {
          ref.invalidate(contentSelectionProvider);
          setState(() => notice = tr('content.saved'));
        }
      });
  Future<void> rollback() => operation(() async {
        if (!await confirm('content.rollback') || !mounted) return;
        final repository = await ref.read(contentRepositoryProvider.future);
        await repository.rollback();
        if (mounted) {
          ref.invalidate(contentSelectionProvider);
          setState(() => notice = tr('content.saved'));
        }
      });
  Future<void> export(ContentPackage package) => operation(() async {
        final result = await exportLocalDocument(
            'fidel-content-${package.contentHash.substring(0, 32)}.json',
            'application/json',
            Uint8List.fromList(utf8.encode(package.encode())));
        if (mounted) {
          setState(() => notice = tr(result == DocumentExportResult.exported
              ? 'content.exported'
              : 'content.export_cancelled'));
        }
      });

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(contentSelectionProvider);
    return Scaffold(
        appBar: AppBar(title: Text(tr('content.title'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Text(tr('content.boundary')),
          selected.when(
              loading: () =>
                  LinearProgressIndicator(semanticsLabel: tr('content.title')),
              error: (_, __) => Column(children: [
                    Text(tr('content.failed')),
                    OutlinedButton(
                        onPressed: busy
                            ? null
                            : () {
                                ref.invalidate(contentRepositoryProvider);
                                ref.invalidate(contentSelectionProvider);
                              },
                        child: Text(tr('content.retry')))
                  ]),
              data: (selection) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selection.recovered) Text(tr('content.recovered')),
                        Text(selection.active == null
                            ? tr('content.bundled')
                            : tr('content.active', [
                                selection.active!.id,
                                selection.active!.version
                              ])),
                        Wrap(spacing: 8, children: [
                          OutlinedButton(
                              onPressed: busy || selection.active == null
                                  ? null
                                  : () => export(selection.active!),
                              child: Text(tr('content.export'))),
                          OutlinedButton(
                              onPressed: busy || !selection.canRollback
                                  ? null
                                  : rollback,
                              child: Text(tr('content.rollback'))),
                        ]),
                      ])),
          const SizedBox(height: 24),
          OutlinedButton(
              onPressed: busy ? null : paste, child: Text(tr('content.paste'))),
          TextField(
              controller: text,
              enabled: !busy,
              minLines: 3,
              maxLines: 8,
              inputFormatters: [
                LengthLimitingTextInputFormatter(ContentPackage.maximumBytes)
              ],
              decoration: InputDecoration(labelText: tr('content.input')),
              onChanged: (_) => setState(() {
                    preview = null;
                    notice = null;
                  })),
          OutlinedButton(
              onPressed: busy ? null : inspect,
              child: Text(tr('content.preview'))),
          if (preview != null) ...[
            Text(tr('content.preview_summary',
                [preview!.id, preview!.version, preview!.entries.length])),
            Text(tr(switch (preview!.review.state) {
              ContentReviewState.draft => 'content.review_draft',
              ContentReviewState.approved => 'content.review_approved',
              ContentReviewState.rejected => 'content.review_rejected',
            })),
            for (final source in preview!.sources)
              SelectableText('${source.reference} · ${source.revision}'),
            if (preview!.review.reviewer != null)
              SelectableText(tr('content.review_evidence', [
                preview!.review.reviewer,
                preview!.review.reference,
                preview!.review.reviewedAt!.toIso8601String()
              ])),
            for (final entry in preview!.entries.values
                .where((e) => e.kind.name == 'lesson'))
              Text(entry.title(am)),
            FilledButton(
                onPressed: busy || !preview!.review.approved ? null : install,
                child: Text(tr('content.activate'))),
          ],
          if (notice != null) Semantics(liveRegion: true, child: Text(notice!)),
        ]));
  }
}
