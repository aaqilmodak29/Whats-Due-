@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_due/main.dart';
import 'package:whats_due/bands.dart';
import 'package:whats_due/models.dart';
import 'package:whats_due/store.dart';
import 'package:whats_due/updater.dart';
import 'package:whats_due/theme.dart';

/// Rendered snapshots of the design.
///
/// These exist because the design system is load-bearing — two colour channels
/// carrying two meanings, mono-for-data, the horizon strip — and none of that is
/// verifiable by asserting on strings. Regenerate with:
///
/// ```
/// flutter test --update-goldens test/golden_test.dart
/// ```
///
/// Caveat: font rasterisation differs between platforms, so these were captured
/// on Windows and will show diffs if regenerated elsewhere. Treat a diff as
/// "look at the image", not automatically as a bug.

/// The bundled fonts have to be handed to the engine explicitly; a widget test
/// otherwise renders every glyph as the fallback test font and the snapshot
/// tells you nothing about the typography.
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Inter', ['assets/fonts/Inter-Variable.ttf']);
  await load('PlexMono', [
    'assets/fonts/IBMPlexMono-Regular.ttf',
    'assets/fonts/IBMPlexMono-SemiBold.ttf',
  ]);

  // The icon font comes from the SDK, not this package, and is not present in a
  // test binary by default — without it every icon renders as a blank box and
  // the snapshot can't tell a missing glyph from a working one.
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.path;
  final iconFont = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFont.existsSync()) {
    await load('MaterialIcons', [iconFont.path]);
  } else {
    // Not fatal: the layout snapshots are still meaningful, but say so loudly
    // rather than quietly shipping boxes.
    // ignore: avoid_print
    print('WARNING: MaterialIcons not found at ${iconFont.path}');
  }
}

String _iso(int offsetDays) =>
    formatIsoDate(midnight().add(Duration(days: offsetDays)));

/// Fixed relative to today so the countdowns read naturally in the snapshot.
String _seed() => jsonEncode({
  'subjects': [
    {'id': 's1', 'name': 'Organic Chemistry', 'color': '#0E7C7B'},
    {'id': 's2', 'name': 'Statistics', 'color': '#2F5FA8'},
    {'id': 's3', 'name': 'Medieval History', 'color': '#7B3F61'},
  ],
  'items': [
    {
      'id': 'a1',
      'title': 'Reaction mechanisms problem set',
      'subjectId': 's1',
      'due': _iso(-2),
      'done': false,
      'tasks': [
        {'id': 't1', 'text': 'Q1-Q5', 'done': true},
        {'id': 't2', 'text': 'Q6-Q10', 'done': false},
      ],
    },
    {
      'id': 'a2',
      'title': 'Comparative essay',
      'subjectId': 's3',
      'due': _iso(1),
      'done': false,
      'tasks': [
        {'id': 't3', 'text': 'Draft outline', 'done': true},
        {'id': 't4', 'text': 'Find third source', 'done': true},
        {'id': 't5', 'text': 'Write body', 'done': false},
      ],
    },
    {
      'id': 'a3',
      'title': 'Regression assignment',
      'subjectId': 's2',
      'due': _iso(4),
      'done': false,
      'tasks': <Object>[],
    },
    {
      'id': 'a4',
      'title': 'Lab report: titration',
      'subjectId': 's1',
      'due': _iso(4),
      'done': false,
      'tasks': [
        {'id': 't6', 'text': 'Plot results', 'done': false},
      ],
    },
    {
      'id': 'a5',
      'title': 'Hypothesis testing worksheet',
      'subjectId': 's2',
      'due': _iso(9),
      'done': false,
      'tasks': <Object>[],
    },
    {
      'id': 'a6',
      'title': 'Crusades reading response',
      'subjectId': 's3',
      'due': _iso(12),
      'done': false,
      'tasks': <Object>[],
    },
    {
      'id': 'a7',
      'title': 'Read chapters 4-6',
      'subjectId': null,
      'due': '',
      'done': false,
      'tasks': <Object>[],
    },
    {
      'id': 'a8',
      'title': 'Week 3 problem set',
      'subjectId': 's2',
      'due': _iso(-9),
      'done': true,
      'tasks': <Object>[],
    },
  ],
});

