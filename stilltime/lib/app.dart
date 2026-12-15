import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/data/still_controller.dart';
import 'core/models/session.dart';
import 'core/theme/design.dart';
import 'features/history/history_view.dart';
import 'features/history/session_editor.dart';
import 'features/profile/profile_page.dart';
import 'features/screentime/screen_time_view.dart';
import 'features/timer/focus_sounds_sheet.dart';
import 'features/timer/timer_sheets.dart';
import 'features/timer/today_view.dart';
import 'features/topics/cloud_sync_sheet.dart';
import 'features/topics/topics_view.dart';

class StillApp extends StatelessWidget {
  const StillApp({super.key});

  @override
  Widget build(BuildContext context) => ProviderScope(
    child: MaterialApp(
      title: 'Still',
      debugShowCheckedModeBanner: false,
      theme: buildStillTheme(),
      home: const Dashboard(),
    ),
  );
}

class Dashboard extends ConsumerStatefulWidget {
  const Dashboard({super.key});

  @override
  ConsumerState<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<Dashboard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      ref.read(stillControllerProvider.notifier).onLifecycleChanged(true);
    } else {
      ref.read(stillControllerProvider.notifier).onLifecycleChanged(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _editSession([Session? session]) async {
    final s = ref.read(stillControllerProvider);
    final data = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => Editor(
        session,
        s.kind,
        s.sessions,
        topics: s.topics,
        initialTopicId: session == null ? s.selectedTopicId : null,
        studyDayHour: s.studyDayHour,
      ),
    );
    if (!mounted || data == null) return;
    final ctrl = ref.read(stillControllerProvider.notifier);
    if (data.remove('delete') == true && session != null) {
      await ctrl.deleteSessionWithUndo(session);
    } else {
      await ctrl.sync('save', data);
    }
  }

  Future<void> _editTopic([Topic? topic]) async {
    final s = ref.read(stillControllerProvider);
    final data = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TopicEditorSheet(topic: topic, initialKind: s.kind),
    );
    if (!mounted || data == null) return;
    final ctrl = ref.read(stillControllerProvider.notifier);
    if (data.remove('deleteTopic') == true) {
      await ctrl.sync('deleteTopic', data);
    } else {
      await ctrl.sync('saveTopic', data);
    }
  }

  Future<void> _pickTopic() async {
    final s = ref.read(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    final picked = await showTopicPickerSheet(
      context: context,
      kind: s.kind,
      topics: s.topics,
      currentTopicId: s.selectedTopicId,
      onCreateTopic: (payload) async {
        await ctrl.sync('saveTopic', payload);
        if (!mounted) return;
        final updated = ref.read(stillControllerProvider);
        final name = (payload['name'] as String).toLowerCase();
        final created = updated.topics
            .where(
              (t) => t.kind == updated.kind && t.name.toLowerCase() == name,
            )
            .firstOrNull;
        if (created != null) {
          ctrl.selectTopic(created.id);
        }
      },
    );
    if (!mounted || picked == null) return;
    ctrl.selectTopic(picked < 0 ? null : picked);
  }

  Future<void> _editNote([Session? savedTarget]) async {
    final s = ref.read(stillControllerProvider);
    final result = await showSessionNoteSheet(
      context: context,
      kind: savedTarget?.kind ?? s.kind,
      initial: savedTarget?.title ?? s.noteDraft,
      isSavedSession: savedTarget != null,
    );
    if (!mounted || result == null) return;
    final ctrl = ref.read(stillControllerProvider.notifier);
    if (savedTarget == null) {
      ctrl.setNoteDraft(result.trim());
    } else {
      await ctrl.sync('updateMeta', {
        'id': savedTarget.id,
        'title': result.trim(),
      });
    }
  }

  Future<void> _editNextStep(Session savedTarget) async {
    final result = await showNextStepSheet(
      context: context,
      initial: savedTarget.nextStep,
    );
    if (!mounted || result == null) return;
    await ref.read(stillControllerProvider.notifier).sync('updateMeta', {
      'id': savedTarget.id,
      'nextStep': result.trim(),
    });
  }

  Future<void> _openCustomInterval() async {
    final s = ref.read(stillControllerProvider);
    final res = await showCustomIntervalSheet(
      context: context,
      initialFocusMinutes: s.timerMinutes,
      initialBreakMinutes: s.breakMinutes,
    );
    if (!mounted || res == null) return;
    ref
        .read(stillControllerProvider.notifier)
        .setTimerIntervals(focusMinutes: res.$1, breakMinutes: res.$2);
  }

  Future<void> _previewAndRestore() async {
    final ctrl = ref.read(stillControllerProvider.notifier);
    final preview = await ctrl.previewImportBackup();
    if (!mounted || preview == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: Text(
          'Found ${preview.topicsCount} topics (${preview.newTopicsCount} new), '
          '${preview.sessionsCount} sessions (${preview.newSessionsCount} new, '
          '${preview.skippedSessionsCount} overlapping skipped), and '
          '${preview.screenDaysCount} screen-time days.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await ctrl.confirmImportBackup();
    }
  }

  void _openBackupSheet() {
    final s = ref.read(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    final totalLogged = s.sessions
        .where((item) => !item.isBreak)
        .fold(Duration.zero, (sum, item) => sum + item.elapsed(s.now));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BackupSheet(
        sessionsCount: s.sessions.length,
        topicsCount: s.topics.length,
        screenDaysCount: s.screenDays.length,
        totalTracked: totalLogged,
        studyDayHour: s.studyDayHour,
        forgottenMinutes: s.forgottenThresholdMinutes,
        hideWidgetNotes: s.hideWidgetNotes,
        lastBackupAt: s.lastBackupAt,
        now: s.now,
        cloudUserEmail: s.cloudUserEmail,
        profile: s.profile,
        permissions: s.permissions,
        onOpenProfile: _openProfilePage,
        onOpenCloudSync: _openCloudSyncSheet,
        onGrantUsageAccess: ctrl.openUsageSettings,
        onGrantNotifications: () => ctrl.sync('requestNotificationPermission'),
        onGrantExactAlarms: ctrl.openExactAlarmSettings,
        onChangeStudyDayHour: ctrl.setStudyDayHour,
        onChangeForgottenMinutes: ctrl.setForgottenThreshold,
        onChangeHideWidgetNotes: ctrl.setHideWidgetNotes,
        onExportJson: () => ctrl.runExportAction('exportJson'),
        onExportCsv: () => ctrl.runExportAction('exportCsv'),
        onImportJson: _previewAndRestore,
      ),
    );
  }

  void _openCloudSyncSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CloudSyncSheet(),
    );
  }

  void _openProfilePage() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
  }

  void _openFocusSoundsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FocusSoundsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<StillState>(stillControllerProvider, (prev, next) {
      final ctrl = ref.read(stillControllerProvider.notifier);
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            action: SnackBarAction(
              label: 'Refresh',
              onPressed: () => ctrl.sync(),
            ),
          ),
        );
        ctrl.clearMessages();
      } else if (next.notice != null && next.notice != prev?.notice) {
        final canUndo = next.undoableSession != null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.notice!),
            duration: Duration(seconds: canUndo ? 5 : 3),
            action: canUndo
                ? SnackBarAction(
                    label: 'Undo',
                    onPressed: () => ctrl.undoDeleteSession(),
                  )
                : null,
          ),
        );
        ctrl.clearMessages();
      }
    });

    final state = ref.watch(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);

    final headerTitle = switch (state.tab) {
      0 => 'Today',
      1 => 'Screen',
      2 => 'Topics',
      _ => 'History',
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 18, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dateLabel(
                                studyDateOf(state.now, state.studyDayHour),
                              ),
                              style: const TextStyle(
                                color: muted,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              headerTitle,
                              style: const TextStyle(
                                fontFamily: displayFont,
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GlassPressable(
                        onTap: !state.loaded ? null : _openProfilePage,
                        child: Glass(
                          radius: 24,
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: Center(
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  state.profile.displayName.trim().isNotEmpty ||
                                          state.cloudUserEmail != null
                                      ? Text(
                                          state.profile.initials(
                                            state.cloudUserEmail,
                                          ),
                                          style: TextStyle(
                                            fontFamily: displayFont,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(
                                              state.profile.avatarColor,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.person_outline_rounded,
                                          size: 20,
                                          color: ink,
                                        ),
                                  if (state.cloudUserEmail != null)
                                    Positioned(
                                      right: -4,
                                      top: -3,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: emerald,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GlassPressable(
                        onTap: !state.loaded ? null : _openFocusSoundsSheet,
                        child: Glass(
                          radius: 24,
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: state.audio.isPlaying
                                    ? blue.withValues(alpha: 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Icon(
                                    state.audio.isPlaying
                                        ? Icons.graphic_eq_rounded
                                        : Icons.headphones_rounded,
                                    size: 20,
                                    color: state.audio.isPlaying ? blue : ink,
                                  ),
                                  if (state.audio.isPlaying)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: emerald,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GlassPressable(
                        onTap: !state.loaded || state.busy
                            ? null
                            : _openBackupSheet,
                        child: const Glass(
                          radius: 24,
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        tooltip: state.tab == 2
                            ? 'New topic'
                            : state.tab == 1
                            ? 'Refresh screen time'
                            : 'Log a past session',
                        onPressed: !state.loaded || state.busy
                            ? null
                            : () {
                                if (state.tab == 2) {
                                  _editTopic();
                                } else if (state.tab == 1) {
                                  ctrl.sync('syncScreenTime');
                                } else {
                                  _editSession();
                                }
                              },
                        icon: Icon(
                          state.tab == 1
                              ? Icons.refresh_rounded
                              : Icons.add_rounded,
                        ),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(42),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 230),
                          child: switch (state.tab) {
                            0 => TodayView(
                              state: state,
                              onSelectKind: ctrl.setKind,
                              onSelectMode: ctrl.setTimerMode,
                              onPickTopic: _pickTopic,
                              onEditNote: () => _editNote(),
                              onOpenCustomInterval: _openCustomInterval,
                              onSelectPresetMinutes: (m) =>
                                  ctrl.setTimerIntervals(focusMinutes: m),
                              onStartFocus: () => ctrl.startFocus(),
                              onContinueLast: ctrl.continueFromLast,
                              onPause: ctrl.pauseSession,
                              onResume: ctrl.resumeSession,
                              onStop: (trimAt) =>
                                  ctrl.stopSession(trimAt: trimAt),
                              onDiscardLive: ctrl.discardLiveSession,
                              onKeepForgotten: ctrl.keepRunningForgotten,
                              onStartBreak: ctrl.startBreak,
                              onDismissBreak: ctrl.dismissBreakOffer,
                              onRateFocus: (level) {
                                final saved = state.justSaved;
                                if (saved != null) {
                                  ctrl.sync('updateMeta', {
                                    'id': saved.id,
                                    'focus': level?.code,
                                  });
                                }
                              },
                              onEditSavedNote: _editNote,
                              onEditNextStep: _editNextStep,
                              onDismissReflection: ctrl.dismissReflection,
                              onOpenScreenTab: () => ctrl.setTab(1),
                              onOpenTopicsTab: () => ctrl.setTab(2),
                              onOpenHistoryForKind: ctrl.openHistoryForKind,
                              onTapSession: _editSession,
                              onQuickSelectTopic: (t) =>
                                  ctrl.selectTopic(t.id, kind: t.kind),
                            ),
                            1 => ScreenTimeView(
                              hasPermission: state.hasUsagePermission,
                              screenDays: state.screenDays,
                              todayApps: state.todayApps,
                              now: state.now,
                              appIcons: state.appIcons,
                              onRequestPermission: ctrl.openUsageSettings,
                              onRefresh: () => ctrl.sync('syncScreenTime'),
                              onFetchAppsRange: ctrl.fetchAppsRange,
                              onRequestIcons: ctrl.requestIcons,
                              onSetAppCategory: (pkg, cat) => ctrl.sync(
                                'setAppCategory',
                                {'packageName': pkg, 'category': cat.name},
                              ),
                            ),
                            2 => TopicsView(
                              topics: state.topics,
                              sessions: state.sessions,
                              now: state.now,
                              studyDayHour: state.studyDayHour,
                              onCreateOrEdit: _editTopic,
                              onStartTopic: (topic) =>
                                  ctrl.startFocus(overrideTopic: topic),
                              onTogglePin: ctrl.togglePinTopic,
                              onQuickAddStarter: (s) => ctrl.sync('saveTopic', {
                                'name': s.name,
                                'kind': s.kind.name,
                                'color': s.color,
                                'goalMinutes': s.goalMinutes,
                                'archived': false,
                              }),
                            ),
                            _ => HistoryView(
                              sessions: state.sessions,
                              topics: state.topics,
                              screenByDate: state.screenByDate,
                              now: state.now,
                              studyDayHour: state.studyDayHour,
                              filterTopicOrKindId: state.historyFilterTopicId,
                              onFilterChanged: ctrl.setHistoryFilter,
                              onLogNew: () => _editSession(),
                              onTapSession: (session) {
                                if (session.end == null) {
                                  ctrl.setTab(0);
                                } else {
                                  _editSession(session);
                                }
                              },
                            ),
                          },
                        ),
                      ),
                      Positioned(
                        bottom: 14,
                        left: 16,
                        right: 16,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: Switcher(
                              const ['Today', 'Screen', 'Topics', 'History'],
                              state.tab,
                              ctrl.setTab,
                              shadow: true,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
