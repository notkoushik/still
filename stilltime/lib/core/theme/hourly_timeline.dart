import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/session.dart';
import 'design.dart';

enum HourlyTimelineMode { focus, screen }

class DayHourlyTimelineCard extends StatefulWidget {
  const DayHourlyTimelineCard({
    super.key,
    required this.slices,
    required this.mode,
    this.title,
    this.focusFilter,
    this.currentHour,
  });

  final List<HourSlice> slices;
  final HourlyTimelineMode mode;
  final String? title;
  final Kind? focusFilter;
  final int? currentHour;

  @override
  State<DayHourlyTimelineCard> createState() => _DayHourlyTimelineCardState();
}

class _DayHourlyTimelineCardState extends State<DayHourlyTimelineCard> {
  int? _selectedIndex;

  Duration _valueFor(HourSlice s) {
    if (widget.mode == HourlyTimelineMode.screen) return s.screen;
    return switch (widget.focusFilter) {
      Kind.study => s.study,
      Kind.work => s.work,
      null => s.focus,
    };
  }

  Duration _periodTotal(DaySpan period) {
    var total = Duration.zero;
    for (final s in widget.slices) {
      if (period.containsHour(s.hour)) {
        total += _valueFor(s);
      }
    }
    return total;
  }

  void _selectPeriod(DaySpan period) {
    var bestIdx = -1;
    var bestSec = -1;
    var firstIdx = -1;
    for (var i = 0; i < widget.slices.length; i++) {
      final s = widget.slices[i];
      if (!period.containsHour(s.hour)) continue;
      if (firstIdx < 0) firstIdx = i;
      final sec = _valueFor(s).inSeconds;
      if (sec > bestSec) {
        bestSec = sec;
        bestIdx = i;
      }
    }
    final target = bestSec > 0 ? bestIdx : firstIdx;
    if (target >= 0) {
      setState(() => _selectedIndex = _selectedIndex == target ? null : target);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slices.isEmpty) return const SizedBox.shrink();

    final selected =
        _selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < widget.slices.length
        ? widget.slices[_selectedIndex!]
        : null;

    final maxSec = widget.slices.fold<int>(
      1800, // minimum 30m scale so short sessions stay readable
      (m, s) => math.max(m, _valueFor(s).inSeconds),
    );
    final peakCap = math.min(3600, maxSec);

    final heading =
        widget.title ??
        (widget.mode == HourlyTimelineMode.screen
            ? 'Phone usage by hour'
            : "Today's hours");

    final accent = switch ((widget.mode, widget.focusFilter)) {
      (HourlyTimelineMode.screen, _) => emerald,
      (HourlyTimelineMode.focus, Kind.work) => coral,
      _ => blue,
    };

    return Container(
      decoration: panel,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                selected == null
                    ? 'Tap bar or period'
                    : hourRangeLabel(selected.hour),
                style: const TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < DaySpan.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _PeriodPill(
                    period: DaySpan.values[i],
                    total: _periodTotal(DaySpan.values[i]),
                    selected:
                        selected != null &&
                        DaySpan.values[i].containsHour(selected.hour),
                    accent: accent,
                    onTap: () => _selectPeriod(DaySpan.values[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 76,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < widget.slices.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(
                        () => _selectedIndex = _selectedIndex == i ? null : i,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: _HourBar(
                                  slice: widget.slices[i],
                                  mode: widget.mode,
                                  focusFilter: widget.focusFilter,
                                  maxHeight: 54,
                                  peakSeconds: peakCap,
                                  selected: _selectedIndex == i,
                                  dimmed:
                                      _selectedIndex != null &&
                                      _selectedIndex != i,
                                  isCurrentHour:
                                      widget.currentHour ==
                                      widget.slices[i].hour,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 14,
                              child: i % 6 == 0
                                  ? FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        shortHourLabel(widget.slices[i].hour),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight:
                                              widget.currentHour ==
                                                      widget.slices[i].hour ||
                                                  _selectedIndex == i
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color:
                                              widget.currentHour ==
                                                      widget.slices[i].hour ||
                                                  _selectedIndex == i
                                              ? ink
                                              : muted,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: selected == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            hourRangeLabel(selected.hour),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          if (widget.mode == HourlyTimelineMode.screen) ...[
                            Text(
                              selected.screen > Duration.zero
                                  ? '${brief(selected.screen)} phone usage'
                                  : 'No phone usage recorded',
                              style: TextStyle(
                                color: selected.screen > Duration.zero
                                    ? emerald
                                    : muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ] else ...[
                            if (selected.study > Duration.zero)
                              Text(
                                'Study ${brief(selected.study)}',
                                style: const TextStyle(
                                  color: blue,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            if (selected.work > Duration.zero)
                              Text(
                                'Work ${brief(selected.work)}',
                                style: const TextStyle(
                                  color: coral,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            if (selected.screen > Duration.zero)
                              Text(
                                'Phone ${brief(selected.screen)}',
                                style: const TextStyle(
                                  color: emerald,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            if (selected.focus == Duration.zero &&
                                selected.screen == Duration.zero)
                              const Text(
                                'No activity in this hour',
                                style: TextStyle(color: muted, fontSize: 12.5),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.period,
    required this.total,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final DaySpan period;
  final Duration total;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasData = total.inSeconds > 0;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: .12) : paper,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: .42)
                : Colors.transparent,
          ),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                period.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: selected ? accent : muted,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                hasData ? brief(total) : '0m',
                style: TextStyle(
                  fontFamily: displayFont,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: hasData ? ink : muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourBar extends StatelessWidget {
  const _HourBar({
    required this.slice,
    required this.mode,
    required this.focusFilter,
    required this.maxHeight,
    required this.peakSeconds,
    required this.selected,
    required this.dimmed,
    required this.isCurrentHour,
  });

  final HourSlice slice;
  final HourlyTimelineMode mode;
  final Kind? focusFilter;
  final double maxHeight;
  final int peakSeconds;
  final bool selected;
  final bool dimmed;
  final bool isCurrentHour;

  @override
  Widget build(BuildContext context) {
    final cap = math.max(1, peakSeconds);
    if (mode == HourlyTimelineMode.screen) {
      final sec = slice.screen.inSeconds;
      final h = sec > 0 ? math.max(4.0, maxHeight * sec / cap) : 3.0;
      return AnimatedOpacity(
        opacity: dimmed ? 0.35 : 1.0,
        duration: const Duration(milliseconds: 160),
        child: Container(
          width: double.infinity,
          height: h.clamp(3.0, maxHeight),
          decoration: BoxDecoration(
            color: sec > 0
                ? emerald
                : (isCurrentHour
                      ? ink.withValues(alpha: .2)
                      : const Color(0xffdae3ef)),
            borderRadius: BorderRadius.circular(4),
            border: selected ? Border.all(color: ink, width: 1.4) : null,
          ),
        ),
      );
    }

    final studySec = focusFilter == Kind.work ? 0 : slice.study.inSeconds;
    final workSec = focusFilter == Kind.study ? 0 : slice.work.inSeconds;
    final totalSec = studySec + workSec;

    if (totalSec <= 0) {
      return AnimatedOpacity(
        opacity: dimmed ? 0.35 : 1.0,
        duration: const Duration(milliseconds: 160),
        child: Container(
          width: double.infinity,
          height: 3,
          decoration: BoxDecoration(
            color: isCurrentHour
                ? ink.withValues(alpha: .24)
                : const Color(0xffdae3ef),
            borderRadius: BorderRadius.circular(3),
            border: selected ? Border.all(color: ink, width: 1.2) : null,
          ),
        ),
      );
    }

    final studyH = studySec > 0
        ? math.max(4.0, maxHeight * studySec / cap)
        : 0.0;
    final workH = workSec > 0 ? math.max(4.0, maxHeight * workSec / cap) : 0.0;

    return AnimatedOpacity(
      opacity: dimmed ? 0.35 : 1.0,
      duration: const Duration(milliseconds: 160),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: selected ? Border.all(color: ink, width: 1.3) : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (workH > 0)
                Container(
                  width: double.infinity,
                  height: workH.clamp(0.0, maxHeight),
                  color: coral,
                ),
              if (studyH > 0)
                Container(
                  width: double.infinity,
                  height: studyH
                      .clamp(0.0, maxHeight - workH)
                      .clamp(0.0, maxHeight),
                  color: blue,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