Future<AppStore> _boot(
  WidgetTester tester,
  Size size, {
  String? seed,
  bool dark = false,
  bool onboarded = true,
  List<GradeBand>? bands,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  // The palette is global, so a dark snapshot must not leak into the next test.
  addTearDown(() => C.palette = Palette.light);

  SharedPreferences.setMockInitialValues({
    AppStore.storageKey: ?seed,
    if (dark) 'coursework:dark': true,
    if (onboarded) 'coursework:onboarded': true,
  });
  final store = AppStore();
  await store.init();
  if (bands != null) store.setBands(bands);
  await tester.pumpWidget(WhatsDueApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

/// Pinned so the snapshots are reproducible. Without this the seeded dates are
/// relative to the real clock, the rendered date line changes every day, and
/// these fail on any day but the one they were captured on.
final _fixedNow = DateTime(2026, 8, 6, 12);

/// Taps a bottom-nav destination. Goldens run without a semantics handle, so
/// this matches the visible label rather than the screen-reader one.
Future<void> _goTo(WidgetTester tester, String label) async {
  await tester.tap(find.text(label.toUpperCase()).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    clock = () => _fixedNow;
    await _loadFonts();
  });

  tearDownAll(() => clock = DateTime.now);

  testWidgets('phone, list', (tester) async {
    final store = await _boot(tester, const Size(430, 932), seed: _seed());
    // One card marked and one with only a total, so the snapshot carries all
    // three states of the mark rather than just the placeholder.
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a3'),
      earned: 30,
      outOf: 40,
    );
    store.setMarks(store.items.firstWhere((a) => a.id == 'a4'), outOf: 25);
    await tester.pumpAndSettle();
    await _goTo(tester, 'Assignments');
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-list.png'),
    );
  });

  testWidgets('phone, card expanded', (tester) async {
    await _boot(tester, const Size(430, 932), seed: _seed());
    await _goTo(tester, 'Assignments');
    await tester.tap(find.text('Comparative essay'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-expanded.png'),
    );
  });

  testWidgets('phone, task steps open', (tester) async {
    final store = await _boot(tester, const Size(430, 932), seed: _seed());
    await _goTo(tester, 'Assignments');
    await tester.tap(find.text('Comparative essay'));
    await tester.pumpAndSettle();

    final task = store.items.firstWhere((a) => a.id == 'a2').tasks.last;
    store.addSubtask(task, 'Pull three sources');
    store.addSubtask(task, 'Draft the argument');
    await tester.pumpAndSettle();
    await tester.tap(
      find.bySemanticsLabel('${task.text}, 0 of 2 steps done, tap to expand'),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-steps.png'),
    );
  });

  testWidgets('phone, grades', (tester) async {
    // Three subjects, one with two results so the snapshot covers marks being
    // added together — and one in each colour, since the whole point of the
    // colour coding is how the three read against each other.
    final store = await _boot(
      tester,
      const Size(430, 932),
      seed: _seed(),
      bands: kDefaultBands,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a1'),
      earned: 30,
      outOf: 40,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a4'),
      earned: 8,
      outOf: 10,
    );
    // Under the Pass mark: red.
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a3'),
      earned: 10,
      outOf: 25,
    );
    // Top band: green.
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a2'),
      earned: 46,
      outOf: 50,
    );
    await tester.pumpAndSettle();

    await _goTo(tester, 'Grades');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone-grades.png'),
    );
  });

  testWidgets('phone, dark grades', (tester) async {
    // The grade colours land on a card in both palettes, and red and green are
    // the two the night palette lifts — so the one place they all appear
    // together is worth a look after dark as well.
    final store = await _boot(
      tester,
      const Size(430, 932),
      seed: _seed(),
      bands: kDefaultBands,
      dark: true,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a3'),
      earned: 10,
      outOf: 25,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a2'),
      earned: 46,
      outOf: 50,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a1'),
      earned: 30,
      outOf: 40,
    );
    await tester.pumpAndSettle();

    await _goTo(tester, 'Grades');
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-dark-grades.png'),
    );
  });

  testWidgets('phone, add panel', (tester) async {
    await _boot(tester, const Size(430, 932), seed: _seed());
    await tester.tap(find.bySemanticsLabel('Add assignment'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-add.png'),
    );
  }, skip: false);

  testWidgets('phone, grades opened', (tester) async {
    // The dropdown is the point of this one: totals alone answer "how am I
    // going" but not "why".
    final store = await _boot(tester, const Size(430, 932), seed: _seed());
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a1'),
      earned: 30,
      outOf: 40,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a4'),
      earned: 8,
      outOf: 10,
    );
    await tester.pumpAndSettle();

    await _goTo(tester, 'Grades');
    await tester.tap(find.text('ORGANIC CHEMISTRY'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-grades-open.png'),
    );
  });

  testWidgets('phone, add panel with marks', (tester) async {
    await _boot(tester, const Size(430, 932), seed: _seed());
    await _goTo(tester, 'Assignments');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-add-marks.png'),
    );
  });

  testWidgets('phone, manage subjects', (tester) async {
    // Adding lives here now as well as in the add-assignment panel.
    await _boot(tester, const Size(430, 1500), seed: _seed());
    await _goTo(tester, 'Assignments');
    await tester.tap(find.bySemanticsLabel('Manage subjects or semesters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MANAGE SUBJECTS').last);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-subjects.png'),
    );
  });

  testWidgets('phone, empty', (tester) async {
    await _boot(tester, const Size(430, 932));
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-empty.png'),
    );
  });

  testWidgets('wide, list', (tester) async {
    await _boot(tester, const Size(1100, 900), seed: _seed());
    await _goTo(tester, 'Assignments');
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/wide-list.png'),
    );
  });

  testWidgets('phone, dark', (tester) async {
    await _boot(tester, const Size(430, 932), seed: _seed(), dark: true);
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-dark.png'),
    );
  });

  testWidgets('phone, dark card expanded', (tester) async {
    // The densest surface, where a missed colour pair would show up first.
    await _boot(tester, const Size(430, 932), seed: _seed(), dark: true);
    await tester.tap(find.text('Comparative essay'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-dark-expanded.png'),
    );
  });

  testWidgets('phone, edit sheet', (tester) async {
    // The marks boxes are the reason this snapshot exists: their labels are
    // the only thing saying which number goes where.
    //
    // Taller than a phone on purpose. At 932 the expanded card's EDIT row sits
    // underneath the nav bar, so the tap landed on GRADES instead and this
    // snapshot quietly captured the wrong page for several releases.
    final store = await _boot(tester, const Size(430, 1200), seed: _seed());
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a2'),
      outOf: 40,
      earned: 34,
    );
    await tester.pumpAndSettle();

    await _goTo(tester, 'Assignments');
    await tester.tap(find.text('Comparative essay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EDIT'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-edit.png'),
    );
  });

  testWidgets('phone, date picker', (tester) async {
    // Never had a snapshot, which is how "today" managed to render ink on ink
    // in both palettes without anything noticing.
    await _boot(tester, const Size(430, 932), seed: _seed());
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    // The empty date field shows its placeholder; tapping it opens the
    // calendar on today.
    await tester.tap(find.text('yyyy-mm-dd'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-datepicker.png'),
    );
  });

  testWidgets('phone, dark update banner', (tester) async {
    // The banner is highlighter-filled, and painted its text with ink — which
    // is near-white after dark, so the whole bar was unreadable.
    final store = await _boot(
      tester,
      const Size(430, 932),
      seed: _seed(),
      dark: true,
    );
    store.updater.offerForTest(
      const Release(
        tag: 'v1.9.9',
        version: '1.9.9',
        notes: '',
        apkUrl: 'https://example.invalid/whats-due.apk',
        apkBytes: 0,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-dark-banner.png'),
    );
  });

  testWidgets('phone, first run', (tester) async {
    // The one screen every new user sees, and the only place the letter-grade
    // question is asked unprompted.
    await _boot(tester, const Size(430, 932), seed: _seed(), onboarded: false);
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-welcome.png'),
    );
  });

  testWidgets('phone, first run with the bands open', (tester) async {
    // The band editor: five rows of name-and-bound that only make sense read
    // against each other, which is exactly what a snapshot can check.
    await _boot(tester, const Size(430, 1500), seed: _seed(), onboarded: false);
    await tester.tap(find.text('YES, SET THEM UP'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-welcome-bands.png'),
    );
  });

  testWidgets('phone, grades with a goal', (tester) async {
    // Letters beside the percentages, a goal on the subject, and the marks each
    // band would still take — the three surfaces the projection shows up on.
    final store = await _boot(
      tester,
      const Size(430, 1500),
      seed: _seed(),
      bands: kDefaultBands,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a1'),
      earned: 30,
      outOf: 40,
    );
    store.setMarks(store.items.firstWhere((a) => a.id == 'a4'), outOf: 60);
    store.setGoal(store.items.firstWhere((a) => a.id == 'a4'), 45);
    store.setSubjectGoal(store.subjects.first, 75);
    await tester.pumpAndSettle();

    await _goTo(tester, 'Grades');
    await tester.tap(find.text('ORGANIC CHEMISTRY'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-grades-goal.png'),
    );
  });

  testWidgets('phone, goal sheet', (tester) async {
    final store = await _boot(
      tester,
      const Size(430, 932),
      seed: _seed(),
      bands: kDefaultBands,
    );
    store.setMarks(
      store.items.firstWhere((a) => a.id == 'a1'),
      earned: 30,
      outOf: 40,
    );
    await tester.pumpAndSettle();

    await _goTo(tester, 'Grades');
    await tester.tap(find.text('SET A GOAL'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-goal-sheet.png'),
    );
  });

  testWidgets('phone, settings', (tester) async {
    // Tall, so the whole merged page is in one snapshot: sync, reminders,
    // backup, restore, updates and erasing used to be spread over two screens.
    await _boot(tester, const Size(430, 2000), seed: _seed());
    await _goTo(tester, 'Settings');
    await expectLater(
      find.byType(WhatsDueApp),
      matchesGoldenFile('goldens/phone-settings.png'),
    );
  });
}
