import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import '../models/session.dart';
import 'app_updater.dart';
import 'cloud_sync.dart';

class BreakOffer {
  const BreakOffer({
    required this.kind,
    required this.breakDuration,
    required this.completedDuration,
    this.topicName,
  });

  final Kind kind;
  final Duration breakDuration;
  final Duration completedDuration;
  final String? topicName;
}

class ForgottenPrompt {
  const ForgottenPrompt({required this.elapsed, this.suggestedTrim});
  final Duration elapsed;
  final DateTime? suggestedTrim;
}

class ImportPreview {
  const ImportPreview({
    required this.topicsCount,
    required this.newTopicsCount,
    required this.sessionsCount,
    required this.newSessionsCount,
    required this.skippedSessionsCount,
    required this.screenDaysCount,
  });

  final int topicsCount;
  final int newTopicsCount;
  final int sessionsCount;
  final int newSessionsCount;
  final int skippedSessionsCount;
  final int screenDaysCount;
}

class FocusAudioTrack {
  const FocusAudioTrack({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

const focusAudioTracks = [
  FocusAudioTrack(
    id: 'soul_pad',
    title: 'Soulful Pad',
    subtitle: 'Warm Cmaj9–Am9–Fmaj9–G6 ambient chords',
  ),
  FocusAudioTrack(
    id: 'rain',
    title: 'Midnight Rain',
    subtitle: 'Soft steady rainfall for deep focus',
  ),
  FocusAudioTrack(
    id: 'alpha',
    title: 'Alpha Flow',
    subtitle: '10 Hz warm harmonic drone',
  ),
  FocusAudioTrack(
    id: 'brown',
    title: 'Deep Brown',
    subtitle: 'Low-rumble noise to mask distractions',
  ),
];

class DevicePermissions {
  const DevicePermissions({
    this.usageAccess = false,
    this.notifications = true,
    this.exactAlarms = true,
  });

  final bool usageAccess;
  final bool notifications;
  final bool exactAlarms;

  int get grantedCount =>
      (usageAccess ? 1 : 0) + (notifications ? 1 : 0) + (exactAlarms ? 1 : 0);

  factory DevicePermissions.decode(
    Map<dynamic, dynamic>? raw,
    bool fallbackUsage,
  ) {
    if (raw == null) return DevicePermissions(usageAccess: fallbackUsage);
    return DevicePermissions(
      usageAccess: raw['usageAccess'] == true,
      notifications: raw['notifications'] != false,
      exactAlarms: raw['exactAlarms'] != false,
    );
  }
}

class FocusAudioState {
  const FocusAudioState({
    this.trackId = 'soul_pad',
    this.isPlaying = false,
    this.volume = 0.65,
    this.syncWithTimer = true,
  });

  final String trackId;
  final bool isPlaying;
  final double volume;
  final bool syncWithTimer;

  FocusAudioTrack get track => focusAudioTracks.firstWhere(
    (t) => t.id == trackId,
    orElse: () => focusAudioTracks.first,
  );

  factory FocusAudioState.decode(Map<dynamic, dynamic> raw) => FocusAudioState(
    trackId: raw['trackId'] as String? ?? 'soul_pad',
    isPlaying: raw['isPlaying'] == true,
    volume: ((raw['volume'] as num?)?.toDouble() ?? 0.65).clamp(0.0, 1.0),
    syncWithTimer: raw['syncWithTimer'] as bool? ?? true,
  );

  FocusAudioState copyWith({
    String? trackId,
    bool? isPlaying,
    double? volume,
    bool? syncWithTimer,
  }) => FocusAudioState(
    trackId: trackId ?? this.trackId,
    isPlaying: isPlaying ?? this.isPlaying,
    volume: volume ?? this.volume,
    syncWithTimer: syncWithTimer ?? this.syncWithTimer,
  );
}

class StillState {
  const StillState({
    this.sessions = const [],
    this.topics = const [],
    this.screenDays = const [],
    this.todayApps = const [],
    this.appIcons = const {},
    this.hasUsagePermission = false,
    this.suggestedTrimAt,
    this.live,
    this.kind = Kind.study,
    this.timerMode = TimerMode.stopwatch,
    this.timerMinutes = 25,
    this.breakMinutes = 5,
    this.studyDayHour = 0,
    this.forgottenThresholdMinutes = 180,
    this.hideWidgetNotes = false,
    this.lastBackupAt,
    this.selectedTopicId,
    this.noteDraft = '',
    this.tab = 0,
    this.historyFilterTopicId,
    this.justSaved,
    this.breakOffer,
    this.dismissedForgottenId,
    this.undoableSession,
    this.busy = false,
    this.loaded = false,
    required this.now,
    this.audio = const FocusAudioState(),
    this.permissions = const DevicePermissions(),
    this.profile = const UserProfileData(),
    this.cloudUrl = '',
    this.cloudKey = '',
    this.cloudSyncScreen = true,
    this.lastCloudSyncAt,
    this.lastCloudUserId = '',
    this.cloudUserEmail,
    this.cloudBusy = false,
    this.checkingUpdate = false,
    this.updateInfo,
    this.updateDownloadProgress,
    this.dismissedUpdateTag,
    this.appVersion = AppUpdateService.currentVersion,
    this.appBuild = AppUpdateService.currentBuild,
    this.notice,
    this.error,
  });

  final List<Session> sessions;
  final List<Topic> topics;
  final List<ScreenDay> screenDays;
  final List<AppUsage> todayApps;
  final Map<String, Uint8List> appIcons;
  final bool hasUsagePermission;
  final DateTime? suggestedTrimAt;

  final Session? live;
  final Kind kind;
  final TimerMode timerMode;
  final int timerMinutes;
  final int breakMinutes;
  final int studyDayHour;
  final int forgottenThresholdMinutes;
  final bool hideWidgetNotes;
  final DateTime? lastBackupAt;

  final int? selectedTopicId;
  final String noteDraft;
  final int tab;
  final int? historyFilterTopicId;
  final Session? justSaved;
  final BreakOffer? breakOffer;
  final int? dismissedForgottenId;
  final Session? undoableSession;

  final bool busy;
  final bool loaded;
  final DateTime now;
  final FocusAudioState audio;
  final DevicePermissions permissions;
  final UserProfileData profile;
  final String cloudUrl;
  final String cloudKey;
  final bool cloudSyncScreen;
  final DateTime? lastCloudSyncAt;
  final String lastCloudUserId;
  final String? cloudUserEmail;
  final bool cloudBusy;
  final bool checkingUpdate;
  final AppUpdateInfo? updateInfo;
  final double? updateDownloadProgress;
  final String? dismissedUpdateTag;
  final String appVersion;
  final int appBuild;
  final String? notice;
  final String? error;

  String get effectiveCloudUrl =>
      CloudSyncService.instance.resolveUrl(cloudUrl);
  String get effectiveCloudKey =>
      CloudSyncService.instance.resolveKey(cloudKey);
  bool get hasCloudProject =>
      effectiveCloudUrl.isNotEmpty && effectiveCloudKey.isNotEmpty;
  bool get showUpdateBanner =>
      updateInfo?.isUpdateAvailable == true &&
      dismissedUpdateTag != updateInfo?.tagName;

  Map<int, Topic> get topicById => {for (final t in topics) t.id: t};

  Map<String, ScreenDay> get screenByDate => {
    for (final d in screenDays) d.dateKey: d,
  };

  Topic? get selectedTopic {
    final id = selectedTopicId;
    if (id == null) return null;
    final t = topicById[id];
    if (t == null || t.kind != kind || t.archived) return null;
    return t;
  }

  bool get isTimerMode => timerMode != TimerMode.stopwatch;
  int get activeTargetMinutes => isTimerMode ? timerMinutes : 0;

  /// Latest completed non-break session that recorded a "nextStep" breadcrumb.
  Session? get continueCandidate {
    if (live != null) return null;
    for (final s in sessions) {
      if (s.end != null && !s.isBreak) {
        if (s.nextStep.isNotEmpty) return s;
        break;
      }
    }
    return null;
  }

  ForgottenPrompt? get forgottenPrompt {
    final active = live;
    if (active == null ||
        active.isPaused ||
        active.isBreak ||
        active.mode != TimerMode.stopwatch ||
        active.id == dismissedForgottenId) {
      return null;
    }
    final elapsed = active.elapsed(now);
    if (suggestedTrimAt != null) {
      return ForgottenPrompt(elapsed: elapsed, suggestedTrim: suggestedTrimAt);
    }
    if (elapsed.inMinutes >= forgottenThresholdMinutes) {
      return ForgottenPrompt(elapsed: elapsed);
    }
    return null;
  }

  StillState copyWith({
    List<Session>? sessions,
    List<Topic>? topics,
    List<ScreenDay>? screenDays,
    List<AppUsage>? todayApps,
    Map<String, Uint8List>? appIcons,
    bool? hasUsagePermission,
    Object? suggestedTrimAt = _sentinel,
    Object? live = _sentinel,
    Kind? kind,
    TimerMode? timerMode,
    int? timerMinutes,
    int? breakMinutes,
    int? studyDayHour,
    int? forgottenThresholdMinutes,
    bool? hideWidgetNotes,
    Object? lastBackupAt = _sentinel,
    Object? selectedTopicId = _sentinel,
    String? noteDraft,
    int? tab,
    Object? historyFilterTopicId = _sentinel,
    Object? justSaved = _sentinel,
    Object? breakOffer = _sentinel,
    Object? dismissedForgottenId = _sentinel,
    Object? undoableSession = _sentinel,
    bool? busy,
    bool? loaded,
    DateTime? now,
    FocusAudioState? audio,
    DevicePermissions? permissions,
    UserProfileData? profile,
    String? cloudUrl,
    String? cloudKey,
    bool? cloudSyncScreen,
    Object? lastCloudSyncAt = _sentinel,
    String? lastCloudUserId,
    Object? cloudUserEmail = _sentinel,
    bool? cloudBusy,
    bool? checkingUpdate,
    Object? updateInfo = _sentinel,
    Object? updateDownloadProgress = _sentinel,
    Object? dismissedUpdateTag = _sentinel,
    String? appVersion,
    int? appBuild,
    Object? notice = _sentinel,
    Object? error = _sentinel,
  }) => StillState(
    sessions: sessions ?? this.sessions,
    topics: topics ?? this.topics,
    screenDays: screenDays ?? this.screenDays,
    todayApps: todayApps ?? this.todayApps,
    appIcons: appIcons ?? this.appIcons,
    hasUsagePermission: hasUsagePermission ?? this.hasUsagePermission,
    suggestedTrimAt: identical(suggestedTrimAt, _sentinel)
        ? this.suggestedTrimAt
        : suggestedTrimAt as DateTime?,
    live: identical(live, _sentinel) ? this.live : live as Session?,
    kind: kind ?? this.kind,
    timerMode: timerMode ?? this.timerMode,
    timerMinutes: timerMinutes ?? this.timerMinutes,
    breakMinutes: breakMinutes ?? this.breakMinutes,
    studyDayHour: studyDayHour ?? this.studyDayHour,
    forgottenThresholdMinutes:
        forgottenThresholdMinutes ?? this.forgottenThresholdMinutes,
    hideWidgetNotes: hideWidgetNotes ?? this.hideWidgetNotes,
    lastBackupAt: identical(lastBackupAt, _sentinel)
        ? this.lastBackupAt
        : lastBackupAt as DateTime?,
    selectedTopicId: identical(selectedTopicId, _sentinel)
        ? this.selectedTopicId
        : selectedTopicId as int?,
    noteDraft: noteDraft ?? this.noteDraft,
    tab: tab ?? this.tab,
    historyFilterTopicId: identical(historyFilterTopicId, _sentinel)
        ? this.historyFilterTopicId
        : historyFilterTopicId as int?,
    justSaved: identical(justSaved, _sentinel)
        ? this.justSaved
        : justSaved as Session?,
    breakOffer: identical(breakOffer, _sentinel)
        ? this.breakOffer
        : breakOffer as BreakOffer?,
    dismissedForgottenId: identical(dismissedForgottenId, _sentinel)
        ? this.dismissedForgottenId
        : dismissedForgottenId as int?,
    undoableSession: identical(undoableSession, _sentinel)
        ? this.undoableSession
        : undoableSession as Session?,
    busy: busy ?? this.busy,
    loaded: loaded ?? this.loaded,
    now: now ?? this.now,
    audio: audio ?? this.audio,
    permissions: permissions ?? this.permissions,
    profile: profile ?? this.profile,
    cloudUrl: cloudUrl ?? this.cloudUrl,
    cloudKey: cloudKey ?? this.cloudKey,
    cloudSyncScreen: cloudSyncScreen ?? this.cloudSyncScreen,
    lastCloudSyncAt: identical(lastCloudSyncAt, _sentinel)
        ? this.lastCloudSyncAt
        : lastCloudSyncAt as DateTime?,
    lastCloudUserId: lastCloudUserId ?? this.lastCloudUserId,
    cloudUserEmail: identical(cloudUserEmail, _sentinel)
        ? this.cloudUserEmail
        : cloudUserEmail as String?,
    cloudBusy: cloudBusy ?? this.cloudBusy,
    checkingUpdate: checkingUpdate ?? this.checkingUpdate,
    updateInfo: identical(updateInfo, _sentinel)
        ? this.updateInfo
        : updateInfo as AppUpdateInfo?,
    updateDownloadProgress: identical(updateDownloadProgress, _sentinel)
        ? this.updateDownloadProgress
        : updateDownloadProgress as double?,
    dismissedUpdateTag: identical(dismissedUpdateTag, _sentinel)
        ? this.dismissedUpdateTag
        : dismissedUpdateTag as String?,
    appVersion: appVersion ?? this.appVersion,
    appBuild: appBuild ?? this.appBuild,
    notice: identical(notice, _sentinel) ? this.notice : notice as String?,
    error: identical(error, _sentinel) ? this.error : error as String?,
  );
}

const Object _sentinel = Object();

final stillControllerProvider = NotifierProvider<StillController, StillState>(
  StillController.new,
);

class StillController extends Notifier<StillState> {
  static const channel = MethodChannel('still/log');
  Timer? _tick;
  Timer? _cloudSyncDebounce;
  StreamSubscription<AuthState>? _authSub;
  bool _refreshPending = false;
  bool _completingCountdown = false;
  bool _didInitialCloudSync = false;

  @override
  StillState build() {
    ref.onDispose(() {
      _tick?.cancel();
      _cloudSyncDebounce?.cancel();
      _authSub?.cancel();
      channel.setMethodCallHandler(null);
    });
    channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') {
        await sync();
      } else if (call.method == 'updateDownloadProgress') {
        final args = call.arguments as Map?;
        final p = (args?['progress'] as num?)?.toDouble();
        if (p != null) {
          state = state.copyWith(updateDownloadProgress: p.clamp(0.0, 1.0));
        }
      }
    });
    Future.microtask(() => sync());
    return StillState(now: DateTime.now());
  }

