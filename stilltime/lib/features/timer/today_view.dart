import 'package:flutter/material.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';
import '../../core/theme/hourly_timeline.dart';

class TodayView extends StatelessWidget {
  const TodayView({
    super.key,
    required this.state,
    required this.onSelectKind,
    required this.onSelectMode,
    required this.onPickTopic,
    required this.onEditNote,
    required this.onOpenCustomInterval,
    required this.onSelectPresetMinutes,
    required this.onStartFocus,
    required this.onContinueLast,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onDiscardLive,
    required this.onKeepForgotten,
    required this.onStartBreak,
    required this.onDismissBreak,
    required this.onRateFocus,
    required this.onEditSavedNote,
    required this.onEditNextStep,
    required this.onDismissReflection,
    required this.onOpenScreenTab,
    required this.onOpenTopicsTab,
    required this.onOpenHistoryForKind,
    required this.onTapSession,
    required this.onQuickSelectTopic,
    this.onInstallUpdate,
    this.onDismissUpdateBanner,
  });

  final StillState state;
  final ValueChanged<Kind> onSelectKind;
  final ValueChanged<TimerMode> onSelectMode;
  final VoidCallback onPickTopic;
  final VoidCallback onEditNote;
  final VoidCallback onOpenCustomInterval;
  final ValueChanged<int> onSelectPresetMinutes;
  final VoidCallback onStartFocus;
  final ValueChanged<Session> onContinueLast;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final ValueChanged<DateTime?> onStop;
  final VoidCallback onDiscardLive;
  final VoidCallback onKeepForgotten;
  final ValueChanged<Duration> onStartBreak;
  final VoidCallback onDismissBreak;
  final ValueChanged<FocusLevel?> onRateFocus;
  final ValueChanged<Session> onEditSavedNote;
  final ValueChanged<Session> onEditNextStep;
  final VoidCallback onDismissReflection;
  final VoidCallback onOpenScreenTab;
  final VoidCallback onOpenTopicsTab;
  final ValueChanged<Kind> onOpenHistoryForKind;
  final ValueChanged<Session> onTapSession;
  final ValueChanged<Topic> onQuickSelectTopic;
  final VoidCallback? onInstallUpdate;
  final VoidCallback? onDismissUpdateBanner;

