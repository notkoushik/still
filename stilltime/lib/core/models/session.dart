enum Kind {
  study('Study'),
  work('Work');

  const Kind(this.label);
  final String label;
}

enum TimerMode {
  stopwatch('Flow'),
  countdown('Timer'),
  pomodoro('Pomo');

  const TimerMode(this.label);
  final String label;

  static TimerMode fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return TimerMode.stopwatch;
  }
}

enum FocusLevel {
  scattered(1, 'Scattered'),
  steady(2, 'Steady'),
  deep(3, 'Deep');

  const FocusLevel(this.code, this.label);
  final int code;
  final String label;

  static FocusLevel? fromCode(int? code) {
    for (final v in values) {
      if (v.code == code) return v;
    }
    return null;
  }
}

enum AppCategory {
  productive('Productive'),
  neutral('Neutral'),
  distraction('Distraction');

  const AppCategory(this.label);
  final String label;

  static AppCategory fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return AppCategory.neutral;
  }
}

class Segment {
  const Segment(this.start, this.end);
  final DateTime start;
  final DateTime? end;

  factory Segment.decode(Map data) => Segment(
    DateTime.fromMillisecondsSinceEpoch(data['start'] as int),
    data['end'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(data['end'] as int),
  );

  Duration inRange(DateTime rangeStart, DateTime rangeEnd, DateTime now) {
    final activeEnd = end ?? now;
    final from = start.isAfter(rangeStart) ? start : rangeStart;
    final until = activeEnd.isBefore(rangeEnd) ? activeEnd : rangeEnd;
    return until.isAfter(from) ? until.difference(from) : Duration.zero;
  }
}

class Topic {
  const Topic({
    required this.id,
    required this.name,
    required this.kind,
    required this.colorValue,
    this.goalMinutes = 0,
    this.archived = false,
    this.pinned = false,
    required this.createdAt,
  });

  final int id;
  final String name;
  final Kind kind;
  final int colorValue;
  final int goalMinutes;
  final bool archived;
  final bool pinned;
  final DateTime createdAt;

  factory Topic.decode(Map data) => Topic(
    id: data['id'] as int,
    name: data['name'] as String,
    kind: Kind.values.byName(data['kind'] as String),
    colorValue: (data['color'] as num).toInt(),
    goalMinutes: (data['goalMinutes'] as num?)?.toInt() ?? 0,
    archived: data['archived'] == true,
    pinned: data['pinned'] == true,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (data['createdAt'] as num?)?.toInt() ?? 0,
    ),
  );

  Duration get weeklyGoal => Duration(minutes: goalMinutes);
}

class Session {
  const Session(
    this.id,
    this.kind,
    this.title,
    this.start,
    this.end, {
    this.topicId,
    this.topicName,
    this.topicColor,
    this.focus,
    this.screenDuration,
    this.unlocks,
    this.mode = TimerMode.stopwatch,
    this.targetDuration,
    this.breakDuration,
    this.isBreak = false,
    this.isManual = false,
    this.nextStep = '',
    this.pausedAt,
    this.accumulatedMs = 0,
    this.activeStart,
    this.segments = const [],
  });

  final int id;
  final Kind kind;
  final String title;
  final DateTime start;
  final DateTime? end;
  final int? topicId;
  final String? topicName;
  final int? topicColor;
  final FocusLevel? focus;
  final Duration? screenDuration;
  final int? unlocks;
  final TimerMode mode;
  final Duration? targetDuration;
  final Duration? breakDuration;
  final bool isBreak;
  final bool isManual;
  final String nextStep;
  final DateTime? pausedAt;
  final int accumulatedMs;
  final DateTime? activeStart;
  final List<Segment> segments;

  bool get isLive => end == null;
  bool get isPaused => end == null && pausedAt != null;

