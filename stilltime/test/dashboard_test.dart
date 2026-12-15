import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stilltime/core/models/session.dart';
import 'package:stilltime/features/history/session_editor.dart';
import 'package:stilltime/main.dart';

void main() {
  testWidgets('starts work, stops it and opens history', (tester) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    final rows = <Map<String, dynamic>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'start') {
        rows.add({
          'id': 1,
          'kind': call.arguments['kind'],
          'title': '',
          'start': DateTime.now().millisecondsSinceEpoch,
          'end': null,
        });
      } else if (call.method == 'stop') {
        rows.single['end'] = DateTime.now().millisecondsSinceEpoch;
      }
      return rows;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    expect(rows.single['kind'], 'work');
    await tester.tap(find.text('Stop and save'));
    await tester.pumpAndSettle();
    expect(rows.single['end'], isNotNull);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Work session'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'creates topic, starts with topic, reflects focus, views Topics',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final rows = <Map<String, dynamic>>[];
      final topics = <Map<String, dynamic>>[];
      var nextTopicId = 1;
      var nextSessionId = 1;

      Map<String, dynamic> state() => {
        'sessions': rows,
        'topics': topics,
        'hasUsagePermission': false,
        'screenDays': const [],
        'todayApps': const [],
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        switch (call.method) {
          case 'saveTopic':
            topics.add({
              'id': nextTopicId++,
              'name': args['name'],
              'kind': args['kind'],
              'color': args['color'],
              'goalMinutes': args['goalMinutes'],
              'archived': args['archived'] ?? false,
              'createdAt': DateTime.now().millisecondsSinceEpoch,
            });
            break;
          case 'start':
            final tid = args['topicId'] as int?;
            final topic = topics.where((t) => t['id'] == tid).firstOrNull;
            rows.insert(0, {
              'id': nextSessionId++,
              'kind': args['kind'],
              'title': args['title'] ?? '',
              'start': DateTime.now().millisecondsSinceEpoch,
              'end': null,
              'topicId': tid,
              'topicName': topic?['name'],
              'topicColor': topic?['color'],
              'focus': null,
              'mode': args['mode'] ?? 'stopwatch',
              'targetMs': args['targetMs'],
              'breakMs': args['breakMs'],
              'isBreak': args['isBreak'] == true,
              'accumulatedMs': 0,
            });
            break;
          case 'stop':
            rows.first['end'] = DateTime.now().millisecondsSinceEpoch + 60000;
            rows.first['accumulatedMs'] = 60000;
            break;
          case 'updateMeta':
            final s = rows.firstWhere((r) => r['id'] == args['id']);
            if (args.containsKey('focus')) s['focus'] = args['focus'];
            if (args.containsKey('title')) s['title'] = args['title'];
            break;
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Topics'));
      await tester.pumpAndSettle();
      expect(find.text('No topics yet'), findsOneWidget);
      await tester.tap(find.text('Create custom topic'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'DSA');
      await tester.ensureVisible(find.text('Create topic'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create topic'));
      await tester.pumpAndSettle();
      expect(find.text('DSA'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
      await tester.pumpAndSettle();
      expect(rows.single['topicName'], 'DSA');
      expect(find.text('Stop and save'), findsOneWidget);

      await tester.tap(find.text('Stop and save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deep'));
      await tester.pumpAndSettle();
      expect(rows.single['focus'], 3);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('DSA'), findsWidgets);
      expect(find.textContaining('Deep'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'supports Pomodoro mode, pause/resume, and forgotten trim prompt',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final rows = <Map<String, dynamic>>[];
      int? trimSent;

      Map<String, dynamic> state({int? suggestedTrimAt}) => {
        'sessions': rows,
        'topics': const [],
        'hasUsagePermission': true,
        'screenDays': const [],
        'todayApps': const [],
        'suggestedTrimAt': suggestedTrimAt,
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        switch (call.method) {
          case 'start':
            rows.insert(0, {
              'id': 1,
              'kind': args['kind'],
              'title': args['title'] ?? '',
              'start': nowMs,
              'end': null,
              'mode': args['mode'],
              'targetMs': args['targetMs'],
              'breakMs': args['breakMs'],
              'isBreak': args['isBreak'] == true,
              'pausedAt': null,
              'accumulatedMs': 0,
              'activeStart': nowMs,
            });
            break;
          case 'pause':
            rows.first['pausedAt'] = nowMs + 10000;
            rows.first['accumulatedMs'] = 10000;
            break;
          case 'resume':
            rows.first['pausedAt'] = null;
            rows.first['activeStart'] = nowMs + 20000;
            break;
          case 'stop':
            trimSent = (args['trimAt'] as num?)?.toInt();
            rows.first['end'] = trimSent ?? (nowMs + 30000);
            break;
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      // Switch to Timer mode and start (includes 5m break suggestion)
      await tester.tap(find.text('Stopwatch  ·  Use timer'));
      await tester.pumpAndSettle();
      expect(find.text('25:00'), findsOneWidget);

      await tester.tap(find.text('Start study'));
      await tester.pumpAndSettle();
      expect(rows.single['mode'], 'pomodoro');
      expect(rows.single['targetMs'], 25 * 60000);
      expect(rows.single['breakMs'], 5 * 60000);

      // Pause and Resume
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Study paused'), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(find.text('Pause'), findsOneWidget);

      await tester.tap(find.text('Stop and save'));
      await tester.pumpAndSettle();
      expect(trimSent, isNull);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('renders Screen tab and updates app category', (tester) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    final todayKey = dateKeyFor(DateTime.now());
    var ytCategory = 'distraction';

    Map<String, dynamic> state() => {
      'sessions': const [],
      'topics': const [],
      'hasUsagePermission': true,
      'screenDays': [
        {
          'dateKey': todayKey,
          'totalMs': 5400000,
          'productiveMs': ytCategory == 'productive' ? 3600000 : 1800000,
          'distractionMs': ytCategory == 'distraction' ? 3600000 : 1800000,
          'neutralMs': 0,
          'unlocks': 15,
          'longestIdleMs': 2400000,
        },
      ],
      'todayApps': [
        {
          'packageName': 'com.google.android.youtube',
          'appName': 'YouTube',
          'category': ytCategory,
          'durationMs': 1800000,
          'opens': 6,
        },
      ],
    };

    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?) ?? {};
      if (call.method == 'setAppCategory') {
        ytCategory = args['category'] as String;
      } else if (call.method == 'getAppIcons') {
        return <String, Uint8List>{};
      } else if (call.method == 'screenAppsForRange') {
        return state()['todayApps'];
      }
      return state();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();

    expect(find.text('Screen time today'), findsOneWidget);
    expect(find.textContaining('15 unlocks'), findsOneWidget);

    await tester.tap(find.text('Screen'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('YouTube'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('YouTube'), findsOneWidget);

    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Productive').last);
    await tester.pumpAndSettle();
    expect(ytCategory, 'productive');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('adds session note and edits saved note cleanly', (tester) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final rows = <Map<String, dynamic>>[];

    Map<String, dynamic> state() => {
      'sessions': rows,
      'topics': const [],
      'hasUsagePermission': false,
      'screenDays': const [],
      'todayApps': const [],
    };

    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?) ?? {};
      if (call.method == 'start') {
        rows.insert(0, {
          'id': 1,
          'kind': args['kind'],
          'title': args['title'] ?? '',
          'start': nowMs,
          'end': null,
        });
      } else if (call.method == 'stop') {
        rows.first['end'] = nowMs + 60000;
        rows.first['accumulatedMs'] = 60000;
      } else if (call.method == 'updateMeta') {
        rows.first['title'] = args['title'];
      }
      return state();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SQL joins');
    await tester.tap(find.text('Save note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(find.text('SQL joins'), findsOneWidget);

    await tester.tap(find.text('Start study'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop and save'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Edit note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SQL window functions');
    await tester.tap(find.text('Save note'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(rows.first['title'], 'SQL window functions');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'records Next step, shows Continue card, pins topic, previews restore',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final rows = <Map<String, dynamic>>[];
      final topics = <Map<String, dynamic>>[
        {
          'id': 1,
          'name': 'SQL',
          'kind': 'study',
          'color': 0xff2c7be5,
          'goalMinutes': 120,
          'archived': false,
          'pinned': false,
          'createdAt': nowMs,
        },
      ];
      var restored = false;

      Map<String, dynamic> state() => {
        'sessions': rows,
        'topics': topics,
        'hasUsagePermission': false,
        'screenDays': const [],
        'todayApps': const [],
        'settings': {
          'studyDayHour': 0,
          'forgottenMinutes': 180,
          'hideWidgetNotes': false,
        },
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        switch (call.method) {
          case 'togglePinTopic':
            topics.first['pinned'] = !(topics.first['pinned'] == true);
            break;
          case 'start':
            final tid = args['topicId'] as int?;
            final t = topics.where((e) => e['id'] == tid).firstOrNull;
            rows.insert(0, {
              'id': rows.length + 1,
              'kind': args['kind'],
              'title': args['title'] ?? '',
              'nextStep': '',
              'start': nowMs,
              'end': null,
              'topicId': tid,
              'topicName': t?['name'],
              'topicColor': t?['color'],
            });
            break;
          case 'stop':
            rows.first['end'] = nowMs + 60000;
            rows.first['accumulatedMs'] = 60000;
            break;
          case 'updateMeta':
            final s = rows.firstWhere((r) => r['id'] == args['id']);
            if (args.containsKey('nextStep')) s['nextStep'] = args['nextStep'];
            break;
          case 'previewImportJson':
            return {
              'cancelled': false,
              'topicsCount': 2,
              'newTopicsCount': 1,
              'sessionsCount': 4,
              'newSessionsCount': 3,
              'skippedSessionsCount': 1,
              'screenDaysCount': 2,
            };
          case 'confirmImportJson':
            restored = true;
            return {
              'cancelled': false,
              'importedTopics': 1,
              'importedSessions': 3,
              'skippedSessions': 1,
              'state': state(),
            };
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      // Pin SQL on Topics tab
      await tester.tap(find.text('Topics'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.push_pin_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('1/3 pinned'), findsOneWidget);

      // Start SQL from Topics, stop, save a Next step
      await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop and save'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Next step'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next step'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Retry self join query 7');
      await tester.tap(find.text('Save next step'));
      await tester.pumpAndSettle();
      expect(rows.first['nextStep'], 'Retry self join query 7');

      // Dismiss reflection -> Continue SQL card shows up with 1-tap start
      await tester.ensureVisible(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue SQL'));
      await tester.pumpAndSettle();
      expect(find.text('Continue SQL'), findsOneWidget);
      expect(find.text('Next: Retry self join query 7'), findsOneWidget);

      await tester.tap(find.text('Continue SQL'));
      await tester.pumpAndSettle();
      expect(rows.length, 2);
      expect(rows.first['topicName'], 'SQL');

      // Test Settings & Backup restore preview dialog
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('No backup saved yet'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('No backup saved yet'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Restore from backup (JSON)'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Restore from backup (JSON)'));
      await tester.pumpAndSettle();
      expect(find.text('Restore backup?'), findsOneWidget);
      expect(find.textContaining('3 new'), findsOneWidget);

      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      expect(restored, isTrue);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('opens Focus Sounds sheet, switches track, syncs & pauses', (
    tester,
  ) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    var trackId = 'soul_pad';
    var isPlaying = false;
    var volume = 0.65;
    var syncWithTimer = true;

    Map<String, dynamic> audioState() => {
      'trackId': trackId,
      'isPlaying': isPlaying,
      'volume': volume,
      'syncWithTimer': syncWithTimer,
    };

    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?) ?? {};
      switch (call.method) {
        case 'audioPlay':
          trackId = (args['trackId'] as String?) ?? trackId;
          isPlaying = true;
          return audioState();
        case 'audioPause':
          isPlaying = false;
          return audioState();
        case 'audioVolume':
          volume = ((args['volume'] as num?) ?? volume).toDouble();
          return audioState();
        case 'audioSyncTimer':
          syncWithTimer = args['enabled'] == true;
          return audioState();
        default:
          return {
            'sessions': const [],
            'topics': const [],
            'hasUsagePermission': false,
            'screenDays': const [],
            'todayApps': const [],
            'audio': audioState(),
          };
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.headphones_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Focus Sounds'), findsOneWidget);
    expect(find.text('Soulful Pad'), findsOneWidget);
    expect(find.text('Midnight Rain'), findsOneWidget);

    await tester.tap(find.text('Midnight Rain'));
    await tester.pumpAndSettle();
    expect(trackId, 'rain');
    expect(isPlaying, isTrue);
    expect(find.text('Playing · Midnight Rain'), findsOneWidget);

    await tester.ensureVisible(find.text('Pause when timer stops'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause when timer stops'));
    await tester.pumpAndSettle();
    expect(syncWithTimer, isFalse);

    await tester.ensureVisible(find.text('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(isPlaying, isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'filters Study and Work history from Home and shows hourly periods',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final now = DateTime.now();
      final todayMidnight = midnight(now);
      final morningStart = todayMidnight.add(
        const Duration(hours: 9, minutes: 30),
      );
      final morningEnd = todayMidnight.add(
        const Duration(hours: 10, minutes: 15),
      );
      final afternoonStart = todayMidnight.add(
        const Duration(hours: 14, minutes: 10),
      );
      final afternoonEnd = todayMidnight.add(
        const Duration(hours: 14, minutes: 50),
      );
      final todayKey = dateKeyFor(now);
      final hourlyMs = List<int>.filled(24, 0);
      hourlyMs[14] = 20 * 60000;

      final payload = {
        'sessions': [
          {
            'id': 1,
            'kind': 'study',
            'title': 'SQL Joins',
            'start': morningStart.millisecondsSinceEpoch,
            'end': morningEnd.millisecondsSinceEpoch,
            'accumulatedMs': 45 * 60000,
          },
          {
            'id': 2,
            'kind': 'work',
            'title': 'PR Review',
            'start': afternoonStart.millisecondsSinceEpoch,
            'end': afternoonEnd.millisecondsSinceEpoch,
            'accumulatedMs': 40 * 60000,
          },
        ],
        'topics': const [],
        'hasUsagePermission': true,
        'screenDays': [
          {
            'dateKey': todayKey,
            'totalMs': 20 * 60000,
            'productiveMs': 20 * 60000,
            'distractionMs': 0,
            'neutralMs': 0,
            'unlocks': 4,
            'longestIdleMs': 3600000,
            'hourlyMs': hourlyMs,
          },
        ],
        'todayApps': const [],
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getAppIcons') return <String, Uint8List>{};
        return payload;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      // Home starts in Study mode -> Study timeline + Morning breakdown
      await tester.scrollUntilVisible(
        find.text("Today's study history"),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("Today's study history"), findsOneWidget);
      expect(find.text('SQL Joins'), findsOneWidget);
      expect(find.text('PR Review'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Study hours today'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Study hours today'), findsOneWidget);

      await tester.ensureVisible(find.text('Morning'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Morning'));
      await tester.pumpAndSettle();
      expect(find.text('Study 30m'), findsOneWidget);

      // Scroll back to top of Home to switch hero to Work
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Work'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text("Today's work history"),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("Today's work history"), findsOneWidget);
      expect(find.text('PR Review'), findsOneWidget);
      expect(find.text('SQL Joins'), findsNothing);

      // Tap Work summary card -> opens History pre-filtered to Work
      await tester.ensureVisible(find.text('40m').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('40m').first);
      await tester.pumpAndSettle();
      expect(find.text('PR Review'), findsOneWidget);
      expect(find.text('SQL Joins'), findsNothing);

      // Screen tab shows hourly Phone usage breakdown
      await tester.tap(find.text('Screen').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Afternoon'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Afternoon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afternoon'));
      await tester.pumpAndSettle();
      expect(find.text('20m phone usage'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('logs a past session cleanly on Playo-style slot timeline', (
    tester,
  ) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    final now = DateTime.now();
    final rows = <Map<String, dynamic>>[
      {
        'id': 1,
        'kind': 'study',
        'title': 'Earlier Block',
        'start': now
            .subtract(const Duration(minutes: 20))
            .millisecondsSinceEpoch,
        'end': now.millisecondsSinceEpoch,
        'accumulatedMs': 20 * 60000,
      },
    ];

    Map<String, dynamic> state() => {
      'sessions': rows,
      'topics': const [],
      'hasUsagePermission': false,
      'screenDays': const [],
      'todayApps': const [],
    };

    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?) ?? {};
      if (call.method == 'save') {
        rows.add({
          'id': 2,
          'kind': args['kind'],
          'title': args['title'] ?? '',
          'start': args['start'],
          'end': args['end'],
          'isManual': true,
        });
      }
      return state();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Log a past session'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(
      find.text('Already filled on this day (tap ruler or open slot below)'),
      findsOneWidget,
    );
    expect(find.textContaining('Earlier Block'), findsWidgets);
    expect(find.text('Save 30m Study'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Graph BFS');
    await tester.ensureVisible(find.text('Save 30m Study'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save 30m Study'));
    await tester.pumpAndSettle();

    expect(rows.length, 2);
    expect(rows.last['title'], 'Graph BFS');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opens Cloud Sync sheet cleanly from Settings & Backup', (
    tester,
  ) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      return {
        'sessions': const [],
        'topics': const [],
        'hasUsagePermission': false,
        'screenDays': const [],
        'todayApps': const [],
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Cloud sync (Supabase)'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Cloud sync (Supabase)'));
    await tester.pumpAndSettle();

    expect(find.text('Cloud Sync'), findsOneWidget);
    expect(find.text('Supabase Project URL'), findsOneWidget);
    expect(find.text('Save Supabase project'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'opens Profile page, edits name, and displays Permissions in Settings',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      var profileName = '';
      var profileRole = '';

      Map<String, dynamic> state() => {
        'sessions': const [],
        'topics': const [],
        'hasUsagePermission': false,
        'permissions': {
          'usageAccess': false,
          'notifications': true,
          'exactAlarms': false,
        },
        'screenDays': const [],
        'todayApps': const [],
        'settings': {
          'profileName': profileName,
          'profileRole': profileRole,
          'dailyGoalMinutes': 120,
        },
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        if (call.method == 'setSetting') {
          if (args['key'] == 'profile_name') {
            profileName = args['value'] as String;
          } else if (args['key'] == 'profile_role') {
            profileRole = args['value'] as String;
          }
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      // Check Settings page Permissions & CI/CD Updates card
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Permissions'), findsOneWidget);
      expect(find.text('1/3 active'), findsOneWidget);
      expect(find.text('Phone screen time (Usage access)'), findsOneWidget);
      expect(find.text('CI/CD App Updates'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);

      // Tap Profile shortcut inside Settings -> opens redesigned ProfilePage
      await tester.tap(find.text('Profile & Multi-User'));
      await tester.pumpAndSettle();
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text("Today's focus"), findsOneWidget);
      expect(find.text('All time'), findsOneWidget);
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('Your data'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Your name'),
        'Koushik',
      );
      await tester.ensureVisible(find.text('Save profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();

      expect(profileName, 'Koushik');
      expect(find.text('Koushik'), findsWidgets);

      // Open Backup & sync sheet from Profile -> verifies pre-filled Supabase URL
      await tester.ensureVisible(find.text('Backup & sync'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backup & sync'));
      await tester.pumpAndSettle();
      expect(
        find.text('https://cctxwodupxnibaymwrid.supabase.co'),
        findsWidgets,
      );

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'keeps Note field visible above keyboard inside Log a past session',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        return {
          'sessions': const [],
          'topics': const [],
          'hasUsagePermission': false,
          'screenDays': const [],
          'todayApps': const [],
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      final noteFinder = find.byType(TextFormField).first;
      await tester.ensureVisible(noteFinder);
      await tester.tap(noteFinder);
      await tester.pump();

      // Simulate the soft keyboard sliding up (300 logical dp at 3.0 DPR).
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      await tester.enterText(noteFinder, 'Focused notes stay visible');
      await tester.pumpAndSettle();

      final screenLogicalHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final keyboardTop = screenLogicalHeight - 300;
      final textRect = tester.getRect(find.text('Focused notes stay visible'));
      expect(textRect.bottom, lessThanOrEqualTo(keyboardTop));

      await tester.pumpWidget(const SizedBox());
    },
  );

  test('paused session activeSpans leave paused gaps open on the day', () {
    final now = DateTime(2026, 12, 15, 12, 5);
    final pausedLive = Session(
      10,
      Kind.study,
      '',
      DateTime(2026, 12, 15, 1, 14, 36),
      null,
      pausedAt: DateTime(2026, 12, 15, 11, 47, 12),
      accumulatedMs: 17000,
      segments: [
        Segment(
          DateTime(2026, 12, 15, 1, 14, 36),
          DateTime(2026, 12, 15, 1, 14, 40),
        ),
        Segment(
          DateTime(2026, 12, 15, 11, 47, 3),
          DateTime(2026, 12, 15, 11, 47, 12),
        ),
      ],
    );

    expect(
      pausedLive.overlapsInterval(
        DateTime(2026, 12, 15, 9, 0),
        DateTime(2026, 12, 15, 10, 0),
        now,
      ),
      isFalse,
    );
    expect(
      pausedLive.overlapsInterval(
        DateTime(2026, 12, 15, 11, 30),
        DateTime(2026, 12, 15, 12, 0),
        now,
      ),
      isTrue,
    );

    final gaps = findFreeGapsOnDay(
      studyDay: DateTime(2026, 12, 15),
      minDuration: const Duration(minutes: 30),
      existing: [pausedLive],
      now: now,
    );
    expect(gaps.length, greaterThanOrEqualTo(2));
    expect(
      gaps.any(
        (g) =>
            !g.$1.isAfter(DateTime(2026, 12, 15, 2, 0)) &&
            !g.$2.isBefore(DateTime(2026, 12, 15, 11, 45)),
      ),
      isTrue,
    );
  });

  testWidgets(
    'allows logging in paused gaps, offers inline Discard, and updates slot via scrubber',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final now = DateTime.now();
      final dayStart = midnight(now);
      final pausedStart = now.difference(dayStart).inMinutes > 60
          ? dayStart.add(const Duration(minutes: 10))
          : now.subtract(const Duration(minutes: 10));
      final rows = <Map<String, dynamic>>[
        {
          'id': 10,
          'kind': 'study',
          'title': '',
          'start': pausedStart.millisecondsSinceEpoch,
          'end': null,
          'pausedAt': pausedStart
              .add(const Duration(seconds: 15))
              .millisecondsSinceEpoch,
          'accumulatedMs': 15000,
          'segments': [
            {
              'start': pausedStart.millisecondsSinceEpoch,
              'end': pausedStart
                  .add(const Duration(seconds: 15))
                  .millisecondsSinceEpoch,
            },
          ],
        },
      ];

      Map<String, dynamic> state() => {
        'sessions': rows,
        'topics': const [],
        'hasUsagePermission': false,
        'screenDays': const [],
        'todayApps': const [],
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        if (call.method == 'discard') {
          rows.removeWhere((r) => r['id'] == args['id']);
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      expect(find.textContaining('Paused study timer'), findsOneWidget);
      final editorDiscard = find.descendant(
        of: find.byType(Editor),
        matching: find.text('Discard'),
      );
      expect(editorDiscard, findsOneWidget);
      if (now.difference(dayStart).inMinutes >= 50) {
        expect(find.text('Save 30m Study'), findsOneWidget);
        expect(find.textContaining('Overlaps'), findsNothing);
      }

      // Scrub the time slider if enabled on the current day.
      final sliderFinder = find.byType(Slider);
      if (sliderFinder.evaluate().isNotEmpty) {
        await tester.drag(sliderFinder, const Offset(-80, 0));
        await tester.pumpAndSettle();
      }

      // Discard the stale paused timer inline without closing the sheet.
      await tester.tap(editorDiscard);
      await tester.pumpAndSettle();

      expect(rows, isEmpty);
      expect(find.textContaining('Paused study timer'), findsNothing);
      expect(find.text('Log a past session'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'opens AuthPage cleanly from Profile and shows zero starter mock chips',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        return {
          'sessions': const [],
          'topics': const [],
          'hasUsagePermission': false,
          'screenDays': const [],
          'todayApps': const [],
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Topics'));
      await tester.pumpAndSettle();
      expect(find.text('No topics yet'), findsOneWidget);
      expect(find.text('+ DSA'), findsNothing);

      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Sign in or create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in or create account'));
      await tester.pumpAndSettle();

      expect(find.text('Sign in to Still'), findsWidgets);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Supabase Project URL'), findsNothing);
      expect(find.text('Connect DB'), findsNothing);

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Confirm password'), findsOneWidget);
      expect(find.text('Daily focus target'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'supports hero Discard for paused sessions and swipe-to-delete in History',
    (tester) async {
      const channel = MethodChannel('still/log');
      final messenger = tester.binding.defaultBinaryMessenger;
      final now = DateTime.now();
      final rows = <Map<String, dynamic>>[
        {
          'id': 1,
          'kind': 'study',
          'title': 'Accidental tap',
          'start': now
              .subtract(const Duration(seconds: 20))
              .millisecondsSinceEpoch,
          'end': null,
          'pausedAt': now.millisecondsSinceEpoch,
          'accumulatedMs': 20000,
        },
        {
          'id': 2,
          'kind': 'work',
          'title': 'Swipeable Block',
          'start': now
              .subtract(const Duration(minutes: 90))
              .millisecondsSinceEpoch,
          'end': now
              .subtract(const Duration(minutes: 45))
              .millisecondsSinceEpoch,
          'accumulatedMs': 45 * 60000,
        },
      ];

      Map<String, dynamic> state() => {
        'sessions': rows,
        'topics': const [],
        'hasUsagePermission': false,
        'screenDays': const [],
        'todayApps': const [],
      };

      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map?) ?? {};
        if (call.method == 'discard' || call.method == 'delete') {
          rows.removeWhere((r) => r['id'] == args['id']);
        }
        return state();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const StillApp());
      await tester.pumpAndSettle();

      // Paused timer on Today offers one-tap Discard
      expect(find.text('Discard'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(rows.length, 1);

      // History supports swipe-to-delete on completed sessions
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Swipeable Block'), findsOneWidget);
      await tester.drag(find.text('Swipeable Block'), const Offset(-450, 0));
      await tester.pumpAndSettle();
      expect(rows, isEmpty);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
