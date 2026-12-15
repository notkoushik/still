import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class Editor extends StatefulWidget {
  const Editor(
    this.session,
    this.initial,
    this.sessions, {
    this.topics = const [],
    this.initialTopicId,
    this.studyDayHour = 0,
    super.key,
  });

  final Session? session;
  final Kind initial;
  final List<Session> sessions;
  final List<Topic> topics;
  final int? initialTopicId;
  final int studyDayHour;

  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  static const double _hourWidth = 54.0;

  late Kind kind;
  late DateTime selectedDay;
  late DateTime start, end;
  late String title;
  late String nextStep;
  int? topicId;
  FocusLevel? focus;
  late int durationMinutes;
  late bool showMoreDetails;

  final ScrollController _rulerCtrl = ScrollController();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _nextCtrl;
  final FocusNode _noteFocus = FocusNode();
  final FocusNode _nextFocus = FocusNode();
  Timer? _revealTimer;

  @override
  void initState() {
    super.initState();
    final old = widget.session;
    kind = old?.kind ?? widget.initial;
    title = old?.title ?? '';
    nextStep = old?.nextStep ?? '';
    _titleCtrl = TextEditingController(text: title);
    _nextCtrl = TextEditingController(text: nextStep);
    _noteFocus.addListener(() => _onFieldFocus(_noteFocus));
    _nextFocus.addListener(() => _onFieldFocus(_nextFocus));
    topicId = old?.topicId ?? widget.initialTopicId;
    focus = old?.focus;

    final now = DateTime.now();
    showMoreDetails =
        old != null && (old.nextStep.trim().isNotEmpty || old.focus != null);

    if (old != null) {
      end = old.end ?? now;
      start = old.start;
      selectedDay = studyDateOf(start, widget.studyDayHour);
      durationMinutes = old.elapsed(now).inMinutes.clamp(5, 360);
    } else {
      final todayStudy = studyDateOf(now, widget.studyDayHour);
      durationMinutes = 30;
      final todaySlot = findFreeSlotForDuration(
        studyDay: todayStudy,
        duration: const Duration(minutes: 30),
        existing: widget.sessions,
        now: now,
        boundaryHour: widget.studyDayHour,
      );
      if (todaySlot != null) {
        selectedDay = todayStudy;
        start = todaySlot.$1;
        end = todaySlot.$2;
      } else {
        final yesterday = midnight(todayStudy, -1);
        final yestSlot = findFreeSlotForDuration(
          studyDay: yesterday,
          duration: const Duration(minutes: 30),
          existing: widget.sessions,
          now: now,
          boundaryHour: widget.studyDayHour,
        );
        if (yestSlot != null) {
          selectedDay = yesterday;
          start = yestSlot.$1;
          end = yestSlot.$2;
        } else {
          selectedDay = todayStudy;
          end = now;
          start = now.subtract(const Duration(minutes: 30));
        }
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollRulerToSelection(),
    );
  }

  void _onFieldFocus(FocusNode node) {
    if (!node.hasFocus) return;
    void reveal() {
      final ctx = node.context;
      if (!mounted || ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => reveal());
    // Android IME height settles over several frames after focus arrives.
    _revealTimer?.cancel();
    _revealTimer = Timer(const Duration(milliseconds: 240), reveal);
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _rulerCtrl.dispose();
    _titleCtrl.dispose();
    _nextCtrl.dispose();
    _noteFocus.dispose();
    _nextFocus.dispose();
    super.dispose();
  }

  void _scrollRulerToSelection() {
    if (!_rulerCtrl.hasClients) return;
    final (dayStart, _) = studyDayWindow(selectedDay, widget.studyDayHour);
    final startHours =
        start.difference(dayStart).inMinutes.clamp(0, 1440) / 60.0;
    final viewport = _rulerCtrl.position.viewportDimension;
    final target = (startHours * _hourWidth - viewport * 0.35).clamp(
      0.0,
      _rulerCtrl.position.maxScrollExtent,
    );
    _rulerCtrl.jumpTo(target);
  }

  void _selectDay(DateTime day) {
    final now = DateTime.now();
    final dur = Duration(minutes: durationMinutes);
    final slot = findFreeSlotForDuration(
      studyDay: day,
      duration: dur,
      existing: widget.sessions,
      now: now,
      boundaryHour: widget.studyDayHour,
      ignoreSessionId: widget.session?.id,
    );
    final (dayStart, dayEnd) = studyDayWindow(day, widget.studyDayHour);
    final latestEnd = dayEnd.isBefore(now) ? dayEnd : now;
    setState(() {
      selectedDay = day;
      if (slot != null) {
        start = slot.$1;
        end = slot.$2;
      } else {
        final fallbackEnd = latestEnd.difference(dayStart) >= dur
            ? latestEnd
            : dayStart.add(dur);
        end = fallbackEnd.isAfter(now) ? now : fallbackEnd;
        start = end.subtract(dur);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollRulerToSelection(),
    );
  }

  void _setDuration(int mins) {
    final clamped = mins.clamp(5, 240);
    final now = DateTime.now();
    final (dayStart, dayEnd) = studyDayWindow(selectedDay, widget.studyDayHour);
    final latestEnd = dayEnd.isBefore(now) ? dayEnd : now;
    final dur = Duration(minutes: clamped);

    DateTime nextStart = start;
    DateTime nextEnd = start.add(dur);
    if (nextEnd.isAfter(latestEnd)) {
      nextEnd = latestEnd;
      nextStart = nextEnd.subtract(dur);
      if (nextStart.isBefore(dayStart)) {
        nextStart = dayStart;
      }
    }
    setState(() {
      durationMinutes = clamped;
      start = nextStart;
      end = nextEnd;
    });
  }

  Future<void> _pickClockTime(bool isStart) async {
    final original = isStart ? start : end;
    final now = DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(original),
    );
    if (!mounted || picked == null) return;
    final dayBase = DateTime(original.year, original.month, original.day);
    final selection = DateTime(
      dayBase.year,
      dayBase.month,
      dayBase.day,
      picked.hour,
      picked.minute,
    );
    setState(() {
      if (isStart) {
        start = selection;
        final candidateEnd = start.add(Duration(minutes: durationMinutes));
        end = candidateEnd.isAfter(now) ? now : candidateEnd;
      } else {
        end = selection.isAfter(now) ? now : selection;
      }
      if (end.isAfter(start)) {
        durationMinutes = end.difference(start).inMinutes.clamp(5, 240);
      }
    });
  }

  Future<void> _pickOlderDate() async {
    final now = DateTime.now();
    final todayStudy = studyDateOf(now, widget.studyDayHour);
    final day = await showDatePicker(
      context: context,
      initialDate: selectedDay.isAfter(todayStudy) ? todayStudy : selectedDay,
      firstDate: DateTime(2020),
      lastDate: todayStudy,
    );
    if (!mounted || day == null) return;
    _selectDay(midnight(day));
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this session?'),
        content: const Text(
          'This removes its time from your totals. You can undo right after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      Navigator.pop(context, <String, dynamic>{
        'id': widget.session!.id,
        'delete': true,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchingTopics = widget.topics
        .where((t) => (!t.archived || t.id == topicId) && t.kind == kind)
        .toList();
    if (topicId != null && !matchingTopics.any((t) => t.id == topicId)) {
      topicId = null;
    }

    final now = DateTime.now();
    final todayStudy = studyDateOf(now, widget.studyDayHour);
    final (dayStart, dayEnd) = studyDayWindow(selectedDay, widget.studyDayHour);
    final latestEnd = dayEnd.isBefore(now) ? dayEnd : now;

    // 5 visible recent days: Today + past 4 days (or centered if older date selected)
    final stripBaseDay =
        todayStudy.difference(selectedDay).inDays <= 4 &&
            !selectedDay.isAfter(todayStudy)
        ? todayStudy
        : selectedDay;
    final dayPills = List<DateTime>.generate(
      5,
      (i) => midnight(stripBaseDay, -(4 - i)),
    ).reversed.toList();

    final daySessions =
        widget.sessions
            .where(
              (s) =>
                  s.id != widget.session?.id &&
                  s.start.isBefore(dayEnd) &&
                  (s.end == null || s.end!.isAfter(dayStart)),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    final conflict = daySessions
        .where(
          (s) =>
              s.start.isBefore(end) && (s.end == null || s.end!.isAfter(start)),
        )
        .firstOrNull;

    final dur = Duration(minutes: durationMinutes);
    final freeGaps = findFreeGapsOnDay(
      studyDay: selectedDay,
      minDuration: dur,
      existing: widget.sessions,
      now: now,
      boundaryHour: widget.studyDayHour,
      ignoreSessionId: widget.session?.id,
    );

    final suggestedSlots = <(DateTime, DateTime)>[];
    for (final gap in freeGaps.reversed) {
      final candidateStart = gap.$2.subtract(dur);
      suggestedSlots.add((candidateStart, gap.$2));
      if (suggestedSlots.length >= 4) break;
    }

    final valid = conflict == null && start.isBefore(end) && !end.isAfter(now);
    const quickDurations = [15, 30, 45, 60, 90, 120];
    final topicById = {for (final t in widget.topics) t.id: t};

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.session == null
                            ? 'Log a past session'
                            : 'Edit session',
                        style: const TextStyle(
                          fontFamily: displayFont,
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        fullDateLabel(selectedDay),
                        style: const TextStyle(color: muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                if (widget.session != null)
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: _remove,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Switcher(const ['Study', 'Work'], kind.index, (i) {
              setState(() {
                kind = Kind.values[i];
                topicId = null;
              });
            }),
            if (matchingTopics.isNotEmpty) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Untagged'),
                      selected: topicId == null,
                      onSelected: (_) => setState(() => topicId = null),
                    ),
                    const SizedBox(width: 8),
                    for (final t in matchingTopics) ...[
                      ChoiceChip(
                        avatar: TopicDot(Color(t.colorValue), size: 8),
                        label: Text(t.name),
                        selected: topicId == t.id,
                        onSelected: (_) => setState(() => topicId = t.id),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            // Playo-style horizontal date strip with rotated month pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 62,
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          months[selectedDay.month - 1].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: emerald,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  for (final day in dayPills)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _selectDay(day),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              day == todayStudy
                                  ? 'Today'
                                  : days[day.weekday - 1],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: day == selectedDay
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: day == selectedDay ? ink : muted,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: day == selectedDay
                                    ? emerald
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontFamily: displayFont,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: day == selectedDay
                                        ? Colors.white
                                        : ink,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Choose older date',
                    visualDensity: VisualDensity.compact,
                    onPressed: _pickOlderDate,
                    icon: const Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Playo-style Time + Duration Stepper + Interactive Day Slot Ruler
            Container(
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Time',
                              style: TextStyle(
                                fontFamily: displayFont,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${clock12Label(start)} – ${clock12Label(end)}',
                              style: TextStyle(
                                color: conflict == null ? emerald : coral,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _StepperCircle(
                            icon: Icons.remove_rounded,
                            onTap: durationMinutes > 5
                                ? () => _setDuration(durationMinutes - 15)
                                : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '${durationMinutes}m',
                              style: const TextStyle(
                                fontFamily: displayFont,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          _StepperCircle(
                            icon: Icons.add_rounded,
                            onTap: durationMinutes < 240
                                ? () => _setDuration(durationMinutes + 15)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final m in quickDurations) ...[
                          ChoiceChip(
                            label: Text(brief(Duration(minutes: m))),
                            selected: durationMinutes == m,
                            onSelected: (_) => _setDuration(m),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Interactive horizontal 24h ruler showing Study/Work blocks + open slots
                  SizedBox(
                    height: 78,
                    child: SingleChildScrollView(
                      controller: _rulerCtrl,
                      scrollDirection: Axis.horizontal,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) {
                          final rawMinutes =
                              (details.localPosition.dx / _hourWidth * 60)
                                  .round();
                          final snapped = ((rawMinutes / 5).round() * 5).clamp(
                            0,
                            1440,
                          );
                          var candidateStart = dayStart.add(
                            Duration(minutes: snapped),
                          );
                          var candidateEnd = candidateStart.add(dur);
                          if (candidateEnd.isAfter(latestEnd)) {
                            candidateEnd = latestEnd;
                            candidateStart = candidateEnd.subtract(dur);
                            if (candidateStart.isBefore(dayStart)) {
                              candidateStart = dayStart;
                            }
                          }
                          setState(() {
                            start = candidateStart;
                            end = candidateEnd;
                          });
                        },
                        child: SizedBox(
                          width: 24 * _hourWidth,
                          height: 78,
                          child: CustomPaint(
                            painter: _DayRulerPainter(
                              dayStart: dayStart,
                              latestEnd: latestEnd,
                              sessions: daySessions,
                              selectedStart: start,
                              selectedEnd: end,
                              hasConflict: conflict != null,
                              hourWidth: _hourWidth,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ClockPill(
                          label: 'Starts',
                          clockText: clock12Label(start),
                          onTap: () => _pickClockTime(true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ClockPill(
                          label: 'Ends',
                          clockText: clock12Label(end),
                          onTap: () => _pickClockTime(false),
                        ),
                      ),
                    ],
                  ),
                  if (daySessions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Already filled on this day (tap ruler or open slot below)',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in daySessions.take(4))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (s.kind == Kind.study ? blue : coral)
                                    .withValues(alpha: .35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TopicDot(
                                  s.resolvedTopicColor(topicById) != null
                                      ? Color(s.resolvedTopicColor(topicById)!)
                                      : (s.kind == Kind.study ? blue : coral),
                                  size: 7,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${clock12Label(s.start)}–${s.end == null ? 'now' : clock12Label(s.end!)} · ${s.resolvedTopicName(topicById) ?? s.name}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (suggestedSlots.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Open slots you can tap',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final slot in suggestedSlots)
                          ActionChip(
                            avatar: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 15,
                              color: emerald,
                            ),
                            label: Text(
                              '${clock12Label(slot.$1)} – ${clock12Label(slot.$2)}',
                            ),
                            onPressed: () {
                              setState(() {
                                start = slot.$1;
                                end = slot.$2;
                              });
                              WidgetsBinding.instance.addPostFrameCallback(
                                (_) => _scrollRulerToSelection(),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                  if (conflict != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: coral.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Overlaps "${conflict.name}" (${clock12Label(conflict.start)} – ${conflict.end == null ? 'now' : clock12Label(conflict.end!)})',
                            style: const TextStyle(
                              color: ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (suggestedSlots.isEmpty)
                            Text(
                              'Reduce duration with (−) or pick another day above.',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ] else if (!start.isBefore(end) || end.isAfter(now)) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Pick a start time earlier than the end time, both in the past.',
                      style: TextStyle(color: coral, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _titleCtrl,
              focusNode: _noteFocus,
              maxLength: 60,
              textInputAction: TextInputAction.next,
              scrollPadding: const EdgeInsets.only(bottom: 120),
              onChanged: (v) => title = v,
              decoration: InputDecoration(
                filled: true,
                fillColor: paper,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                labelText: 'Note (optional)',
                hintText: kind == Kind.study
                    ? 'e.g. Revised SQL joins, 5 queries solved'
                    : 'e.g. Fixed login flow & PR review',
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => showMoreDetails = !showMoreDetails),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Icon(
                      showMoreDetails
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: muted,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Focus quality & next step (optional)',
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (showMoreDetails) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final level in FocusLevel.values.reversed)
                    ChoiceChip(
                      label: Text(level.label),
                      selected: focus == level,
                      onSelected: (selected) =>
                          setState(() => focus = selected ? level : null),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nextCtrl,
                focusNode: _nextFocus,
                maxLength: 80,
                textInputAction: TextInputAction.done,
                scrollPadding: const EdgeInsets.only(bottom: 120),
                onChanged: (v) => nextStep = v,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  labelText: 'Next step (optional)',
                  hintText: 'e.g. Retry self join query 7 tomorrow',
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: !valid
                  ? null
                  : () => Navigator.pop(context, <String, dynamic>{
                      if (widget.session != null) 'id': widget.session!.id,
                      'kind': kind.name,
                      'title': _titleCtrl.text.trim(),
                      'nextStep': _nextCtrl.text.trim(),
                      'start': start.millisecondsSinceEpoch,
                      'end': end.millisecondsSinceEpoch,
                      'topicId': topicId,
                      'focus': focus?.code,
                      'isManual':
                          widget.session?.isManual ??
                          (widget.session == null ? true : false),
                      if (widget.session != null)
                        'isBreak': widget.session!.isBreak,
                    }),
              child: Text(
                valid
                    ? 'Save ${brief(end.difference(start))} ${kind.label}'
                    : 'Save',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperCircle extends StatelessWidget {
  const _StepperCircle({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null ? muted.withValues(alpha: .4) : ink,
        ),
      ),
    ),
  );
}

class _ClockPill extends StatelessWidget {
  const _ClockPill({
    required this.label,
    required this.clockText,
    required this.onTap,
  });

  final String label;
  final String clockText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              clockText,
              style: const TextStyle(
                fontFamily: displayFont,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DayRulerPainter extends CustomPainter {
  const _DayRulerPainter({
    required this.dayStart,
    required this.latestEnd,
    required this.sessions,
    required this.selectedStart,
    required this.selectedEnd,
    required this.hasConflict,
    required this.hourWidth,
  });

  final DateTime dayStart;
  final DateTime latestEnd;
  final List<Session> sessions;
  final DateTime selectedStart;
  final DateTime selectedEnd;
  final bool hasConflict;
  final double hourWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final totalW = 24 * hourWidth;
    const trackTop = 26.0;
    const trackH = 26.0;

    // Base open track
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, trackTop, totalW, trackH),
        const Radius.circular(8),
      ),
      Paint()..color = Colors.white,
    );

    // Future portion greyed out cleanly
    final elapsedMins = latestEnd.difference(dayStart).inMinutes.clamp(0, 1440);
    final nowX = elapsedMins / 60.0 * hourWidth;
    if (nowX < totalW) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(nowX, trackTop, totalW - nowX, trackH),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFFE6ECF4),
      );
    }

    // Existing booked Study (blue) and Work (coral) blocks
    for (final s in sessions) {
      final sEnd = s.end ?? latestEnd;
      final fromMin = s.start.difference(dayStart).inMinutes.clamp(0, 1440);
      final toMin = sEnd.difference(dayStart).inMinutes.clamp(0, 1440);
      if (toMin <= fromMin) continue;
      final left = fromMin / 60.0 * hourWidth;
      final right = toMin / 60.0 * hourWidth;
      final color = s.isBreak ? muted : (s.kind == Kind.study ? blue : coral);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            left,
            trackTop + 3,
            math.max(4.0, right - left),
            trackH - 6,
          ),
          const Radius.circular(5),
        ),
        Paint()..color = color.withValues(alpha: .78),
      );
    }

    // Selected slot highlight + Playo-style bracket line underneath
    final selFrom = selectedStart.difference(dayStart).inMinutes.clamp(0, 1440);
    final selTo = selectedEnd.difference(dayStart).inMinutes.clamp(0, 1440);
    if (selTo > selFrom) {
      final selLeft = selFrom / 60.0 * hourWidth;
      final selRight = math.max(selLeft + 6.0, selTo / 60.0 * hourWidth);
      final selColor = hasConflict ? coral : emerald;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(selLeft, trackTop, selRight - selLeft, trackH),
          const Radius.circular(7),
        ),
        Paint()..color = selColor.withValues(alpha: .24),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(selLeft, trackTop, selRight - selLeft, trackH),
          const Radius.circular(7),
        ),
        Paint()
          ..color = selColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      // Bracket line with start & end triangles underneath
      const y = trackTop + trackH + 11;
      canvas.drawLine(
        Offset(selLeft, y),
        Offset(selRight, y),
        Paint()
          ..color = selColor
          ..strokeWidth = 2,
      );
      for (final x in [selLeft, selRight]) {
        final tri = Path()
          ..moveTo(x, trackTop + trackH + 3)
          ..lineTo(x - 4, trackTop + trackH + 10)
          ..lineTo(x + 4, trackTop + trackH + 10)
          ..close();
        canvas.drawPath(tri, Paint()..color = selColor);
      }
    }

    // Hourly tick marks and clock labels
    final tickPaint = Paint()
      ..color = muted.withValues(alpha: .45)
      ..strokeWidth = 1;
    final subTickPaint = Paint()
      ..color = muted.withValues(alpha: .22)
      ..strokeWidth = 1;

    for (var h = 0; h < 24; h++) {
      final x = h * hourWidth;
      canvas.drawLine(Offset(x, 18), Offset(x, 24), tickPaint);
      canvas.drawLine(
        Offset(x + hourWidth / 2, 20),
        Offset(x + hourWidth / 2, 24),
        subTickPaint,
      );
      final label = shortHourLabel(dayStart.add(Duration(hours: h)).hour);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 2, 2));
    }
  }

  @override
  bool shouldRepaint(_DayRulerPainter old) =>
      old.dayStart != dayStart ||
      old.selectedStart != selectedStart ||
      old.selectedEnd != selectedEnd ||
      old.hasConflict != hasConflict ||
      old.sessions != sessions;
}