  void clearMessages() {
    if (state.notice != null || state.error != null) {
      state = state.copyWith(notice: null, error: null);
    }
  }

  void clearUndo() {
    if (state.undoableSession != null) {
      state = state.copyWith(undoableSession: null);
    }
  }

  void setTab(int index) {
    state = state.copyWith(tab: index, now: DateTime.now());
  }

  void openHistoryForKind(Kind kind) {
    state = state.copyWith(
      tab: 3,
      historyFilterTopicId: kind == Kind.study ? -1 : -2,
      now: DateTime.now(),
    );
  }

  void setKind(Kind kind) {
    state = state.copyWith(kind: kind, selectedTopicId: null);
  }

  void setTimerMode(TimerMode mode) {
    state = state.copyWith(
      timerMode: mode == TimerMode.stopwatch
          ? TimerMode.stopwatch
          : TimerMode.countdown,
    );
  }

  void setTimerIntervals({required int focusMinutes, int? breakMinutes}) {
    state = state.copyWith(
      timerMinutes: focusMinutes.clamp(1, 240),
      breakMinutes: (breakMinutes ?? state.breakMinutes).clamp(0, 60),
    );
  }

  Future<void> setStudyDayHour(int hour) async {
    final clamped = hour.clamp(0, 6);
    state = state.copyWith(studyDayHour: clamped);
    await sync('setSetting', {'key': 'study_day_hour', 'value': '$clamped'});
  }

