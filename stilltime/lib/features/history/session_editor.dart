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
  late Kind kind;
  late DateTime start, end;
  late String title;
  late String nextStep;
  int? topicId;
  FocusLevel? focus;

  late bool durationOnly;
  late DateTime durationDay;
  int durationMinutes = 30;
  late bool showMoreDetails;

  @override
  void initState() {
    super.initState();
    final old = widget.session;
    kind = old?.kind ?? widget.initial;
    title = old?.title ?? '';
    nextStep = old?.nextStep ?? '';
    topicId = old?.topicId ?? widget.initialTopicId;
    focus = old?.focus;

    final now = DateTime.now();
    durationOnly = old == null;
    showMoreDetails =
        old != null && (old.nextStep.trim().isNotEmpty || old.focus != null);

    if (old != null) {
      end = old.end ?? now;
      start = old.start;
      durationDay = studyDateOf(start, widget.studyDayHour);
      durationMinutes = old.elapsed(now).inMinutes.clamp(5, 360);
    } else {
      final todayStudy = studyDateOf(now, widget.studyDayHour);
      durationDay = todayStudy;
      durationMinutes = 30;
      final freeSlot = findFreeSlotForDuration(
        studyDay: todayStudy,
        duration: const Duration(minutes: 30),
        existing: widget.sessions,
        now: now,
        boundaryHour: widget.studyDayHour,
      );
      if (freeSlot != null) {
        start = freeSlot.$1;
        end = freeSlot.$2;
      } else {
        end = now;
        start = now.subtract(const Duration(minutes: 30));
      }
    }
  }

  Future<void> pick(bool isStart) async {
    final original = isStart ? start : end;
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: original.isAfter(now) ? now : original,
      firstDate: DateTime(1970),
      lastDate: now,
    );
    if (!mounted || day == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(original),
    );
    if (!mounted || time == null) return;
    final selection = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isStart) {
        start = selection;
        if (!end.isAfter(start)) {
          final nextEnd = start.add(Duration(minutes: durationMinutes));
          end = nextEnd.isAfter(now) ? now : nextEnd;
        }
      } else {
        end = selection;
      }
    });
  }

  Future<void> pickDurationDate() async {
    final now = DateTime.now();
    final todayStudy = studyDateOf(now, widget.studyDayHour);
    final day = await showDatePicker(
      context: context,
      initialDate: durationDay.isAfter(todayStudy) ? todayStudy : durationDay,
      firstDate: DateTime(1970),
      lastDate: todayStudy,
    );
    if (!mounted || day == null) return;
    setState(() => durationDay = midnight(day));
  }

  Future<void> remove() async {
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
    DateTime effStart = start;
    DateTime effEnd = end;
    bool hasFreeSlot = true;

    if (durationOnly) {
      final slot = findFreeSlotForDuration(
        studyDay: durationDay,
        duration: Duration(minutes: durationMinutes),
        existing: widget.sessions,
        now: now,
        boundaryHour: widget.studyDayHour,
        ignoreSessionId: widget.session?.id,
      );
      if (slot == null) {
        hasFreeSlot = false;
      } else {
        effStart = slot.$1;
        effEnd = slot.$2;
      }
    }

    final Session? conflict = durationOnly
        ? null
        : widget.sessions
              .where(
                (s) =>
                    s.id != widget.session?.id &&
                    s.start.isBefore(effEnd) &&
                    (s.end == null || s.end!.isAfter(effStart)),
              )
              .firstOrNull;
    final overlaps = durationOnly ? !hasFreeSlot : conflict != null;
    final valid =
        !overlaps && effStart.isBefore(effEnd) && !effEnd.isAfter(now);

    final (DateTime, DateTime)? suggestedFix =
        (!durationOnly && conflict != null)
        ? findFreeSlotForDuration(
            studyDay: studyDateOf(start, widget.studyDayHour),
            duration: effEnd.isAfter(effStart)
                ? effEnd.difference(effStart)
                : Duration(minutes: durationMinutes),
            existing: widget.sessions,
            now: now,
            boundaryHour: widget.studyDayHour,
            ignoreSessionId: widget.session?.id,
          )
        : null;

    const quickDurations = [15, 30, 45, 60, 90, 120];
    final todayStudy = studyDateOf(now, widget.studyDayHour);
    final accent = kind == Kind.study ? blue : coral;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        20,
        22,
        24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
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
                    if (widget.session == null)
                      const Text(
                        'Add time you completed without the timer',
                        style: TextStyle(color: muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              if (widget.session != null)
                IconButton(
                  tooltip: 'Delete',
                  onPressed: remove,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Switcher(const ['Study', 'Work'], kind.index, (i) {
            setState(() {
              kind = Kind.values[i];
              topicId = null;
            });
          }),
          if (matchingTopics.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Topic (optional)',
              style: TextStyle(
                color: muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.session == null) ...[
                  Switcher(
                    const ['Pick length', 'Start & end'],
                    durationOnly ? 0 : 1,
                    (i) => setState(() {
                      durationOnly = i == 0;
                      if (!durationOnly && hasFreeSlot) {
                        start = effStart;
                        end = effEnd;
                      }
                    }),
                    height: 36,
                  ),
                  const SizedBox(height: 12),
                ],
                if (durationOnly) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Day · ${fullDateLabel(durationDay)}',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Pick another date',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                        onPressed: pickDurationDate,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Today'),
                        selected: durationDay == todayStudy,
                        onSelected: (_) =>
                            setState(() => durationDay = todayStudy),
                      ),
                      ChoiceChip(
                        label: const Text('Yesterday'),
                        selected: durationDay == midnight(todayStudy, -1),
                        onSelected: (_) => setState(
                          () => durationDay = midnight(todayStudy, -1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'How long?',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        brief(Duration(minutes: durationMinutes)),
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final m in quickDurations)
                        ChoiceChip(
                          label: Text(brief(Duration(minutes: m))),
                          selected: durationMinutes == m,
                          onSelected: (_) =>
                              setState(() => durationMinutes = m),
                        ),
                    ],
                  ),
                  Slider(
                    value: durationMinutes.toDouble().clamp(5, 240),
                    min: 5,
                    max: 240,
                    divisions: 47,
                    onChanged: (v) =>
                        setState(() => durationMinutes = (v / 5).round() * 5),
                  ),
                  if (hasFreeSlot)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 18,
                            color: emerald,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${clock12Label(effStart)} – ${clock12Label(effEnd)}',
                                  style: const TextStyle(
                                    color: ink,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${fullDateLabel(effStart)} · ${brief(effEnd.difference(effStart))} (${dayHeading(durationDay, now, boundaryHour: widget.studyDayHour)})',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              start = effStart;
                              end = effEnd;
                              durationOnly = false;
                            }),
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    )
                  else
                    Builder(
                      builder: (_) {
                        final dayWin = studyDayWindow(
                          durationDay,
                          widget.studyDayHour,
                        );
                        final blockersOnDay = widget.sessions
                            .where(
                              (s) =>
                                  s.id != widget.session?.id &&
                                  s.start.isBefore(dayWin.$2) &&
                                  (s.end == null || s.end!.isAfter(dayWin.$1)),
                            )
                            .take(2)
                            .toList();
                        final reason = blockersOnDay.isEmpty
                            ? 'Only ${now.difference(dayWin.$1).inMinutes}m has passed so far on ${fullDateLabel(durationDay)}.'
                            : 'Existing on ${fullDateLabel(durationDay)}: ${blockersOnDay.map((b) => '${b.name} (${clock12Label(b.start)}–${b.end == null ? 'now' : clock12Label(b.end!)})').join(', ')}';
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: coral.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No ${brief(Duration(minutes: durationMinutes))} free gap fits automatically on ${dayHeading(durationDay, now, boundaryHour: widget.studyDayHour)}.',
                                style: const TextStyle(
                                  color: ink,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                reason,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Pick exact Start & end time',
                                ),
                                onPressed: () =>
                                    setState(() => durationOnly = false),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _TimeSlotButton(
                          label: 'Starts',
                          value: start,
                          now: now,
                          boundaryHour: widget.studyDayHour,
                          onTap: () => pick(true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TimeSlotButton(
                          label: 'Ends',
                          value: end,
                          now: now,
                          boundaryHour: widget.studyDayHour,
                          onTap: () => pick(false),
                        ),
                      ),
                    ],
                  ),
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
                            'Overlaps "${conflict.name}" · ${fullDateLabel(conflict.start)} (${clock12Label(conflict.start)} – ${conflict.end == null ? 'now' : clock12Label(conflict.end!)})',
                            style: const TextStyle(
                              color: ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (suggestedFix != null) ...[
                            const SizedBox(height: 6),
                            ActionChip(
                              avatar: const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 15,
                              ),
                              label: Text(
                                'Use free slot (${timeLabel(suggestedFix.$1)} – ${timeLabel(suggestedFix.$2)})',
                              ),
                              onPressed: () => setState(() {
                                start = suggestedFix.$1;
                                end = suggestedFix.$2;
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ] else if (!effStart.isBefore(effEnd) ||
                      effEnd.isAfter(now)) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Pick a start time earlier than the end time, both in the past.',
                      style: TextStyle(color: coral, fontSize: 12.5),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: title,
            maxLength: 60,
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
              initialValue: nextStep,
              maxLength: 80,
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
                    'title': title.trim(),
                    'nextStep': nextStep.trim(),
                    'start': effStart.millisecondsSinceEpoch,
                    'end': effEnd.millisecondsSinceEpoch,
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
                  ? 'Save ${brief(effEnd.difference(effStart))} ${kind.label}'
                  : 'Save',
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeSlotButton extends StatelessWidget {
  const _TimeSlotButton({
    required this.label,
    required this.value,
    required this.now,
    required this.boundaryHour,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final DateTime now;
  final int boundaryHour;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              clock12Label(value),
              style: const TextStyle(
                fontFamily: displayFont,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              fullDateLabel(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    ),
  );
}