  factory Session.decode(Map data) {
    final screenMs = (data['screenMs'] as num?)?.toInt();
    final targetMs = (data['targetMs'] as num?)?.toInt();
    final breakMs = (data['breakMs'] as num?)?.toInt();
    final pausedAtMs = (data['pausedAt'] as num?)?.toInt();
    final activeStartMs = (data['activeStart'] as num?)?.toInt();
    final rawSegments = (data['segments'] as List?) ?? const [];

    return Session(
      data['id'] as int,
      Kind.values.byName(data['kind'] as String),
      data['title'] as String,
      DateTime.fromMillisecondsSinceEpoch(data['start'] as int),
      data['end'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(data['end'] as int),
      topicId: (data['topicId'] as num?)?.toInt(),
      topicName: data['topicName'] as String?,
      topicColor: (data['topicColor'] as num?)?.toInt(),
      focus: FocusLevel.fromCode((data['focus'] as num?)?.toInt()),
      screenDuration: screenMs == null
          ? null
          : Duration(milliseconds: screenMs),
      unlocks: (data['unlocks'] as num?)?.toInt(),
      mode: TimerMode.fromName(data['mode'] as String?),
      targetDuration: targetMs == null
          ? null
          : Duration(milliseconds: targetMs),
      breakDuration: breakMs == null ? null : Duration(milliseconds: breakMs),
      isBreak: data['isBreak'] == true,
      isManual: data['isManual'] == true,
      nextStep: (data['nextStep'] as String?) ?? '',
      pausedAt: pausedAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(pausedAtMs),
      accumulatedMs: (data['accumulatedMs'] as num?)?.toInt() ?? 0,
      activeStart: activeStartMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(activeStartMs),
      segments: [for (final s in rawSegments) Segment.decode(s as Map)],
    );
  }

  Map<String, dynamic> toRestorePayload() => {
    'kind': kind.name,
    'title': title,
    'nextStep': nextStep,
    'start': start.millisecondsSinceEpoch,
    'end': end?.millisecondsSinceEpoch,
    'topicId': topicId,
    'focus': focus?.code,
    'screenMs': screenDuration?.inMilliseconds,
    'unlocks': unlocks,
    'mode': mode.name,
    'targetMs': targetDuration?.inMilliseconds,
    'breakMs': breakDuration?.inMilliseconds,
    'isBreak': isBreak,
    'isManual': isManual,
    'accumulatedMs': accumulatedMs,
    'segments': [
      for (final seg in segments)
        {
          'start': seg.start.millisecondsSinceEpoch,
          'end': seg.end?.millisecondsSinceEpoch,
        },
    ],
  };

  String get name =>
      isBreak ? 'Break' : (title.isEmpty ? '${kind.label} session' : title);

  String? resolvedTopicName(Map<int, Topic> topicById) {
    if (topicId != null && topicById.containsKey(topicId)) {
      return topicById[topicId]!.name;
    }
    return topicName;
  }

  int? resolvedTopicColor(Map<int, Topic> topicById) {
    if (topicId != null && topicById.containsKey(topicId)) {
      return topicById[topicId]!.colorValue;
    }
    return topicColor;
  }

  Duration elapsed(DateTime now) {
    if (end != null) {
      if (segments.isNotEmpty) {
        return segments.fold(
          Duration.zero,
          (acc, s) => acc + s.inRange(start, end!, now),
        );
      }
      if (accumulatedMs > 0) return Duration(milliseconds: accumulatedMs);
      final delta = end!.difference(start);
      return delta.isNegative ? Duration.zero : delta;
    }
    if (pausedAt != null) {
      return Duration(milliseconds: accumulatedMs);
    }
    final openStart = activeStart ?? start;
    final currentDelta = now.difference(openStart);
    final safeCurrent = currentDelta.isNegative ? Duration.zero : currentDelta;
    return Duration(milliseconds: accumulatedMs) + safeCurrent;
  }

  Duration? remaining(DateTime now) {
    final target = targetDuration;
    if (target == null) return null;
    final remMs = target.inMilliseconds - elapsed(now).inMilliseconds;
    return Duration(milliseconds: remMs.clamp(0, target.inMilliseconds));
  }

  double? progress(DateTime now) {
    final target = targetDuration;
    if (target == null || target.inMilliseconds <= 0) return null;
    return (elapsed(now).inMilliseconds / target.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  List<(DateTime, DateTime)> activeSpans(DateTime now) {
    if (segments.isNotEmpty) {
      final spans = <(DateTime, DateTime)>[];
      for (final seg in segments) {
        if (seg.end == null && isPaused) continue;
        final sEnd = seg.end ?? now;
        if (sEnd.isAfter(seg.start)) {
          spans.add((seg.start, sEnd));
        }
      }
      return spans;
    }
    final activeEnd = end ?? pausedAt ?? now;
    return activeEnd.isAfter(start) ? [(start, activeEnd)] : const [];
  }

  bool overlapsInterval(DateTime rangeStart, DateTime rangeEnd, DateTime now) {
    for (final (sStart, sEnd) in activeSpans(now)) {
      if (sStart.isBefore(rangeEnd) && sEnd.isAfter(rangeStart)) {
        return true;
      }
    }
    return false;
  }

  Duration inRange(DateTime rangeStart, DateTime rangeEnd, DateTime now) {
    if (segments.isNotEmpty) {
      var total = Duration.zero;
      for (final seg in segments) {
        if (seg.end == null && isPaused) continue;
        total += seg.inRange(rangeStart, rangeEnd, now);
      }
      return total;
    }
    if (isPaused) return Duration(milliseconds: accumulatedMs);
    final activeEnd = end ?? now;
    final from = start.isAfter(rangeStart) ? start : rangeStart;
    final until = activeEnd.isBefore(rangeEnd) ? activeEnd : rangeEnd;
    return until.isAfter(from) ? until.difference(from) : Duration.zero;
  }

  Duration onDay(DateTime day, DateTime now, {int boundaryHour = 0}) {
    final (from, until) = studyDayWindow(day, boundaryHour);
    return inRange(from, until, now);
  }
}

class ScreenDay {
  const ScreenDay({
    required this.dateKey,
    required this.date,
    required this.total,
    required this.productive,
    required this.distraction,
    required this.neutral,
    required this.unlocks,
    required this.longestIdle,
    this.hourly = const [],
  });

  final String dateKey;
  final DateTime date;
  final Duration total;
  final Duration productive;
  final Duration distraction;
  final Duration neutral;
  final int unlocks;
  final Duration longestIdle;
  final List<Duration> hourly;

  Duration hourAt(int hour) =>
      hour >= 0 && hour < hourly.length ? hourly[hour] : Duration.zero;

  factory ScreenDay.empty(DateTime date) => ScreenDay(
    dateKey: dateKeyFor(date),
    date: midnight(date),
    total: Duration.zero,
    productive: Duration.zero,
    distraction: Duration.zero,
    neutral: Duration.zero,
    unlocks: 0,
    longestIdle: Duration.zero,
    hourly: List.filled(24, Duration.zero),
  );

  factory ScreenDay.decode(Map data) {
    final key = data['dateKey'] as String;
    final rawHourly = data['hourlyMs'];
    final hourly = rawHourly is List
        ? List<Duration>.generate(
            24,
            (i) => i < rawHourly.length
                ? Duration(
                    milliseconds: ((rawHourly[i] as num?)?.toInt() ?? 0).clamp(
                      0,
                      3600000,
                    ),
                  )
                : Duration.zero,
          )
        : List<Duration>.filled(24, Duration.zero);
    return ScreenDay(
      dateKey: key,
      date: parseDateKey(key),
      total: Duration(milliseconds: (data['totalMs'] as num?)?.toInt() ?? 0),
      productive: Duration(
        milliseconds: (data['productiveMs'] as num?)?.toInt() ?? 0,
      ),
      distraction: Duration(
        milliseconds: (data['distractionMs'] as num?)?.toInt() ?? 0,
      ),
      neutral: Duration(
        milliseconds: (data['neutralMs'] as num?)?.toInt() ?? 0,
      ),
      unlocks: (data['unlocks'] as num?)?.toInt() ?? 0,
      longestIdle: Duration(
        milliseconds: (data['longestIdleMs'] as num?)?.toInt() ?? 0,
      ),
      hourly: hourly,
    );
  }
}

class AppUsage {
  const AppUsage({
    required this.packageName,
    required this.appName,
    required this.category,
    required this.duration,
    required this.opens,
  });

  final String packageName;
  final String appName;
  final AppCategory category;
  final Duration duration;
  final int opens;

  factory AppUsage.decode(Map data) => AppUsage(
    packageName: data['packageName'] as String,
    appName: data['appName'] as String,
    category: AppCategory.fromName(data['category'] as String?),
    duration: Duration(
      milliseconds: (data['durationMs'] as num?)?.toInt() ?? 0,
    ),
    opens: (data['opens'] as num?)?.toInt() ?? 0,
  );
}

DateTime midnight(DateTime d, [int offset = 0]) =>
    DateTime(d.year, d.month, d.day + offset);

DateTime studyDateOf(DateTime d, [int boundaryHour = 0]) {
  if (boundaryHour <= 0) return midnight(d);
  return midnight(d.subtract(Duration(hours: boundaryHour)));
}

(DateTime, DateTime) studyDayWindow(
  DateTime studyDate, [
  int boundaryHour = 0,
]) {
  final start = DateTime(
    studyDate.year,
    studyDate.month,
    studyDate.day,
    boundaryHour,
  );
  return (start, start.add(const Duration(days: 1)));
}

DateTime startOfWeek(DateTime d) => midnight(d, -(d.weekday - DateTime.monday));

String dateKeyFor(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return midnight(DateTime.now());
  return DateTime(
    int.tryParse(parts[0]) ?? 2026,
    int.tryParse(parts[1]) ?? 1,
    int.tryParse(parts[2]) ?? 1,
  );
}

List<ScreenDay> fillScreenWindow(
  Map<String, ScreenDay> byKey,
  DateTime now,
  int count,
) => [
  for (var i = count - 1; i >= 0; i--)
    byKey[dateKeyFor(midnight(now, -i))] ?? ScreenDay.empty(midnight(now, -i)),
];

List<(DateTime, DateTime)> findFreeGapsOnDay({
  required DateTime studyDay,
  required Duration minDuration,
  required List<Session> existing,
  required DateTime now,
  int boundaryHour = 0,
  int? ignoreSessionId,
}) {
  if (minDuration <= Duration.zero) return const [];
  final (dayStart, dayEnd) = studyDayWindow(studyDay, boundaryHour);
  final latestEnd = dayEnd.isBefore(now) ? dayEnd : now;
  if (!latestEnd.isAfter(dayStart) ||
      latestEnd.difference(dayStart) < minDuration) {
    return const [];
  }

  final blockers = <(DateTime, DateTime)>[];
  for (final s in existing) {
    if (s.id == ignoreSessionId) continue;
    for (final (sStart, sEnd) in s.activeSpans(now)) {
      if (sStart.isBefore(latestEnd) && sEnd.isAfter(dayStart)) {
        blockers.add((
          sStart.isBefore(dayStart) ? dayStart : sStart,
          sEnd.isAfter(latestEnd) ? latestEnd : sEnd,
        ));
      }
    }
  }
  blockers.sort((a, b) => a.$1.compareTo(b.$1));

  final gaps = <(DateTime, DateTime)>[];
  var cursor = dayStart;
  for (final (bStart, bEnd) in blockers) {
    if (bStart.isAfter(cursor) && bStart.difference(cursor) >= minDuration) {
      gaps.add((cursor, bStart));
    }
    if (bEnd.isAfter(cursor)) cursor = bEnd;
  }
  if (latestEnd.isAfter(cursor) &&
      latestEnd.difference(cursor) >= minDuration) {
    gaps.add((cursor, latestEnd));
  }
  return gaps;
}

(DateTime, DateTime)? findFreeSlotForDuration({
  required DateTime studyDay,
  required Duration duration,
  required List<Session> existing,
  required DateTime now,
  int boundaryHour = 0,
  int? ignoreSessionId,
}) {
  final gaps = findFreeGapsOnDay(
    studyDay: studyDay,
    minDuration: duration,
    existing: existing,
    now: now,
    boundaryHour: boundaryHour,
    ignoreSessionId: ignoreSessionId,
  );
  if (gaps.isEmpty) return null;
  final last = gaps.last;
  return (last.$2.subtract(duration), last.$2);
}

class Day {
  Day(
    this.date,
    List<Session> sessions,
    DateTime now, {
    this.boundaryHour = 0,
  }) {
    for (final s in sessions) {
      if (s.isBreak) continue;
      final part = s.onDay(date, now, boundaryHour: boundaryHour);
      if (part <= Duration.zero) continue;
      if (s.kind == Kind.study) {
        study += part;
      } else {
        work += part;
      }
      if (s.topicId != null) {
        byTopic[s.topicId!] = (byTopic[s.topicId!] ?? Duration.zero) + part;
      }
    }
  }
  final DateTime date;
  final int boundaryHour;
  Duration study = Duration.zero;
  Duration work = Duration.zero;
  final Map<int, Duration> byTopic = {};
  Duration get total => study + work;
}

class TopicStat {
  const TopicStat({
    required this.topic,
    required this.inWindow,
    required this.thisWeek,
    required this.sessionCount,
    required this.deepCount,
  });

  final Topic topic;
  final Duration inWindow;
  final Duration thisWeek;
  final int sessionCount;
  final int deepCount;

  double? get weeklyProgress {
    if (topic.goalMinutes <= 0) return null;
    return (thisWeek.inSeconds / (topic.goalMinutes * 60)).clamp(0.0, 1.0);
  }
}

List<TopicStat> computeTopicStats(
  List<Topic> topics,
  List<Session> sessions,
  DateTime now, {
  DateTime? windowStart,
  int boundaryHour = 0,
}) {
  final todayStudy = studyDateOf(now, boundaryHour);
  final weekStartDay = startOfWeek(todayStudy);
  final (weekStart, _) = studyDayWindow(weekStartDay, boundaryHour);
  final (_, weekEnd) = studyDayWindow(midnight(weekStartDay, 6), boundaryHour);
  final farPast = DateTime.fromMillisecondsSinceEpoch(0);
  final from = windowStart ?? farPast;

  final windowTotals = <int, Duration>{};
  final weekTotals = <int, Duration>{};
  final counts = <int, int>{};
  final deepCounts = <int, int>{};

  for (final s in sessions) {
    if (s.isBreak) continue;
    final tid = s.topicId;
    if (tid == null) continue;
    final inWin = s.inRange(from, now, now);
    if (inWin > Duration.zero) {
      windowTotals[tid] = (windowTotals[tid] ?? Duration.zero) + inWin;
      counts[tid] = (counts[tid] ?? 0) + 1;
      if (s.focus == FocusLevel.deep) {
        deepCounts[tid] = (deepCounts[tid] ?? 0) + 1;
      }
    }
    final inWeek = s.inRange(weekStart, weekEnd, now);
    if (inWeek > Duration.zero) {
      weekTotals[tid] = (weekTotals[tid] ?? Duration.zero) + inWeek;
    }
  }

  final stats = [
    for (final t in topics)
      TopicStat(
        topic: t,
        inWindow: windowTotals[t.id] ?? Duration.zero,
        thisWeek: weekTotals[t.id] ?? Duration.zero,
        sessionCount: counts[t.id] ?? 0,
        deepCount: deepCounts[t.id] ?? 0,
      ),
  ];
  stats.sort((a, b) {
    if (a.topic.archived != b.topic.archived) {
      return a.topic.archived ? 1 : -1;
    }
    if (a.topic.pinned != b.topic.pinned) {
      return a.topic.pinned ? -1 : 1;
    }
    final cmp = b.inWindow.compareTo(a.inWindow);
    if (cmp != 0) return cmp;
    return a.topic.name.toLowerCase().compareTo(b.topic.name.toLowerCase());
  });
  return stats;
}

class DayGroup {
  DayGroup(this.date, this.sessions, this.total);
  final DateTime date;
  final List<Session> sessions;
  final Duration total;
}

List<DayGroup> groupSessionsByDay(
  List<Session> sessions,
  DateTime now, {
  int boundaryHour = 0,
}) {
  final map = <DateTime, List<Session>>{};
  for (final s in sessions) {
    final key = studyDateOf(s.start, boundaryHour);
    map.putIfAbsent(key, () => []).add(s);
  }
  final dates = map.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final date in dates)
      DayGroup(
        date,
        map[date]!,
        map[date]!
            .where((s) => !s.isBreak)
            .fold(Duration.zero, (acc, s) => acc + s.elapsed(now)),
      ),
  ];
}

String two(int value) => value.toString().padLeft(2, '0');
String clock(Duration d) =>
    '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
String brief(Duration d) {
  if (d.inMinutes == 0) return '${d.inSeconds}s';
  if (d.inHours == 0) return '${d.inMinutes}m';
  return '${d.inHours}h ${two(d.inMinutes % 60)}m';
}

const months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String dateLabel(DateTime d) =>
    '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
String timeLabel(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

String clock12Label(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final suffix = d.hour < 12 ? 'AM' : 'PM';
  return '$h:${two(d.minute)} $suffix';
}

String fullDateLabel(DateTime d) => '${dateLabel(d)} ${d.year}';

String dayHeading(DateTime date, DateTime now, {int boundaryHour = 0}) {
  final today = studyDateOf(now, boundaryHour);
  if (date == today) return 'Today';
  if (date == midnight(today, -1)) return 'Yesterday';
  return date.year == now.year
      ? dateLabel(date)
      : '${dateLabel(date)} ${date.year}';
}

String timeRangeLabel(Session s) =>
    '${timeLabel(s.start)} - ${s.end == null ? (s.isPaused ? 'Paused' : 'Live') : timeLabel(s.end!)}';

enum DaySpan {
  morning('Morning', 6, 12),
  afternoon('Afternoon', 12, 17),
  evening('Evening', 17, 21),
  night('Night', 21, 6);

  const DaySpan(this.label, this.startHour, this.endHour);
  final String label;
  final int startHour;
  final int endHour;

  bool containsHour(int hour) => startHour < endHour
      ? (hour >= startHour && hour < endHour)
      : (hour >= startHour || hour < endHour);
}

class HourSlice {
  const HourSlice({
    required this.hour,
    required this.study,
    required this.work,
    required this.screen,
  });

  final int hour;
  final Duration study;
  final Duration work;
  final Duration screen;

  Duration get focus => study + work;
}

List<HourSlice> computeDayHours(
  DateTime studyDate,
  List<Session> sessions,
  DateTime now, {
  ScreenDay? screenDay,
  int boundaryHour = 0,
}) {
  final (dayStart, dayEnd) = studyDayWindow(studyDate, boundaryHour);
  final relevant = sessions
      .where(
        (s) =>
            !s.isBreak &&
            s.start.isBefore(dayEnd) &&
            (s.end == null || s.end!.isAfter(dayStart)),
      )
      .toList();

  return [
    for (var i = 0; i < 24; i++)
      () {
        final slotStart = dayStart.add(Duration(hours: i));
        final slotEnd = slotStart.add(const Duration(hours: 1));
        var study = Duration.zero;
        var work = Duration.zero;
        for (final s in relevant) {
          final part = s.inRange(slotStart, slotEnd, now);
          if (part <= Duration.zero) continue;
          if (s.kind == Kind.study) {
            study += part;
          } else {
            work += part;
          }
        }
        return HourSlice(
          hour: slotStart.hour,
          study: study,
          work: work,
          screen: screenDay?.hourAt(slotStart.hour) ?? Duration.zero,
        );
      }(),
  ];
}

String shortHourLabel(int hour) {
  final h = hour % 24;
  if (h == 0) return '12a';
  if (h < 12) return '${h}a';
  if (h == 12) return '12p';
  return '${h - 12}p';
}

String hourRangeLabel(int hour) {
  String fmt(int h) {
    final normalized = h % 24;
    if (normalized == 0) return '12:00 AM';
    if (normalized < 12) return '$normalized:00 AM';
    if (normalized == 12) return '12:00 PM';
    return '${normalized - 12}:00 PM';
  }

  return '${fmt(hour)} – ${fmt(hour + 1)}';
}