  Future<void> setForgottenThreshold(int minutes) async {
    final clamped = minutes.clamp(30, 720);
    state = state.copyWith(forgottenThresholdMinutes: clamped);
    await sync('setSetting', {'key': 'forgotten_minutes', 'value': '$clamped'});
  }

  Future<void> setHideWidgetNotes(bool hide) async {
    state = state.copyWith(hideWidgetNotes: hide);
    await sync('setSetting', {
      'key': 'hide_widget_notes',
      'value': hide ? '1' : '0',
    });
  }

  void selectTopic(int? topicId, {Kind? kind}) {
    state = state.copyWith(kind: kind ?? state.kind, selectedTopicId: topicId);
  }

  void setNoteDraft(String note) {
    state = state.copyWith(noteDraft: note);
  }

  void setHistoryFilter(int? topicOrKindId) {
    state = state.copyWith(historyFilterTopicId: topicOrKindId);
  }

  void dismissReflection() {
    state = state.copyWith(justSaved: null);
  }

  void dismissBreakOffer() {
    state = state.copyWith(breakOffer: null);
  }

  void keepRunningForgotten() {
    final active = state.live;
    if (active != null) {
      state = state.copyWith(dismissedForgottenId: active.id);
    }
  }

  void dismissUpdateBanner() {
    final tag = state.updateInfo?.tagName;
    if (tag != null) {
      state = state.copyWith(dismissedUpdateTag: tag);
    }
  }

  void onLifecycleChanged(bool resumed) {
    if (resumed) {
      sync('syncScreenTime').then((_) {
        if (state.updateInfo?.isUpdateAvailable == true) {
          checkForUpdates(quiet: true);
        }
      });
    } else {
      _tick?.cancel();
    }
  }

  void _scheduleTick() {
    _tick?.cancel();
    final active = state.live;
    final period = active != null && !active.isPaused
        ? const Duration(seconds: 1)
        : const Duration(seconds: 30);
    _tick = Timer.periodic(period, (_) {
      final next = DateTime.now();
      final currLive = state.live;
      if (currLive != null &&
          !currLive.isPaused &&
          currLive.targetDuration != null &&
          currLive.remaining(next) == Duration.zero &&
          !_completingCountdown) {
        _handleCountdownReachedZero(currLive, next);
        return;
      }
      if (studyDateOf(state.now, state.studyDayHour) !=
              studyDateOf(next, state.studyDayHour) ||
          (currLive != null && !currLive.isPaused && state.tab == 0)) {
        state = state.copyWith(now: next);
      }
    });
  }