  @override
  Widget build(BuildContext context) {
    final now = state.now;
    final studyToday = studyDateOf(now, state.studyDayHour);
    final earliestDay = midnight(studyToday, -6);
    final (windowStart, _) = studyDayWindow(earliestDay, state.studyDayHour);

    final recent = state.sessions
        .where((s) => s.end == null || s.end!.isAfter(windowStart))
        .toList();
    final week = List.generate(
      7,
      (i) => Day(
        midnight(studyToday, i - 6),
        recent,
        now,
        boundaryHour: state.studyDayHour,
      ),
    );
    final topicNames = {for (final t in state.topics) t.id: t.name};
    final todayScreen = state.screenByDate[dateKeyFor(now)];
    final hourSlices = computeDayHours(
      studyToday,
      recent,
      now,
      screenDay: todayScreen,
      boundaryHour: state.studyDayHour,
    );

    return ListView(
      key: const ValueKey('today'),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        _updateAvailableBanner(),
        _hero(context),
        _forgottenBanner(),
        _breakOfferBanner(),
        _reflectionBanner(),
        _continueCard(),
        const SizedBox(height: 14),
        Row(
          children: [
            _metric(Kind.study, week.last.study),
            const SizedBox(width: 12),
            _metric(Kind.work, week.last.work),
          ],
        ),
        _screenPulseCard(),
        _todayKindHistoryCard(studyToday),
        const SizedBox(height: 12),
        DayHourlyTimelineCard(
          slices: hourSlices,
          mode: HourlyTimelineMode.focus,
          title: '${state.kind.label} hours today',
          focusFilter: state.kind,
          currentHour: now.hour,
        ),
        _quickTopicsCard(week.last),
        const SizedBox(height: 12),
        Week(week, topicNames: topicNames, screenByDate: state.screenByDate),
        if (state.studyDayHour > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Center(
              child: Text(
                'Study day starts at ${state.studyDayHour}:00 AM · Timestamps preserved',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }

  Widget _updateAvailableBanner() {
    if (!state.showUpdateBanner || state.updateInfo == null) {
      return const SizedBox.shrink();
    }
    final update = state.updateInfo!;
    final progress = state.updateDownloadProgress;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .94),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: emerald.withValues(alpha: .35)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D0F1E3A),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.system_update_alt_rounded,
                    color: emerald,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Still v${update.latestVersion} (Build ${update.latestBuild}) available',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: ink,
                        ),
                      ),
                      Text(
                        progress != null
                            ? 'Downloading update... ${(progress * 100).round()}%'
                            : 'Tap Install to update directly in-app',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (progress == null && onInstallUpdate != null)
                  FilledButton.tonal(
                    onPressed: onInstallUpdate,
                    child: const Text('Install'),
                  ),
                if (progress == null && onDismissUpdateBanner != null)
                  IconButton(
                    tooltip: 'Dismiss',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDismissUpdateBanner,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress > 0 ? progress : null,
                  minHeight: 5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final active = state.live;
    final now = state.now;
    final motion = !MediaQuery.disableAnimationsOf(context);
    final mood = active?.isBreak == true
        ? HorizonMood.breakMood
        : (state.kind == Kind.work ? HorizonMood.work : HorizonMood.study);
    final glowColor = switch (mood) {
      HorizonMood.work => coral,
      HorizonMood.breakMood => emerald,
      HorizonMood.study => blue,
    };

    final Duration displayDuration;
    final double? progress;
    if (active != null) {
      final rem = active.remaining(now);
      displayDuration = rem ?? active.elapsed(now);
      progress = active.progress(now);
    } else {
      displayDuration = state.isTimerMode
          ? Duration(minutes: state.timerMinutes)
          : Duration.zero;
      progress = null;
    }

    final clockText =
        active == null && state.isTimerMode && displayDuration.inHours == 0
        ? '${two(displayDuration.inMinutes)}:${two(displayDuration.inSeconds % 60)}'
        : (active != null &&
                  active.targetDuration != null &&
                  displayDuration.inHours == 0
              ? '${two(displayDuration.inMinutes)}:${two(displayDuration.inSeconds % 60)}'
              : clock(displayDuration));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: .16),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(34),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedSwitcher(
                  duration: motion
                      ? const Duration(milliseconds: 360)
                      : Duration.zero,
                  child: CustomPaint(
                    key: ValueKey(mood),
                    painter: Horizon(mood),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
              child: Column(
                children: [
                  if (active == null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 245),
                      child: Switcher(
                        const ['Study', 'Work'],
                        state.kind.index,
                        (i) => onSelectKind(Kind.values[i]),
                      ),
                    )
                  else
                    Glass(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        child: Text(
                          _liveStatusText(active),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: active == null && state.isTimerMode
                        ? onOpenCustomInterval
                        : null,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clockText,
                        style: const TextStyle(
                          fontFamily: displayFont,
                          fontSize: 62,
                          letterSpacing: -2.5,
                          height: 1.06,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  if (active != null && progress != null) ...[
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: .42),
                          valueColor: const AlwaysStoppedAnimation(ink),
                        ),
                      ),
                    ),
                  ],
                  if (active == null) ...[
                    const SizedBox(height: 8),
                    _modeToggleStrip(),
                  ],
                  const SizedBox(height: 14),
                  _heroContextRow(active),
                  const SizedBox(height: 26),
                  _heroControls(active),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _liveStatusText(Session active) {
    if (active.isPaused) {
      return active.isBreak ? 'Break paused' : '${active.kind.label} paused';
    }
    if (active.isBreak) return 'Break · Rest & recharge';
    return switch (active.mode) {
      TimerMode.stopwatch => '${active.kind.label} in progress',
      TimerMode.countdown => '${active.kind.label} timer',
      TimerMode.pomodoro =>
        '${active.kind.label} · ${active.breakDuration != null ? '${active.breakDuration!.inMinutes}m break next' : 'Timer'}',
    };
  }

  Widget _modeToggleStrip() {
    if (!state.isTimerMode) {
      return GlassPressable(
        onTap: () => onSelectMode(TimerMode.countdown),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .36),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: .6)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_outlined, size: 14, color: ink),
              SizedBox(width: 6),
              Text(
                'Stopwatch  ·  Use timer',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      );
    }

    const presets = [15, 25, 50];
    final current = state.timerMinutes;
    final customLabel = state.breakMinutes > 0
        ? '${!presets.contains(current) ? '${current}m · ' : ''}${state.breakMinutes}m brk'
        : (!presets.contains(current) ? '${current}m' : 'Custom');

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final m in presets)
          _PresetPill(
            label: '${m}m',
            selected: current == m,
            onTap: () => onSelectPresetMinutes(m),
          ),
        _PresetPill(
          label: customLabel,
          selected: !presets.contains(current),
          onTap: onOpenCustomInterval,
        ),
        _PresetPill(
          label: 'Stopwatch',
          selected: false,
          onTap: () => onSelectMode(TimerMode.stopwatch),
        ),
      ],
    );
  }

  Widget _heroContextRow(Session? active) {
    if (active != null) {
      final topicName = active.isBreak
          ? null
          : active.resolvedTopicName(state.topicById);
      final topicColor = active.resolvedTopicColor(state.topicById);
      final note = active.isBreak ? '' : active.title;
      if ((topicName == null || topicName.isEmpty) && note.isEmpty) {
        return const SizedBox(height: 18);
      }
      return Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          if (topicName != null && topicName.isNotEmpty)
            Glass(
              blur: 18,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (topicColor != null) ...[
                      TopicDot(Color(topicColor), size: 8),
                      const SizedBox(width: 7),
                    ],
                    Text(
                      topicName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (note.isNotEmpty)
            Glass(
              blur: 18,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      );
    }

    final topic = state.selectedTopic;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        GlassPressable(
          onTap: onPickTopic,
          child: Glass(
            blur: 18,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (topic != null) ...[
                    TopicDot(Color(topic.colorValue), size: 8),
                    const SizedBox(width: 7),
                  ] else ...[
                    const Icon(Icons.tag_rounded, size: 15, color: muted),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    topic?.name ?? 'Topic',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: topic == null ? muted : ink,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        GlassPressable(
          onTap: onEditNote,
          child: Glass(
            blur: 18,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.edit_outlined, size: 14, color: muted),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      state.noteDraft.isEmpty ? 'Add note' : state.noteDraft,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: state.noteDraft.isEmpty ? muted : ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroControls(Session? active) {
    final disabled = state.busy || !state.loaded;
    if (active == null) {
      return GlassPressable(
        onTap: disabled ? null : onStartFocus,
        child: Glass(
          shadow: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.play_arrow_rounded, color: ink),
                const SizedBox(width: 8),
                Text(
                  'Start ${state.kind.label.toLowerCase()}',
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        GlassPressable(
          onTap: disabled ? null : (active.isPaused ? onResume : onPause),
          child: Glass(
            shadow: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    active.isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    color: ink,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    active.isPaused ? 'Resume' : 'Pause',
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        GlassPressable(
          onTap: disabled ? null : () => onStop(null),
          child: const Glass(
            shadow: true,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.stop_rounded, color: ink, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'Stop and save',
                    style: TextStyle(
                      fontFamily: displayFont,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (active.isPaused ||
            active.elapsed(state.now) < const Duration(minutes: 1))
          GlassPressable(
            onTap: disabled ? null : onDiscardLive,
            child: Glass(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 15,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: coral.withValues(alpha: .9),
                      size: 19,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Discard',
                      style: TextStyle(
                        fontFamily: displayFont,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _continueCard() {
    if (state.justSaved != null || state.breakOffer != null) {
      return const SizedBox.shrink();
    }
    final last = state.continueCandidate;
    if (last == null) return const SizedBox.shrink();
    final topicName = last.resolvedTopicName(state.topicById);
    final topicColor = last.resolvedTopicColor(state.topicById);
    final subject = (topicName != null && topicName.isNotEmpty)
        ? topicName
        : last.kind.label;
    final accent = topicColor != null
        ? Color(topicColor)
        : (last.kind == Kind.study ? blue : coral);

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GlassPressable(
        onTap: state.busy || !state.loaded ? null : () => onContinueLast(last),
        child: Container(
          decoration: panel,
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          child: Row(
            children: [
              TopicDot(accent, size: 10),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Continue $subject',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: displayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Next: ${last.nextStep}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.play_arrow_rounded, color: accent, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _forgottenBanner() {
    final prompt = state.forgottenPrompt;
    if (prompt == null) return const SizedBox.shrink();
    final trim = prompt.suggestedTrim;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        decoration: panel,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 19, color: coral),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Timer running for ${brief(prompt.elapsed)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              trim != null
                  ? 'No phone activity since ${timeLabel(trim)}. Did you forget to stop it?'
                  : 'Still studying or stepped away? You can keep going, stop, or discard.',
              style: const TextStyle(color: muted, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (trim != null)
                  FilledButton.tonal(
                    onPressed: () => onStop(trim),
                    child: Text('Trim to ${timeLabel(trim)}'),
                  ),
                ActionChip(
                  label: const Text('Stop now'),
                  onPressed: () => onStop(null),
                ),
                ActionChip(
                  label: const Text('Keep running'),
                  onPressed: onKeepForgotten,
                ),
                ActionChip(
                  label: const Text('Discard'),
                  onPressed: onDiscardLive,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _breakOfferBanner() {
    final offer = state.breakOffer;
    if (offer == null || state.live != null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        decoration: panel,
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.coffee_rounded, size: 19, color: emerald),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${brief(offer.completedDuration)} focus complete · Ready for a break?',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: onDismissBreak,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => onStartBreak(offer.breakDuration),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text('Start ${brief(offer.breakDuration)} break'),
                ),
                TextButton(
                  onPressed: onDismissBreak,
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _reflectionBanner() {
    final saved = state.justSaved;
    if (saved == null || state.live != null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        decoration: panel,
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: blue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved ${brief(saved.elapsed(state.now))} · Leave a note or next step?',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${saved.name} · ${fullDateLabel(saved.start)} · ${clock12Label(saved.start)} – ${saved.end == null ? 'now' : clock12Label(saved.end!)}',
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: onDismissReflection,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final level in FocusLevel.values.reversed)
                  ChoiceChip(
                    label: Text(level.label),
                    selected: saved.focus == level,
                    onSelected: (_) =>
                        onRateFocus(saved.focus == level ? null : level),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.edit_note_rounded, size: 16),
                  label: Text(saved.title.isEmpty ? 'Add note' : 'Edit note'),
                  onPressed: () => onEditSavedNote(saved),
                ),
                ActionChip(
                  avatar: const Icon(Icons.redo_rounded, size: 15),
                  label: Text(
                    saved.nextStep.isEmpty ? 'Next step' : 'Edit next',
                  ),
                  onPressed: () => onEditNextStep(saved),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(Kind type, Duration duration) {
    final activeColor = type == Kind.study ? blue : coral;
    final selected = state.kind == type;
    return Expanded(
      child: GlassPressable(
        onTap: () => onOpenHistoryForKind(type),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: selected
                ? Border.all(color: activeColor.withValues(alpha: .35))
                : null,
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F1E3A),
                blurRadius: 20,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    type == Kind.study
                        ? Icons.menu_book_rounded
                        : Icons.work_outline_rounded,
                    size: 19,
                    color: activeColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: muted,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                child: Text(
                  brief(duration),
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _todayKindHistoryCard(DateTime studyToday) {
    final activeKind = state.kind;
    final accent = activeKind == Kind.study ? blue : coral;
    final byId = state.topicById;
    final matches = state.sessions
        .where(
          (s) =>
              !s.isBreak &&
              s.kind == activeKind &&
              s.onDay(studyToday, state.now, boundaryHour: state.studyDayHour) >
                  Duration.zero,
        )
        .toList();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        decoration: panel,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "Today's ${activeKind.label.toLowerCase()} history",
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => onOpenHistoryForKind(activeKind),
                  child: Text(
                    'See all ›',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (matches.isEmpty)
              Text(
                'No ${activeKind.label.toLowerCase()} sessions logged today yet.',
                style: const TextStyle(color: muted, fontSize: 13),
              )
            else
              for (var i = 0; i < matches.take(3).length; i++) ...[
                if (i > 0)
                  Divider(height: 14, color: muted.withValues(alpha: .14)),
                Builder(
                  builder: (_) {
                    final s = matches[i];
                    final topicName = s.resolvedTopicName(byId);
                    final topicColor = s.resolvedTopicColor(byId);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: s.end == null ? null : () => onTapSession(s),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            TopicDot(
                              topicColor != null ? Color(topicColor) : accent,
                              size: 9,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    topicName != null
                                        ? '${timeRangeLabel(s)} · $topicName'
                                        : timeRangeLabel(s),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              brief(s.elapsed(state.now)),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _screenPulseCard() {
    final todayKey = dateKeyFor(state.now);
    final todayScreen = state.screenByDate[todayKey];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassPressable(
        onTap: onOpenScreenTab,
        child: Container(
          decoration: panel,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: state.hasUsagePermission || todayScreen != null
              ? Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: emerald.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.smartphone_rounded,
                        color: emerald,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Screen time today',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            todayScreen == null
                                ? '0m today'
                                : '${brief(todayScreen.total)} · ${todayScreen.unlocks} unlocks',
                            style: const TextStyle(
                              fontFamily: displayFont,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: muted),
                  ],
                )
              : Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: blue.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.phonelink_setup_rounded,
                        color: blue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Connect phone screen time',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            'Track daily usage, app breakdown & history',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: muted),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _quickTopicsCard(Day todayData) {
    final activeTopics = state.topics.where((t) => !t.archived).toList();
    if (activeTopics.isEmpty) return const SizedBox.shrink();
    final todayEntries = todayData.byTopic.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final byId = state.topicById;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        decoration: panel,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Focus topics',
                    style: TextStyle(
                      fontFamily: displayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: onOpenTopicsTab,
                  child: const Text(
                    'See all',
                    style: TextStyle(
                      color: blue,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (todayEntries.isNotEmpty) ...[
              for (final entry in todayEntries.take(3))
                if (byId.containsKey(entry.key))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        TopicDot(Color(byId[entry.key]!.colorValue), size: 9),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            byId[entry.key]!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          brief(entry.value),
                          style: const TextStyle(
                            color: muted,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
            ] else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in activeTopics.take(5))
                    ActionChip(
                      avatar: TopicDot(Color(t.colorValue), size: 8),
                      label: Text(t.name),
                      onPressed: state.live == null
                          ? () => onQuickSelectTopic(t)
                          : null,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: selected ? Colors.white : Colors.white.withValues(alpha: .48),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? Colors.white : Colors.white.withValues(alpha: .65),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? ink : muted,
        ),
      ),
    ),
  );
}
