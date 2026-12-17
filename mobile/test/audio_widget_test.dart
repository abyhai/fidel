import 'dart:async';

import 'package:fidel_kids/core/audio/audio_preference_scope.dart';
import 'package:fidel_kids/core/audio/offline_audio_service.dart';
import 'package:fidel_kids/core/audio/pronunciation_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/audio_widget_fixture.dart';

void main() {
  for (final amharic in [false, true]) {
    testWidgets(
        'empty compiled audio stays disabled in locale $amharic and reduced motion',
        (tester) async {
      final fixture = AudioWidgetFixture(approved: false);
      try {
        await tester.pumpWidget(fixture.app(MediaQuery(
            data: const MediaQueryData(
                disableAnimations: true, textScaler: TextScaler.linear(2)),
            child: PronunciationButton(glyph: 'ሀ', amharic: amharic))));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<OutlinedButton>(
                    audioButton(amharic ? 'አዳምጥ' : 'Listen'))
                .onPressed,
            isNull);
        expect(find.text(amharic ? 'ድምፅ በቅርቡ' : 'Recording coming soon'),
            findsOneWidget);
        expect(fixture.transport.loaded, isEmpty);
        expect(fixture.transport.plays, 0);
      } finally {
        await fixture.close(tester);
      }
    });
  }

  testWidgets(
      'rapid callbacks load once, Stop cancels, and completion allows replay',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሀ', amharic: false)));
      await tester.pumpAndSettle();
      final play =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      play();
      play();
      await tester.pumpAndSettle();
      expect(fixture.transport.loaded, hasLength(1));
      expect(fixture.transport.plays, 1);
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 2);
      fixture.transport.complete();
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.completed);
      expect(tester.widget<OutlinedButton>(audioButton('Listen')).onPressed,
          isNotNull);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'glyph replacement rejects a late load and the previous glyph callback',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሀ', amharic: false)));
      await tester.pumpAndSettle();
      final oldPlay =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      fixture.transport.loadBarrier = Completer<void>();
      oldPlay();
      await tester.pump();
      await tester.pump();
      expect(fixture.transport.loaded, hasLength(1));
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሁ', amharic: false)));
      await tester.pump();
      oldPlay();
      fixture.transport.loadBarrier!.complete();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 0);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.loaded.last.glyphReference.itemId,
          'fidel.glyph.u1201');
      expect(fixture.transport.plays, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'hidden retained tab stops playback and cannot restart through a stale callback',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      Widget tab(bool visible) => AudioVisibilityScope(
          visible: visible,
          child: const PronunciationButton(glyph: 'ሀ', amharic: false));
      await tester.pumpWidget(fixture.app(tab(true)));
      await tester.pumpAndSettle();
      final oldPlay =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      oldPlay();
      await tester.pumpAndSettle();
      fixture.context.contextChanged();
      oldPlay(); // The selection fence takes effect even before the next frame.
      await tester.pumpWidget(fixture.app(tab(false)));
      await tester.pumpAndSettle();
      oldPlay();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 1);
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(tester.widget<OutlinedButton>(audioButton('Listen')).onPressed,
          isNull);
      await tester.pumpWidget(fixture.app(tab(true)));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 1);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 2);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'route push and pop cancel playback without stale route resurrection',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሀ', amharic: false)));
      await tester.pumpAndSettle();
      final oldPlay =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      oldPlay();
      await tester.pumpAndSettle();
      unawaited(fixture.navigator.currentState!.push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
              body: PronunciationButton(glyph: 'ሁ', amharic: false)))));
      oldPlay();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 1);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 2);
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(fixture.service.state.status, OfflineAudioStatus.idle);
      expect(fixture.transport.plays, 2);
      oldPlay();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 2);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets('disposing an older button never stops the newer playback owner',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      Widget buttons(bool both) => Column(children: [
            if (both)
              const PronunciationButton(
                  key: ValueKey('older'), glyph: 'ሀ', amharic: false),
            const PronunciationButton(
                key: ValueKey('newer'), glyph: 'ሁ', amharic: false),
          ]);
      await tester.pumpWidget(fixture.app(buttons(true)));
      await tester.pumpAndSettle();
      final first = find.descendant(
          of: find.byKey(const ValueKey('older')),
          matching: audioButton('Listen'));
      await tester.tap(first);
      await tester.pumpAndSettle();
      final newer = find.descendant(
          of: find.byKey(const ValueKey('newer')),
          matching: audioButton('Listen'));
      await tester.tap(newer);
      await tester.pumpAndSettle();
      final currentOwner = fixture.service.state.owner;
      final stops = fixture.transport.stops;
      await tester.pumpWidget(fixture.app(buttons(false)));
      await tester.pumpAndSettle();
      expect(fixture.transport.stops, stops);
      expect(fixture.service.isCurrentOwner(currentOwner!), isTrue);
      expect(fixture.service.state.status, OfflineAudioStatus.playing);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'mute during load cancels and sound-on never automatically replays',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሀ', amharic: false)));
      await tester.pumpAndSettle();
      final oldPlay =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      fixture.transport.loadBarrier = Completer<void>();
      oldPlay();
      await tester.pump();
      await tester.pump();
      fixture.context.setSoundEnabled(false);
      await tester.pumpAndSettle();
      oldPlay();
      fixture.transport.loadBarrier!.complete();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 0);
      expect(find.text('Sound is off'), findsOneWidget);
      fixture.context.setSoundEnabled(true);
      await tester.pumpAndSettle();
      oldPlay();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 0);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  testWidgets(
      'inactive lifecycle cancels load and resume requires a fresh gesture',
      (tester) async {
    final fixture = AudioWidgetFixture();
    try {
      await tester.pumpWidget(
          fixture.app(const PronunciationButton(glyph: 'ሀ', amharic: false)));
      await tester.pumpAndSettle();
      final oldPlay =
          tester.widget<OutlinedButton>(audioButton('Listen')).onPressed!;
      fixture.transport.loadBarrier = Completer<void>();
      oldPlay();
      await tester.pump();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      fixture.transport.loadBarrier!.complete();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      oldPlay();
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 0);
      await tester.tap(find.text('Listen'));
      await tester.pumpAndSettle();
      expect(fixture.transport.plays, 1);
    } finally {
      await fixture.close(tester);
    }
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'load failures remain bilingual and retryable in locale $amharic',
        (tester) async {
      final fixture = AudioWidgetFixture();
      try {
        await tester.pumpWidget(
            fixture.app(PronunciationButton(glyph: 'ሀ', amharic: amharic)));
        await tester.pumpAndSettle();
        fixture.transport.failLoad = true;
        await tester.tap(find.text(amharic ? 'አዳምጥ' : 'Listen'));
        await tester.pumpAndSettle();
        expect(
            find.text(amharic ? 'እንደገና ሞክር' : 'Audio unavailable. Try again.'),
            findsOneWidget);
        expect(fixture.transport.plays, 0);
        fixture.transport.failLoad = false;
        await tester.tap(find.text(amharic ? 'አዳምጥ' : 'Listen'));
        await tester.pumpAndSettle();
        expect(fixture.transport.plays, 1);
      } finally {
        await fixture.close(tester);
      }
    });
    testWidgets('terminal stop failure requires reopening in locale $amharic',
        (tester) async {
      final fixture = AudioWidgetFixture();
      try {
        await tester.pumpWidget(
            fixture.app(PronunciationButton(glyph: 'ሀ', amharic: amharic)));
        await tester.pumpAndSettle();
        final oldPlay = tester
            .widget<OutlinedButton>(audioButton(amharic ? 'አዳምጥ' : 'Listen'))
            .onPressed!;
        oldPlay();
        await tester.pumpAndSettle();
        fixture.transport.failStop = true;
        await tester.tap(find.text(amharic ? 'አቁም' : 'Stop'));
        await tester.pumpAndSettle();
        expect(
            find.text(amharic
                ? 'ድምፅ አይገኝም። እንደገና ለመሞከር መተግበሪያውን እንደገና ክፈት።'
                : 'Audio is unavailable. Reopen the app to try again.'),
            findsOneWidget);
        expect(
            tester
                .widget<OutlinedButton>(
                    audioButton(amharic ? 'አዳምጥ' : 'Listen'))
                .onPressed,
            isNull);
        final loads = fixture.transport.loaded.length;
        oldPlay();
        await tester.pumpAndSettle();
        expect(fixture.transport.loaded, hasLength(loads));
        expect(fixture.transport.plays, 1);
        expect(fixture.transport.disposals, 1);
      } finally {
        await fixture.close(tester);
      }
    });
  }
}