  Future<void> _handleCountdownReachedZero(Session active, DateTime at) async {
    _completingCountdown = true;
    try {
      HapticFeedback.mediumImpact();
      await sync('stop', {'id': active.id});
      if (!active.isBreak) {
        final suggestedBreak =
            active.breakDuration ??
            (active.targetDuration != null &&
                    active.targetDuration!.inMinutes >= 20
                ? const Duration(minutes: 5)
                : Duration.zero);
        if (suggestedBreak > Duration.zero) {
          state = state.copyWith(
            breakOffer: BreakOffer(
              kind: active.kind,
              breakDuration: suggestedBreak,
              completedDuration: active.targetDuration ?? active.elapsed(at),
              topicName: active.resolvedTopicName(state.topicById),
            ),
          );
        }
      } else {
        state = state.copyWith(notice: 'Break finished. Ready when you are.');
      }
    } finally {
      _completingCountdown = false;
    }
  }

  void _applySnapshot(dynamic raw) {
    final List<dynamic> rawSessions;
    final List<dynamic> rawTopics;
    final List<dynamic> rawScreenDays;
    final List<dynamic> rawTodayApps;
    final bool permission;
    final Map<dynamic, dynamic>? rawPerms;
    final int? suggestedTrimMs;
    final Map<dynamic, dynamic>? settings;
    final Map<dynamic, dynamic>? rawAudio;
    final String? pkgVersion;
    final int? pkgBuild;

    if (raw is Map) {
      rawSessions = (raw['sessions'] as List?) ?? const [];
      rawTopics = (raw['topics'] as List?) ?? const [];
      rawScreenDays = (raw['screenDays'] as List?) ?? const [];
      rawTodayApps = (raw['todayApps'] as List?) ?? const [];
      permission = raw['hasUsagePermission'] == true;
      rawPerms = raw['permissions'] as Map?;
      suggestedTrimMs = (raw['suggestedTrimAt'] as num?)?.toInt();
      settings = raw['settings'] as Map?;
      rawAudio = raw['audio'] as Map?;
      pkgVersion = raw['appVersion'] as String?;
      pkgBuild = (raw['appBuild'] as num?)?.toInt();
    } else if (raw is List) {
      rawSessions = raw;
      rawTopics = const [];
      rawScreenDays = const [];
      rawTodayApps = const [];
      permission = false;
      rawPerms = null;
      suggestedTrimMs = null;
      settings = null;
      rawAudio = null;
      pkgVersion = null;
      pkgBuild = null;
    } else {
      rawSessions = const [];
      rawTopics = const [];
      rawScreenDays = const [];
      rawTodayApps = const [];
      permission = false;
      rawPerms = null;
      suggestedTrimMs = null;
      settings = null;
      rawAudio = null;
      pkgVersion = null;
      pkgBuild = null;
    }

    final updatedSessions = rawSessions
        .map((r) => Session.decode(r as Map))
        .toList();
    final updatedTopics = rawTopics.map((r) => Topic.decode(r as Map)).toList();
    final updatedScreenDays = rawScreenDays
        .map((r) => ScreenDay.decode(r as Map))
        .toList();
    final updatedTodayApps = rawTodayApps
        .map((r) => AppUsage.decode(r as Map))
        .toList();

    final active = updatedSessions.where((s) => s.end == null).firstOrNull;
    final prevLive = state.live;
    Session? newlyStopped;
    if (prevLive != null && active == null) {
      newlyStopped = updatedSessions
          .where((s) => s.id == prevLive.id && s.end != null)
          .firstOrNull;
    }

    final validTopicIds = {
      for (final t in updatedTopics)
        if (!t.archived) t.id,
    };

    final nextSelectedTopic =
        state.selectedTopicId != null &&
            validTopicIds.contains(state.selectedTopicId)
        ? state.selectedTopicId
        : null;

    var nextJustSaved = state.justSaved;
    if (active != null) {
      nextJustSaved = null;
    } else if (newlyStopped != null && !newlyStopped.isBreak) {
      nextJustSaved = newlyStopped;
    } else if (nextJustSaved != null) {
      nextJustSaved = updatedSessions
          .where((s) => s.id == nextJustSaved!.id)
          .firstOrNull;
    }

    final backupMs = (settings?['lastBackupAt'] as num?)?.toInt();
    final cloudSyncMs = (settings?['lastCloudSyncAt'] as num?)?.toInt();
    final nextCloudUrl = settings?['cloudUrl'] as String? ?? state.cloudUrl;
    final nextCloudKey = settings?['cloudKey'] as String? ?? state.cloudKey;
    final nextLastCloudUid =
        settings?['lastCloudUserId'] as String? ?? state.lastCloudUserId;
    final nextProfile = UserProfileData(
      displayName:
          settings?['profileName'] as String? ?? state.profile.displayName,
      roleTitle: settings?['profileRole'] as String? ?? state.profile.roleTitle,
      dailyGoalMinutes:
          (settings?['dailyGoalMinutes'] as num?)?.toInt() ??
          state.profile.dailyGoalMinutes,
      avatarColor:
          (settings?['avatarColor'] as num?)?.toInt() ??
          state.profile.avatarColor,
    );

    state = state.copyWith(
      now: DateTime.now(),
      loaded: true,
      sessions: updatedSessions,
      topics: updatedTopics,
      screenDays: updatedScreenDays,
      todayApps: updatedTodayApps,
      hasUsagePermission: permission,
      permissions: DevicePermissions.decode(rawPerms, permission),
      profile: nextProfile,
      suggestedTrimAt: suggestedTrimMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(suggestedTrimMs),
      studyDayHour:
          (settings?['studyDayHour'] as num?)?.toInt() ?? state.studyDayHour,
      forgottenThresholdMinutes:
          (settings?['forgottenMinutes'] as num?)?.toInt() ??
          state.forgottenThresholdMinutes,
      hideWidgetNotes:
          settings?['hideWidgetNotes'] as bool? ?? state.hideWidgetNotes,
      lastBackupAt: backupMs == null
          ? state.lastBackupAt
          : DateTime.fromMillisecondsSinceEpoch(backupMs),
      cloudUrl: nextCloudUrl,
      cloudKey: nextCloudKey,
      cloudSyncScreen:
          settings?['cloudSyncScreen'] as bool? ?? state.cloudSyncScreen,
      lastCloudSyncAt: cloudSyncMs == null
          ? state.lastCloudSyncAt
          : DateTime.fromMillisecondsSinceEpoch(cloudSyncMs),
      lastCloudUserId: nextLastCloudUid,
      cloudUserEmail: CloudSyncService.instance.currentUser?.email,
      noteDraft: (prevLive != null && active == null) ? '' : state.noteDraft,
      live: active,
      kind: active?.kind ?? state.kind,
      selectedTopicId: nextSelectedTopic,
      justSaved: nextJustSaved,
      breakOffer: active != null ? null : state.breakOffer,
      audio: rawAudio == null ? state.audio : FocusAudioState.decode(rawAudio),
      appVersion: pkgVersion ?? state.appVersion,
      appBuild: pkgBuild ?? state.appBuild,
    );
    _initCloudIfConfigured(nextCloudUrl, nextCloudKey);
  }

