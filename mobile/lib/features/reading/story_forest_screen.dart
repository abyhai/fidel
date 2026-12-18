import 'package:flutter/material.dart';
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
    final content = catalog ?? ReadingCatalog.bundled;
    final passages = content.approvedPassages;
    return Scaffold(
      appBar: AppBar(title: Text(amharic ? 'የታሪክ ጫካ' : 'Story Forest')),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const Center(child: MascotImage(mascot: FidelMascot.buna, size: 120)),
          const SizedBox(height: 16),
          if (passages.isEmpty) ...[
            Text(amharic ? 'ታሪኮች በዝግጅት ላይ ናቸው' : 'Stories are growing',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(amharic
                ? 'አዳዲስ ታሪኮች እየተዘጋጁ ነው። እስከዚያ ቃላትን እንመልከት።'
                : 'New stories are on the way. Explore the word pictures with Buna while we prepare them.'),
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
              child: Text(amharic ? 'ወደ ቃላት ተመለስ' : 'Back to words')),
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
    final am = widget.amharic;
    final currentPage = page;
    final currentRevision = revision;
    return Scaffold(
      appBar: AppBar(
          title: Text(passage?.title ?? (am ? 'የታሪክ ጫካ' : 'Story Forest'))),
      body: passage == null
          ? Center(
              child:
                  Text(am ? 'ይህ ታሪክ አይገኝም።' : 'This story is not available.'))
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
                        child: Text(am
                            ? 'ገጽ ${page + 1} / ${passage.pages.length}'
                            : 'Page ${page + 1} of ${passage.pages.length}')),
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
                          child: Text(am ? 'ያለፈው ገጽ' : 'Previous page')),
                      if (page + 1 < passage.pages.length)
                        FilledButton(
                            onPressed: () =>
                                turn(currentPage + 1, currentRevision),
                            child: Text(am ? 'ቀጣዩ ገጽ' : 'Next page'))
                      else
                        FilledButton(
                            onPressed: () => turn(0, currentRevision),
                            child: Text(am ? 'እንደገና አንብብ' : 'Read again')),
                    ]),
                  ]),
            )),
    );
  }
}
