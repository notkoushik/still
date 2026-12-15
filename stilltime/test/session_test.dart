import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:stilltime/core/data/app_updater.dart';
import 'package:stilltime/core/data/cloud_sync.dart';
import 'package:stilltime/core/models/session.dart';

void main() {
  final start = DateTime(2026, 12, 14, 23, 45);
  final end = DateTime(2026, 12, 15, 0, 20);
  final study = Session(1, Kind.study, 'SQL', start, end, topicId: 10);

  test('a cross-midnight session contributes to both dates only once', () {
    expect(study.onDay(start, end), const Duration(minutes: 15));
    expect(study.onDay(end, end), const Duration(minutes: 20));
    expect(study.onDay(midnight(end, 1), end), Duration.zero);
    expect(study.elapsed(end), const Duration(minutes: 35));
  });

  test('custom 4 AM study day keeps late-night session on one day', () {
    final boundaryDay = studyDateOf(end, 4); // 00:20 belongs to Dec 14
    expect(boundaryDay, DateTime(2026, 12, 14));
    final day = Day(boundaryDay, [study], end, boundaryHour: 4);
    expect(day.study, const Duration(minutes: 35));
    expect(
      Day(DateTime(2026, 12, 15), [study], end, boundaryHour: 4).study,
      Duration.zero,
    );
  });

  test('finds non-overlapping free slot for duration-only entry', () {
    final now = DateTime(2026, 12, 15, 18, 0);
    final existing = [
      Session(
        1,
        Kind.study,
        'Block',
        DateTime(2026, 12, 15, 17, 15),
        DateTime(2026, 12, 15, 18, 0),
      ),
    ];
    final slot = findFreeSlotForDuration(
      studyDay: DateTime(2026, 12, 15),
      duration: const Duration(minutes: 30),
      existing: existing,
      now: now,
    );
    expect(slot, isNotNull);
    expect(slot!.$1, DateTime(2026, 12, 15, 16, 45));
    expect(slot.$2, DateTime(2026, 12, 15, 17, 15));
  });

  test('a live session is reconstructed from a timestamp', () {
    final live = Session.decode({
      'id': 2,
      'kind': 'work',
      'title': '',
      'start': end.millisecondsSinceEpoch,
      'end': null,
      'topicId': 20,
      'focus': 3,
      'screenMs': 180000,
      'unlocks': 4,
      'nextStep': 'Finish PR tests',
      'isManual': true,
    });
    final now = end.add(const Duration(minutes: 50));
    final day = Day(now, [live, study], now);
    expect(day.study.inMinutes, 20);
    expect(day.work.inMinutes, 50);
    expect(day.total.inMinutes, 70);
    expect(day.byTopic[10], const Duration(minutes: 20));
    expect(day.byTopic[20], const Duration(minutes: 50));
    expect(live.focus, FocusLevel.deep);
    expect(live.screenDuration, const Duration(minutes: 3));
    expect(live.unlocks, 4);
    expect(live.nextStep, 'Finish PR tests');
    expect(live.isManual, isTrue);
    expect(clock(live.elapsed(now)), '00:50:00');
    expect(live.elapsed(start), Duration.zero);
  });

  test('paused and multi-segment sessions count only unpaused focus time', () {
    final t0 = DateTime(2026, 12, 15, 10, 0);
    final t1 = DateTime(2026, 12, 15, 10, 20);
    final t2 = DateTime(2026, 12, 15, 10, 35); // 15m paused gap
    final now = DateTime(2026, 12, 15, 10, 45);
    final pausedAndResumed = Session.decode({
      'id': 5,
      'kind': 'study',
      'title': 'Algorithms',
      'start': t0.millisecondsSinceEpoch,
      'end': null,
      'mode': 'pomodoro',
      'targetMs': 45 * 60000,
      'breakMs': 5 * 60000,
      'pausedAt': null,
      'accumulatedMs': 20 * 60000,
      'activeStart': t2.millisecondsSinceEpoch,
      'segments': [
        {'start': t0.millisecondsSinceEpoch, 'end': t1.millisecondsSinceEpoch},
        {'start': t2.millisecondsSinceEpoch, 'end': null},
      ],
    });
    expect(pausedAndResumed.elapsed(now), const Duration(minutes: 30));
    expect(pausedAndResumed.remaining(now), const Duration(minutes: 15));
    expect(pausedAndResumed.progress(now), closeTo(30 / 45, 0.001));

    final day = Day(now, [pausedAndResumed], now);
    expect(day.study, const Duration(minutes: 30));
  });

  test('break sessions do not inflate Study/Work totals', () {
    final t0 = DateTime(2026, 12, 15, 11, 0);
    final t1 = DateTime(2026, 12, 15, 11, 5);
    final brk = Session(
      9,
      Kind.study,
      'Break',
      t0,
      t1,
      mode: TimerMode.countdown,
      isBreak: true,
    );
    final day = Day(t1, [brk], t1);
    expect(day.total, Duration.zero);
  });

  test('hours do not wrap at midnight', () {
    expect(
      clock(const Duration(hours: 25, minutes: 2, seconds: 5)),
      '25:02:05',
    );
  });

  test('computes topic stats, weekly goal progress, and day groups', () {
    final now = DateTime(2026, 12, 15, 18, 0);
    final topics = [
      Topic(
        id: 10,
        name: 'DSA',
        kind: Kind.study,
        colorValue: 0xff2c7be5,
        goalMinutes: 120,
        pinned: true,
        createdAt: DateTime(2026, 12, 1),
      ),
      Topic(
        id: 20,
        name: 'API',
        kind: Kind.work,
        colorValue: 0xffeb7d3c,
        goalMinutes: 0,
        createdAt: DateTime(2026, 12, 1),
      ),
    ];
    final sessions = [
      Session(
        1,
        Kind.study,
        'Dijkstra',
        DateTime(2026, 12, 15, 9, 0),
        DateTime(2026, 12, 15, 10, 0),
        topicId: 10,
        focus: FocusLevel.deep,
      ),
      Session(
        2,
        Kind.work,
        'Auth fix',
        DateTime(2026, 12, 14, 20, 0),
        DateTime(2026, 12, 14, 20, 30),
        topicId: 20,
      ),
    ];
    final stats = computeTopicStats(
      topics,
      sessions,
      now,
      windowStart: midnight(now, -6),
    );
    expect(stats.first.topic.name, 'DSA');
    expect(stats.first.topic.pinned, isTrue);
    expect(stats.first.inWindow, const Duration(minutes: 60));
    expect(stats.first.weeklyProgress, closeTo(0.5, 0.001));
    expect(stats.first.deepCount, 1);

    final groups = groupSessionsByDay(sessions, now);
    expect(groups.length, 2);
    expect(dayHeading(groups[0].date, now), 'Today');
    expect(dayHeading(groups[1].date, now), 'Yesterday');
  });

  test('decodes ScreenDay, AppUsage, and fills date gaps', () {
    final day = ScreenDay.decode({
      'dateKey': '2026-12-15',
      'totalMs': 5400000,
      'productiveMs': 1800000,
      'distractionMs': 2400000,
      'neutralMs': 1200000,
      'unlocks': 19,
      'longestIdleMs': 3600000,
    });
    expect(day.total, const Duration(minutes: 90));
    expect(day.unlocks, 19);
    expect(day.longestIdle, const Duration(minutes: 60));

    final window = fillScreenWindow(
      {'2026-12-15': day},
      DateTime(2026, 12, 15, 12, 0),
      7,
    );
    expect(window.length, 7);
    expect(window.last.total, const Duration(minutes: 90));
    expect(window.first.total, Duration.zero);

    final app = AppUsage.decode({
      'packageName': 'com.termux',
      'appName': 'Termux',
      'category': 'productive',
      'durationMs': 1800000,
      'opens': 5,
    });
    expect(app.category, AppCategory.productive);
    expect(app.duration, const Duration(minutes: 30));
  });

  test('computes 24-hour focus & screen usage slices across boundaries', () {
    final dayDate = DateTime(2026, 12, 15);
    final now = DateTime(2026, 12, 15, 16, 0);
    final crossHourStudy = Session(
      11,
      Kind.study,
      'Graphs',
      DateTime(2026, 12, 15, 9, 40),
      DateTime(2026, 12, 15, 10, 25),
    );
    final afternoonWork = Session(
      12,
      Kind.work,
      'Deploy',
      DateTime(2026, 12, 15, 14, 0),
      DateTime(2026, 12, 15, 14, 50),
    );
    final hourlyMs = List<int>.filled(24, 0);
    hourlyMs[10] = 15 * 60000;
    hourlyMs[14] = 25 * 60000;
    final screenDay = ScreenDay.decode({
      'dateKey': '2026-12-15',
      'totalMs': 40 * 60000,
      'productiveMs': 15 * 60000,
      'distractionMs': 25 * 60000,
      'neutralMs': 0,
      'unlocks': 9,
      'longestIdleMs': 3600000,
      'hourlyMs': hourlyMs,
    });

    final slices = computeDayHours(
      dayDate,
      [crossHourStudy, afternoonWork],
      now,
      screenDay: screenDay,
    );
    expect(slices.length, 24);
    expect(slices[9].study, const Duration(minutes: 20));
    expect(slices[10].study, const Duration(minutes: 25));
    expect(slices[10].screen, const Duration(minutes: 15));
    expect(slices[14].work, const Duration(minutes: 50));
    expect(slices[14].screen, const Duration(minutes: 25));
  });

  test('encodes & merges Still Supabase cloud sync payloads cleanly', () {
    final topic = Topic(
      id: 7,
      name: 'SQL',
      kind: Kind.study,
      colorValue: 0xff2c7be5,
      goalMinutes: 180,
      createdAt: DateTime(2026, 12, 1),
    );
    final session = Session(
      3,
      Kind.study,
      'Joins',
      DateTime(2026, 12, 15, 9, 0),
      DateTime(2026, 12, 15, 9, 45),
      topicId: 7,
      focus: FocusLevel.deep,
      nextStep: 'Review window functions',
      accumulatedMs: 45 * 60000,
    );
    final topicRows = CloudSyncService.encodeTopicsRows([
      topic,
    ], userId: 'user-1');
    final sessionRows = CloudSyncService.encodeSessionsRows(
      [session],
      topicById: {7: topic},
      userId: 'user-1',
    );
    expect(topicRows.single['client_key'], 'study:sql');
    expect(sessionRows.single['topic_client_key'], 'study:sql');

    final merged =
        jsonDecode(
              CloudSyncService.buildMergeJsonFromCloudRows(
                topics: topicRows,
                sessions: sessionRows,
                screenDays: const [],
              ),
            )
            as Map<String, dynamic>;
    final outTopics = merged['topics'] as List;
    final outSessions = merged['sessions'] as List;
    expect(outTopics.single['name'], 'SQL');
    expect(outSessions.single['topicId'], outTopics.single['id']);
    expect(outSessions.single['nextStep'], 'Review window functions');
  });

  test('compares CI/CD semantic versions and build numbers cleanly', () {
    expect(AppUpdateService.normalizeVersionTag('v0.3.0+4'), '0.3.0');
    expect(
      AppUpdateService.isVersionNewer(
        latestVersion: '0.3.0',
        latestBuild: 3,
        currentVersion: '0.2.0',
        currentBuild: 2,
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isVersionNewer(
        latestVersion: '0.2.0',
        latestBuild: 3,
        currentVersion: '0.2.0',
        currentBuild: 2,
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isVersionNewer(
        latestVersion: '0.2.0',
        latestBuild: 2,
        currentVersion: '0.2.0',
        currentBuild: 2,
      ),
      isFalse,
    );
  });
}