  Future<void> _initCloudIfConfigured(
    String storedUrl,
    String storedKey,
  ) async {
    final svc = CloudSyncService.instance;
    final effUrl = svc.resolveUrl(storedUrl);
    final effKey = svc.resolveKey(storedKey);
    if (effUrl.isEmpty || effKey.isEmpty) return;
    final ok = await svc.ensureInitialized(effUrl, effKey);
    if (!ok) return;
    _authSub ??= Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final user = data.session?.user;
      final nextEmail = user?.email;
      if (nextEmail != state.cloudUserEmail) {
        state = state.copyWith(cloudUserEmail: nextEmail);
      }
      if (data.event == AuthChangeEvent.signedIn && !state.cloudBusy) {
        syncWithSupabase(quiet: true);
      }
    });
    final email = svc.currentUser?.email;
    if (email != state.cloudUserEmail) {
      state = state.copyWith(cloudUserEmail: email);
    }
    if (svc.currentUser != null && !_didInitialCloudSync) {
      _didInitialCloudSync = true;
      await syncWithSupabase(quiet: true);
    }
  }

  static const _syncMutations = {
    'stop',
    'save',
    'restoreSession',
    'updateMeta',
    'saveTopic',
    'togglePinTopic',
    'delete',
    'deleteTopic',
  };

  void _scheduleCloudSync({Duration delay = const Duration(seconds: 2)}) {
    if (state.cloudUserEmail == null || !state.hasCloudProject) return;
    _cloudSyncDebounce?.cancel();
    _cloudSyncDebounce = Timer(delay, () {
      if (state.cloudUserEmail != null && !state.cloudBusy) {
        syncWithSupabase(quiet: true);
      }
    });
  }

  Future<void> sync([
    String action = 'read',
    Map<String, dynamic>? data,
  ]) async {
    if (state.busy) {
      if (action == 'read' || action == 'syncScreenTime') {
        _refreshPending = true;
      }
      return;
    }
    Session? deletedSession;
    Topic? deletedTopic;
    final targetId = (data?['id'] as num?)?.toInt();
    if (targetId != null && action == 'delete') {
      deletedSession = state.sessions
          .where((s) => s.id == targetId)
          .firstOrNull;
    } else if (targetId != null && action == 'deleteTopic') {
      deletedTopic = state.topics.where((t) => t.id == targetId).firstOrNull;
    }

    state = state.copyWith(busy: true);
    try {
      final raw = await channel.invokeMethod<dynamic>(action, data);
      _applySnapshot(raw);
      _scheduleTick();
      if (action != 'read' &&
          action != 'syncScreenTime' &&
          action != 'setSetting') {
        HapticFeedback.selectionClick();
      }
      if (deletedSession != null) {
        unawaited(
          CloudSyncService.instance
              .deleteRemoteSession(deletedSession)
              .catchError((_) {}),
        );
      } else if (deletedTopic != null) {
        unawaited(
          CloudSyncService.instance
              .deleteRemoteTopic(deletedTopic)
              .catchError((_) {}),
        );
      }
      if (_syncMutations.contains(action)) {
        _scheduleCloudSync();
      } else if (action == 'syncScreenTime' && state.cloudSyncScreen) {
        _scheduleCloudSync(delay: const Duration(seconds: 20));
      }
    } catch (e) {
      final message = e is PlatformException ? e.message : null;
      state = state.copyWith(
        error: message ?? 'Could not load your sessions. Try again on Android.',
      );
    } finally {
      state = state.copyWith(busy: false);
      if (_refreshPending) {
        _refreshPending = false;
        sync();
      }
    }
  }

  Future<void> startFocus({Topic? overrideTopic, Kind? overrideKind}) async {
    final targetTopic = overrideTopic ?? state.selectedTopic;
    final targetKind = overrideKind ?? overrideTopic?.kind ?? state.kind;
    if (state.isTimerMode) {
      await _requestNotificationPermissionSilently();
    }
    final int? targetMs = state.isTimerMode ? state.timerMinutes * 60000 : null;
    final int? breakMs = state.isTimerMode && state.breakMinutes > 0
        ? state.breakMinutes * 60000
        : null;
    final modeName = state.isTimerMode
        ? (state.breakMinutes > 0
              ? TimerMode.pomodoro.name
              : TimerMode.countdown.name)
        : TimerMode.stopwatch.name;

    if (overrideTopic != null || overrideKind != null) {
      state = state.copyWith(
        kind: targetKind,
        selectedTopicId: overrideTopic?.id,
        tab: 0,
      );
    }
    await sync('start', {
      'kind': targetKind.name,
      'title': overrideTopic != null ? '' : state.noteDraft,
      'topicId': targetTopic?.id,
      'mode': modeName,
      'targetMs': ?targetMs,
      'breakMs': ?breakMs,
      'isBreak': false,
    });
  }

  Future<void> continueFromLast(Session last) async {
    final topic = last.topicId != null ? state.topicById[last.topicId!] : null;
    await startFocus(overrideTopic: topic, overrideKind: last.kind);
  }

  Future<void> startBreak(Duration duration) async {
    state = state.copyWith(breakOffer: null);
    await _requestNotificationPermissionSilently();
    await sync('start', {
      'kind': state.kind.name,
      'title': 'Break',
      'mode': TimerMode.countdown.name,
      'targetMs': duration.inMilliseconds,
      'isBreak': true,
    });
  }

  Future<void> pauseSession() async {
    final active = state.live;
    if (active == null || active.isPaused) return;
    await sync('pause', {'id': active.id});
  }

  Future<void> resumeSession() async {
    final active = state.live;
    if (active == null || !active.isPaused) return;
    await sync('resume', {'id': active.id});
  }

  Future<void> stopSession({DateTime? trimAt}) async {
    final active = state.live;
    if (active == null) return;
    await sync('stop', {
      'id': active.id,
      if (trimAt != null) 'trimAt': trimAt.millisecondsSinceEpoch,
    });
  }

  Future<void> discardLiveSession() async {
    final active = state.live;
    if (active == null) return;
    await sync('discard', {'id': active.id});
    state = state.copyWith(notice: 'Discarded forgotten timer.');
  }

  Future<void> deleteSessionWithUndo(Session session) async {
    if (session.end == null) return;
    state = state.copyWith(undoableSession: session);
    await sync('delete', {'id': session.id});
    state = state.copyWith(
      notice: 'Removed ${brief(session.elapsed(state.now))} session.',
    );
  }

  Future<void> undoDeleteSession() async {
    final removed = state.undoableSession;
    if (removed == null) return;
    state = state.copyWith(undoableSession: null);
    await sync('restoreSession', removed.toRestorePayload());
  }

  Future<void> togglePinTopic(Topic topic) async {
    await sync('togglePinTopic', {'id': topic.id});
  }

  Future<void> _requestNotificationPermissionSilently() async {
    try {
      await channel.invokeMethod<dynamic>('requestNotificationPermission');
    } catch (_) {}
  }

  Future<List<AppUsage>> fetchAppsRange(String fromKey, String toKey) async {
    try {
      final rows = await channel.invokeListMethod<dynamic>(
        'screenAppsForRange',
        {'fromDateKey': fromKey, 'toDateKey': toKey},
      );
      if (rows == null) return const [];
      return rows.map((r) => AppUsage.decode(r as Map)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> requestIcons(List<String> packages) async {
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'getAppIcons',
        {'packages': packages},
      );
      if (res == null || res.isEmpty) return;
      final next = Map<String, Uint8List>.from(state.appIcons);
      for (final entry in res.entries) {
        if (entry.value is Uint8List) {
          next[entry.key] = entry.value as Uint8List;
        }
      }
      state = state.copyWith(appIcons: next);
    } catch (_) {}
  }

  Future<void> openUsageSettings() async {
    try {
      await channel.invokeMethod<dynamic>('openUsageSettings');
    } catch (_) {}
  }

  Future<void> runExportAction(String method) async {
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(method);
      if (res == null || res['cancelled'] == true) return;
      if (method == 'exportJson') {
        if (res['state'] != null) _applySnapshot(res['state']);
        state = state.copyWith(
          notice:
              'Exported ${res['sessionsCount'] ?? 0} sessions to JSON backup.',
        );
      } else if (method == 'exportCsv') {
        state = state.copyWith(
          notice: 'Exported ${res['sessionsCount'] ?? 0} sessions to CSV.',
        );
      }
    } catch (e) {
      final msg = e is PlatformException ? e.message : null;
      state = state.copyWith(error: msg ?? 'Export failed.');
    }
  }

  Future<ImportPreview?> previewImportBackup() async {
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'previewImportJson',
      );
      if (res == null || res['cancelled'] == true) return null;
      return ImportPreview(
        topicsCount: (res['topicsCount'] as num?)?.toInt() ?? 0,
        newTopicsCount: (res['newTopicsCount'] as num?)?.toInt() ?? 0,
        sessionsCount: (res['sessionsCount'] as num?)?.toInt() ?? 0,
        newSessionsCount: (res['newSessionsCount'] as num?)?.toInt() ?? 0,
        skippedSessionsCount:
            (res['skippedSessionsCount'] as num?)?.toInt() ?? 0,
        screenDaysCount: (res['screenDaysCount'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      final msg = e is PlatformException ? e.message : null;
      state = state.copyWith(error: msg ?? 'Could not read backup file.');
      return null;
    }
  }

  Future<void> confirmImportBackup() async {
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'confirmImportJson',
      );
      if (res == null || res['cancelled'] == true) return;
      if (res['state'] != null) _applySnapshot(res['state']);
      final imported = res['importedSessions'] ?? 0;
      final importedTopics = res['importedTopics'] ?? 0;
      final skipped = res['skippedSessions'] ?? 0;
      state = state.copyWith(
        notice:
            'Restored $imported sessions, $importedTopics topics'
            '${skipped > 0 ? ' ($skipped overlapping skipped)' : ''}.',
      );
    } catch (e) {
      final msg = e is PlatformException ? e.message : null;
      state = state.copyWith(error: msg ?? 'Restore failed.');
    }
  }

  Future<void> playAudio([String? trackId]) async {
    final targetId = trackId ?? state.audio.trackId;
    try {
      final res = await channel.invokeMapMethod<String, dynamic>('audioPlay', {
        'trackId': targetId,
        'volume': state.audio.volume,
      });
      if (res != null) {
        state = state.copyWith(audio: FocusAudioState.decode(res));
      } else {
        state = state.copyWith(
          audio: state.audio.copyWith(trackId: targetId, isPlaying: true),
        );
      }
      HapticFeedback.selectionClick();
    } catch (_) {
      state = state.copyWith(
        audio: state.audio.copyWith(trackId: targetId, isPlaying: true),
      );
    }
  }

  Future<void> pauseAudio() async {
    try {
      final res = await channel.invokeMapMethod<String, dynamic>('audioPause');
      if (res != null) {
        state = state.copyWith(audio: FocusAudioState.decode(res));
      } else {
        state = state.copyWith(audio: state.audio.copyWith(isPlaying: false));
      }
      HapticFeedback.selectionClick();
    } catch (_) {
      state = state.copyWith(audio: state.audio.copyWith(isPlaying: false));
    }
  }

  Future<void> toggleAudio() =>
      state.audio.isPlaying ? pauseAudio() : playAudio();

  Future<void> setAudioVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    state = state.copyWith(audio: state.audio.copyWith(volume: clamped));
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'audioVolume',
        {'volume': clamped},
      );
      if (res != null) {
        state = state.copyWith(audio: FocusAudioState.decode(res));
      }
    } catch (_) {}
  }

  Future<void> setAudioSyncWithTimer(bool enabled) async {
    state = state.copyWith(audio: state.audio.copyWith(syncWithTimer: enabled));
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'audioSyncTimer',
        {'enabled': enabled},
      );
      if (res != null) {
        state = state.copyWith(audio: FocusAudioState.decode(res));
      }
    } catch (_) {}
  }

  Future<bool> saveCloudConfig(String url, String key) async {
    final cleanUrl = url.trim();
    final cleanKey = key.trim();
    state = state.copyWith(cloudBusy: true);
    try {
      final ok = await CloudSyncService.instance.ensureInitialized(
        cleanUrl,
        cleanKey,
      );
      if (!ok) {
        state = state.copyWith(
          cloudBusy: false,
          error: 'Enter a valid Supabase Project URL and Publishable key.',
        );
        return false;
      }
      await sync('setSetting', {'key': 'supabase_url', 'value': cleanUrl});
      await sync('setSetting', {'key': 'supabase_key', 'value': cleanKey});
      state = state.copyWith(
        cloudUrl: cleanUrl,
        cloudKey: cleanKey,
        cloudUserEmail: CloudSyncService.instance.currentUser?.email,
        cloudBusy: false,
        notice: 'Supabase project connected.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        cloudBusy: false,
        error: 'Could not connect to Supabase.',
      );
      return false;
    }
  }

  Future<void> setCloudSyncScreen(bool enabled) async {
    state = state.copyWith(cloudSyncScreen: enabled);
    await sync('setSetting', {
      'key': 'cloud_sync_screen',
      'value': enabled ? '1' : '0',
    });
  }

  Future<({bool ok, String? error, String? info})> signInCloudPassword(
    String email,
    String password,
  ) async {
    if (email.trim().isEmpty || password.isEmpty) {
      const msg = 'Enter your email and password.';
      state = state.copyWith(error: msg);
      return (ok: false, error: msg, info: null);
    }
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      await CloudSyncService.instance.signInWithPassword(email, password);
      state = state.copyWith(
        cloudBusy: false,
        cloudUserEmail: CloudSyncService.instance.currentUser?.email,
        notice: 'Welcome back to Still.',
      );
      await syncWithSupabase(quiet: true);
      return (ok: true, error: null, info: null);
    } on AuthException catch (e) {
      state = state.copyWith(cloudBusy: false, error: e.message);
      return (ok: false, error: e.message, info: null);
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '');
      state = state.copyWith(cloudBusy: false, error: msg);
      return (ok: false, error: msg, info: null);
    }
  }

  Future<({bool ok, String? error, String? info})> signUpCloudPassword(
    String email,
    String password, {
    String displayName = '',
    String roleTitle = '',
    int? dailyGoalMinutes,
  }) async {
    if (email.trim().isEmpty || password.length < 6) {
      const msg = 'Enter a valid email and a password of 6+ characters.';
      state = state.copyWith(error: msg);
      return (ok: false, error: msg, info: null);
    }
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      final res = await CloudSyncService.instance.signUpWithPassword(
        email,
        password,
        displayName: displayName,
      );
      if (displayName.trim().isNotEmpty ||
          roleTitle.trim().isNotEmpty ||
          dailyGoalMinutes != null) {
        await saveProfileLocally(
          UserProfileData(
            displayName: displayName.trim().isNotEmpty
                ? displayName.trim()
                : state.profile.displayName,
            roleTitle: roleTitle.trim().isNotEmpty
                ? roleTitle.trim()
                : state.profile.roleTitle,
            dailyGoalMinutes:
                dailyGoalMinutes ?? state.profile.dailyGoalMinutes,
            avatarColor: state.profile.avatarColor,
          ),
          pushRemote: false,
        );
      }
      final userEmail = res.session?.user.email;
      final confirmNote =
          'Account created! Check ${email.trim()} to confirm your email, then sign in.';
      state = state.copyWith(
        cloudBusy: false,
        cloudUserEmail: userEmail,
        notice: userEmail != null
            ? 'Account created and signed in.'
            : confirmNote,
      );
      if (userEmail != null) {
        await syncWithSupabase(quiet: true);
      }
      return (
        ok: true,
        error: null,
        info: userEmail == null ? confirmNote : null,
      );
    } on AuthException catch (e) {
      state = state.copyWith(cloudBusy: false, error: e.message);
      return (ok: false, error: e.message, info: null);
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '');
      state = state.copyWith(cloudBusy: false, error: msg);
      return (ok: false, error: msg, info: null);
    }
  }

  Future<({bool ok, String? error, String? info})> sendCloudMagicLink(
    String email,
  ) async {
    if (email.trim().isEmpty) {
      const msg = 'Enter your email first.';
      state = state.copyWith(error: msg);
      return (ok: false, error: msg, info: null);
    }
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      await CloudSyncService.instance.sendMagicLink(email);
      const info = 'Check your email for the sign-in link or 6-digit code.';
      state = state.copyWith(cloudBusy: false, notice: info);
      return (ok: true, error: null, info: info);
    } on AuthException catch (e) {
      state = state.copyWith(cloudBusy: false, error: e.message);
      return (ok: false, error: e.message, info: null);
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '');
      state = state.copyWith(cloudBusy: false, error: msg);
      return (ok: false, error: msg, info: null);
    }
  }

  Future<({bool ok, String? error, String? info})> resendConfirmationEmail(
    String email,
  ) async {
    if (email.trim().isEmpty) {
      const msg = 'Enter your email address first.';
      return (ok: false, error: msg, info: null);
    }
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      await CloudSyncService.instance.resendConfirmation(email);
      final info = 'Confirmation email re-sent to ${email.trim()}.';
      state = state.copyWith(cloudBusy: false, notice: info);
      return (ok: true, error: null, info: info);
    } on AuthException catch (e) {
      state = state.copyWith(cloudBusy: false, error: e.message);
      return (ok: false, error: e.message, info: null);
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '');
      state = state.copyWith(cloudBusy: false, error: msg);
      return (ok: false, error: msg, info: null);
    }
  }

  Future<({bool ok, String? error, String? info})> verifyEmailOtp(
    String email,
    String code, {
    bool isSignup = true,
  }) async {
    final cleanCode = code.trim();
    if (email.trim().isEmpty || cleanCode.length < 6) {
      const msg = 'Enter the 6-digit verification code from your email.';
      return (ok: false, error: msg, info: null);
    }
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      final res = await CloudSyncService.instance.verifyEmailOtp(
        email,
        cleanCode,
        isSignup: isSignup,
      );
      final userEmail =
          res.session?.user.email ??
          CloudSyncService.instance.currentUser?.email;
      state = state.copyWith(
        cloudBusy: false,
        cloudUserEmail: userEmail,
        notice: 'Email verified! Welcome to Still.',
      );
      if (userEmail != null) {
        await syncWithSupabase(quiet: true);
      }
      return (ok: true, error: null, info: null);
    } on AuthException catch (e) {
      state = state.copyWith(cloudBusy: false, error: e.message);
      return (ok: false, error: e.message, info: null);
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '');
      state = state.copyWith(cloudBusy: false, error: msg);
      return (ok: false, error: msg, info: null);
    }
  }

  Future<void> signOutCloud() async {
    state = state.copyWith(cloudBusy: true);
    try {
      await CloudSyncService.instance.signOut();
      state = state.copyWith(
        cloudBusy: false,
        cloudUserEmail: null,
        notice: 'Signed out of Supabase.',
      );
    } catch (_) {
      state = state.copyWith(cloudBusy: false, cloudUserEmail: null);
    }
  }

  Future<void> syncWithSupabase({bool quiet = false}) async {
    if (state.cloudBusy) return;
    state = state.copyWith(cloudBusy: true);
    try {
      await _ensureCloudReady();
      final result = await CloudSyncService.instance.pushAndFetchMergeJson(
        topics: state.topics,
        sessions: state.sessions,
        screenDays: state.screenDays,
        syncScreenTime: state.cloudSyncScreen,
        localProfile: state.profile,
      );
      final res = await channel.invokeMapMethod<String, dynamic>(
        'mergeCloudJson',
        {'json': result.mergeJson, 'cloudUserId': result.userId},
      );
      if (res != null && res['state'] != null) {
        _applySnapshot(res['state']);
      }
      final rp = result.remoteProfile;
      if (rp != null &&
          (state.profile.displayName.isEmpty ||
              rp.displayName.isNotEmpty ||
              rp.roleTitle.isNotEmpty)) {
        await saveProfileLocally(rp, pushRemote: false);
      }
      final imported = res?['importedSessions'] ?? 0;
      state = state.copyWith(
        cloudBusy: false,
        notice: quiet && imported == 0
            ? state.notice
            : (imported > 0
                  ? 'Synced with Supabase ($imported new sessions pulled).'
                  : 'Synced cleanly with Supabase.'),
      );
    } on PostgrestException catch (e) {
      state = state.copyWith(
        cloudBusy: false,
        error: quiet ? state.error : e.message,
      );
    } on AuthException catch (e) {
      state = state.copyWith(
        cloudBusy: false,
        error: quiet ? state.error : e.message,
      );
    } catch (e) {
      state = state.copyWith(
        cloudBusy: false,
        error: quiet
            ? state.error
            : e.toString().replaceFirst('Bad state: ', ''),
      );
    }
  }

  Future<void> saveProfileLocally(
    UserProfileData next, {
    bool pushRemote = true,
  }) async {
    state = state.copyWith(profile: next);
    await sync('setSetting', {
      'key': 'profile_name',
      'value': next.displayName.trim(),
    });
    await sync('setSetting', {
      'key': 'profile_role',
      'value': next.roleTitle.trim(),
    });
    await sync('setSetting', {
      'key': 'daily_goal_minutes',
      'value': '${next.dailyGoalMinutes}',
    });
    await sync('setSetting', {
      'key': 'avatar_color',
      'value': '${next.avatarColor}',
    });
    if (pushRemote && CloudSyncService.instance.currentUser != null) {
      try {
        await CloudSyncService.instance.saveRemoteProfile(next);
      } catch (_) {}
    }
  }

  Future<void> switchAccountAndResetLocal({bool includeScreen = false}) async {
    state = state.copyWith(cloudBusy: true);
    try {
      await CloudSyncService.instance.signOut();
      final raw = await channel.invokeMethod<dynamic>('resetLocalUserData', {
        'includeScreen': includeScreen,
      });
      if (raw != null) _applySnapshot(raw);
      state = state.copyWith(
        cloudBusy: false,
        cloudUserEmail: null,
        lastCloudUserId: '',
        lastCloudSyncAt: null,
        notice: 'Switched account — ready for new user sign in.',
      );
    } catch (e) {
      state = state.copyWith(
        cloudBusy: false,
        error: 'Could not switch account.',
      );
    }
  }

  Future<void> openNotificationSettings() async {
    try {
      await channel.invokeMethod<dynamic>('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> openAppInfoSettings() async {
    try {
      await channel.invokeMethod<dynamic>('openAppInfoSettings');
    } catch (_) {}
  }

  Future<void> openExactAlarmSettings() async {
    try {
      await channel.invokeMethod<dynamic>('openExactAlarmSettings');
    } catch (_) {}
  }

  Future<void> checkForUpdates({bool quiet = false}) async {
    if (state.checkingUpdate) return;
    state = state.copyWith(checkingUpdate: true);
    try {
      final info = await AppUpdateService.checkForUpdate(
        currentVersion: state.appVersion,
        currentBuild: state.appBuild,
      );
      state = state.copyWith(
        checkingUpdate: false,
        updateInfo: info,
        notice: quiet && !info.isUpdateAvailable
            ? state.notice
            : (info.isUpdateAvailable
                  ? 'New CI/CD build v${info.latestVersion} (Build ${info.latestBuild}) available!'
                  : 'Still v${info.currentVersion} (Build ${info.currentBuild}) is up to date.'),
      );
    } catch (e) {
      state = state.copyWith(
        checkingUpdate: false,
        error: quiet
            ? state.error
            : 'Could not check GitHub Releases (${e.toString().replaceFirst('Bad state: ', '')}).',
      );
    }
  }

  Future<void> downloadAndInstallUpdate() async {
    final info = state.updateInfo;
    if (info == null || !info.downloadUrl.endsWith('.apk')) {
      if (info != null) await AppUpdateService.openUrl(info.downloadUrl);
      return;
    }
    if (state.updateDownloadProgress != null) return;
    state = state.copyWith(updateDownloadProgress: 0.0);
    try {
      final res = await channel.invokeMapMethod<String, dynamic>(
        'installUpdateApk',
        {'url': info.downloadUrl},
      );
      state = state.copyWith(updateDownloadProgress: null);
      if (res != null && res['needsPermission'] == true) {
        state = state.copyWith(
          notice:
              'Allow "Install unknown apps" for Still, then tap Download & install again.',
        );
      }
    } on MissingPluginException {
      state = state.copyWith(updateDownloadProgress: null);
      await AppUpdateService.openUrl(info.downloadUrl);
    } on PlatformException catch (e) {
      state = state.copyWith(
        updateDownloadProgress: null,
        error: e.message ?? 'Could not download update APK.',
      );
    } catch (_) {
      state = state.copyWith(
        updateDownloadProgress: null,
        error: 'Update download failed.',
      );
    }
  }

  Future<void> _ensureCloudReady() async {
    final ok = await CloudSyncService.instance.ensureInitialized(
      state.effectiveCloudUrl,
      state.effectiveCloudKey,
    );
    if (!ok) {
      throw StateError(
        'Cloud sync is not configured in this build yet. Add your project key under Backup & sync.',
      );
    }
  }
}
