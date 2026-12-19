import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:flutter/material.dart';
import '../../core/localization/fidel_language_scope.dart';
import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/reading/reading_catalog.dart';
import 'reading_library_controls.dart';
import 'word_illustration.dart';

/// Browsing only. Pages and rereading never create assessment or mastery data.
class StoryForestScreen extends StatelessWidget {
  const StoryForestScreen({super.key, required this.amharic, this.catalog});
  final bool amharic;
  final ReadingCatalog? catalog;

  @override
  Widget build(BuildContext context) {
    final amharic =
        FidelLanguageScope.amharicOf(context, fallback: this.amharic);
    final content = catalog ?? ReadingCatalog.bundled;
    final passages = content.approvedPassages;
    return Scaffold(
      appBar:
          AppBar(title: Text(FidelStrings(amharic).message('s_9ca5d51db0b4'))),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const Center(child: MascotImage(mascot: FidelMascot.buna, size: 120)),
          const SizedBox(height: 16),
          if (passages.isEmpty) ...[
            Text(FidelStrings(amharic).message('s_f1016715c34d'),
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(FidelStrings(amharic).message('s_c06c5514c6ee')),
          ] else ...[
            for (final passage in passages)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      title: Text(passage.title),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => StoryReaderScreen(
                                  amharic: amharic,
                                  catalog: content,
                                  passageId: passage.id))),
                    ),
                  )),
          ],
          const SizedBox(height: 24),
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(FidelStrings(amharic).message('s_dcd7b65448c5'))),
        ]),
      )),
    );
  }
}

class StoryReaderScreen extends StatefulWidget {
  const StoryReaderScreen(
      {super.key,
      required this.amharic,
      required this.catalog,
      required this.passageId});
  final bool amharic;
  final ReadingCatalog catalog;
  final String passageId;
  @override
  State<StoryReaderScreen> createState() => _StoryReaderScreenState();
}

class _StoryReaderScreenState extends State<StoryReaderScreen> {
  int page = 0;
  int revision = 0;
  bool large = false;
  final scroll = ScrollController();

  @override
  void didUpdateWidget(covariant StoryReaderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.catalog, widget.catalog) ||
        oldWidget.passageId != widget.passageId) {
      page = 0;
      revision++;
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void turn(int next, int expectedRevision) {
    final passage = widget.catalog.approvedPassages
        .where((item) => item.id == widget.passageId)
        .firstOrNull;
    if (!mounted ||
        expectedRevision != revision ||
        passage == null ||
        next < 0 ||
        next >= passage.pages.length) {
      return;
    }
    setState(() {
      page = next;
      revision++;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final passage = widget.catalog.approvedPassages
        .where((item) => item.id == widget.passageId)
        .firstOrNull;
    final am = FidelLanguageScope.amharicOf(context, fallback: widget.amharic);
    final currentPage = page;
    final currentRevision = revision;
    return Scaffold(
      appBar: AppBar(
          title: Text(
              passage?.title ?? (FidelStrings(am).message('s_9ca5d51db0b4')))),
      body: passage == null
          ? Center(child: Text(FidelStrings(am).message('s_db6bf58178a7')))
          : Center(
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.all(24),
                  children: [
                    ReadingDisplayControl(
                        large: large,
                        amharic: am,
                        onChanged: (value) => setState(() => large = value)),
                    const SizedBox(height: 20),
                    Semantics(
                        liveRegion: true,
                        child: Text(FidelStrings(am).message('s_780be8f8f829',
                            [page + 1, passage.pages.length]))),
                    const SizedBox(height: 16),
                    Center(
                        child: ExcludeSemantics(
                            child: CustomPaint(
                                size: const Size(240, 200),
                                painter: WordIllustration(widget.catalog
                                    .illustration(
                                        passage.pages[page].illustrationId)
                                    .legacyIndex)))),
                    const SizedBox(height: 24),
                    Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                            color: FidelColors.paper,
                            borderRadius: BorderRadius.circular(24)),
                        child: Text(passage.pages[page].text,
                            style: TextStyle(
                                fontSize: large ? 36 : 26,
                                height: 1.7,
                                color: FidelColors.ink))),
                    const SizedBox(height: 24),
                    Wrap(spacing: 16, runSpacing: 12, children: [
                      OutlinedButton(
                          onPressed: page == 0
                              ? null
                              : () => turn(currentPage - 1, currentRevision),
                          child:
                              Text(FidelStrings(am).message('s_da9e2e9f1091'))),
                      if (page + 1 < passage.pages.length)
                        FilledButton(
                            onPressed: () =>
                                turn(currentPage + 1, currentRevision),
                            child: Text(
                                FidelStrings(am).message('s_3b64826e30d8')))
                      else
                        FilledButton(
                            onPressed: () => turn(0, currentRevision),
                            child: Text(
                                FidelStrings(am).message('s_fcfcbbe55338'))),
                    ]),
                  ]),
            )),
    );
  }
}
