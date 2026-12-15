import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import '../models/session.dart';

class UserProfileData {
  const UserProfileData({
    this.displayName = '',
    this.roleTitle = '',
    this.dailyGoalMinutes = 120,
    this.avatarColor = 0xFF2C7BE5,
  });

  final String displayName;
  final String roleTitle;
  final int dailyGoalMinutes;
  final int avatarColor;

  String initials([String? email]) {
    final source = displayName.trim().isNotEmpty
        ? displayName.trim()
        : (email?.split('@').first ?? 'S');
    final parts = source
        .split(RegExp(r'[\s._-]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'S';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  factory UserProfileData.fromCloud(Map<String, dynamic> row) =>
      UserProfileData(
        displayName: (row['display_name'] as String?) ?? '',
        roleTitle: (row['role_title'] as String?) ?? '',
        dailyGoalMinutes: ((row['daily_goal_minutes'] as num?)?.toInt() ?? 120)
            .clamp(15, 720),
        avatarColor: (row['avatar_color'] as num?)?.toInt() ?? 0xFF2C7BE5,
      );
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.mergeJson,
    required this.userId,
    this.remoteProfile,
  });

  final String mergeJson;
  final String userId;
  final UserProfileData? remoteProfile;
}

class CloudSyncService {
  CloudSyncService._();
  static final CloudSyncService instance = CloudSyncService._();

  static const defaultProjectUrl = 'https://cctxwodupxnibaymwrid.supabase.co';
  static const compiledUrl = String.fromEnvironment('SUPABASE_URL');
  static const compiledKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const redirectUrl = 'io.supabase.stilltime://login-callback';

  bool _initialized = false;
  String _activeUrl = '';
  String _activeKey = '';

  bool get isReady => _initialized;
  bool get hasCompiledConfig =>
      compiledUrl.trim().isNotEmpty && compiledKey.trim().isNotEmpty;

  String resolveUrl(String storedUrl) {
    if (storedUrl.trim().isNotEmpty) return storedUrl.trim();
    if (compiledUrl.trim().isNotEmpty) return compiledUrl.trim();
    return defaultProjectUrl;
  }

  String resolveKey(String storedKey) =>
      storedKey.trim().isNotEmpty ? storedKey.trim() : compiledKey.trim();

  User? get currentUser =>
      _initialized ? Supabase.instance.client.auth.currentUser : null;

  static Future<void> tryInitCompiled() async {
    if (compiledUrl.trim().isEmpty || compiledKey.trim().isEmpty) return;
    await instance.ensureInitialized(compiledUrl, compiledKey);
  }

  Future<bool> ensureInitialized(String url, String publishableKey) async {
    final cleanUrl = url.trim();
    final cleanKey = publishableKey.trim();
    if (cleanUrl.isEmpty || cleanKey.isEmpty) return false;
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;

    if (_initialized && _activeUrl == cleanUrl && _activeKey == cleanKey) {
      return true;
    }

    try {
      if (_initialized) {
        await Supabase.instance.dispose();
        _initialized = false;
      }
      await Supabase.initialize(
        url: cleanUrl,
        publishableKey: cleanKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
        debug: kDebugMode,
      );
      _initialized = true;
      _activeUrl = cleanUrl;
      _activeKey = cleanKey;
      return true;
    } catch (_) {
      _initialized = false;
      return false;
    }
  }

  Future<void> signInWithPassword(String email, String password) async {
    if (!_initialized) throw StateError('Connect Supabase project first.');
    await Supabase.instance.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithPassword(
    String email,
    String password, {
    String displayName = '',
  }) async {
    if (!_initialized) throw StateError('Cloud service unavailable.');
    return Supabase.instance.client.auth.signUp(
      email: email.trim(),
      password: password,
      data: displayName.trim().isNotEmpty
          ? {'display_name': displayName.trim()}
          : null,
      emailRedirectTo: redirectUrl,
    );
  }

  Future<void> sendMagicLink(String email) async {
    if (!_initialized) throw StateError('Connect Supabase project first.');
    await Supabase.instance.client.auth.signInWithOtp(
      email: email.trim(),
      emailRedirectTo: redirectUrl,
    );
  }

  Future<void> resendConfirmation(String email) async {
    if (!_initialized) throw StateError('Cloud service unavailable.');
    await Supabase.instance.client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
      emailRedirectTo: redirectUrl,
    );
  }

  Future<AuthResponse> verifyEmailOtp(
    String email,
    String code, {
    required bool isSignup,
  }) async {
    if (!_initialized) throw StateError('Cloud service unavailable.');
    return Supabase.instance.client.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: isSignup ? OtpType.signup : OtpType.email,
    );
  }

  Future<void> signOut() async {
    if (!_initialized) return;
    await Supabase.instance.client.auth.signOut();
  }

  Future<void> saveRemoteProfile(UserProfileData profile) async {
    if (!_initialized) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    await client.from('still_profiles').upsert({
      'user_id': user.id,
      'display_name': profile.displayName.trim(),
      'role_title': profile.roleTitle.trim(),
      'daily_goal_minutes': profile.dailyGoalMinutes.clamp(15, 720),
      'avatar_color': profile.avatarColor,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<void> deleteRemoteSession(Session session) async {
    if (!_initialized || session.end == null) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    await client
        .from('still_sessions')
        .delete()
        .eq('user_id', user.id)
        .eq('client_key', sessionClientKey(session));
  }

  Future<void> deleteRemoteTopic(Topic topic) async {
    if (!_initialized) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    await client
        .from('still_topics')
        .delete()
        .eq('user_id', user.id)
        .eq('client_key', topicClientKey(topic));
  }

  Future<CloudSyncResult> pushAndFetchMergeJson({
    required List<Topic> topics,
    required List<Session> sessions,
    required List<ScreenDay> screenDays,
    required bool syncScreenTime,
    UserProfileData? localProfile,
  }) async {
    if (!_initialized) throw StateError('Supabase is not initialized.');
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to sync with Supabase.');
    }

    if (localProfile != null &&
        (localProfile.displayName.trim().isNotEmpty ||
            localProfile.roleTitle.trim().isNotEmpty)) {
      await saveRemoteProfile(localProfile);
    }

    final topicRows = encodeTopicsRows(topics, userId: user.id);
    if (topicRows.isNotEmpty) {
      await client
          .from('still_topics')
          .upsert(topicRows, onConflict: 'user_id,client_key');
    }

    final topicById = {for (final t in topics) t.id: t};
    final sessionRows = encodeSessionsRows(
      sessions,
      topicById: topicById,
      userId: user.id,
    );
    if (sessionRows.isNotEmpty) {
      await client
          .from('still_sessions')
          .upsert(sessionRows, onConflict: 'user_id,client_key');
    }

    if (syncScreenTime) {
      final screenRows = encodeScreenDayRows(screenDays, userId: user.id);
      if (screenRows.isNotEmpty) {
        await client
            .from('still_screen_days')
            .upsert(screenRows, onConflict: 'user_id,date_key');
      }
    }

    final profileRow = await client
        .from('still_profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();

    final remoteTopics = List<Map<String, dynamic>>.from(
      await client.from('still_topics').select().eq('user_id', user.id),
    );
    final remoteSessions = List<Map<String, dynamic>>.from(
      await client
          .from('still_sessions')
          .select()
          .eq('user_id', user.id)
          .order('start_ms', ascending: false),
    );
    final remoteDays = syncScreenTime
        ? List<Map<String, dynamic>>.from(
            await client
                .from('still_screen_days')
                .select()
                .eq('user_id', user.id)
                .order('date_key', ascending: false),
          )
        : const <Map<String, dynamic>>[];

    final json = buildMergeJsonFromCloudRows(
      topics: remoteTopics,
      sessions: remoteSessions,
      screenDays: remoteDays,
    );
    return CloudSyncResult(
      mergeJson: json,
      userId: user.id,
      remoteProfile: profileRow == null
          ? null
          : UserProfileData.fromCloud(Map<String, dynamic>.from(profileRow)),
    );
  }

  static String topicClientKey(Topic t) =>
      '${t.kind.name}:${t.name.trim().toLowerCase()}';

  static String sessionClientKey(Session s) =>
      '${s.kind.name}:${s.start.millisecondsSinceEpoch}';

  static List<Map<String, dynamic>> encodeTopicsRows(
    List<Topic> topics, {
    required String userId,
  }) => [
    for (final t in topics)
      {
        'user_id': userId,
        'client_key': topicClientKey(t),
        'name': t.name.trim(),
        'kind': t.kind.name,
        'color': t.colorValue,
        'goal_minutes': t.goalMinutes,
        'archived': t.archived,
        'pinned': t.pinned,
        'created_at_ms': t.createdAt.millisecondsSinceEpoch,
      },
  ];

  static List<Map<String, dynamic>> encodeSessionsRows(
    List<Session> sessions, {
    required Map<int, Topic> topicById,
    required String userId,
  }) => [
    for (final s in sessions)
      if (s.end != null)
        {
          'user_id': userId,
          'client_key': sessionClientKey(s),
          'topic_client_key':
              s.topicId != null && topicById.containsKey(s.topicId)
              ? topicClientKey(topicById[s.topicId]!)
              : null,
          'kind': s.kind.name,
          'title': s.title.trim(),
          'next_step': s.nextStep.trim(),
          'start_ms': s.start.millisecondsSinceEpoch,
          'end_ms': s.end!.millisecondsSinceEpoch,
          'focus': s.focus?.code,
          'mode': s.mode.name,
          'target_ms': s.targetDuration?.inMilliseconds,
          'break_ms': s.breakDuration?.inMilliseconds,
          'is_break': s.isBreak,
          'is_manual': s.isManual,
          'screen_ms': s.screenDuration?.inMilliseconds,
          'unlocks': s.unlocks,
          'accumulated_ms': s.accumulatedMs,
          'segments': [
            for (final seg in s.segments)
              {
                'start': seg.start.millisecondsSinceEpoch,
                'end': seg.end?.millisecondsSinceEpoch,
              },
          ],
        },
  ];

  static List<Map<String, dynamic>> encodeScreenDayRows(
    List<ScreenDay> days, {
    required String userId,
  }) => [
    for (final d in days)
      if (d.total > Duration.zero || d.unlocks > 0)
        {
          'user_id': userId,
          'date_key': d.dateKey,
          'total_ms': d.total.inMilliseconds,
          'productive_ms': d.productive.inMilliseconds,
          'distraction_ms': d.distraction.inMilliseconds,
          'neutral_ms': d.neutral.inMilliseconds,
          'unlocks': d.unlocks,
          'longest_idle_ms': d.longestIdle.inMilliseconds,
          'hourly_ms': [
            for (var h = 0; h < 24; h++) d.hourAt(h).inMilliseconds,
          ],
        },
  ];

  static String buildMergeJsonFromCloudRows({
    required List<Map<String, dynamic>> topics,
    required List<Map<String, dynamic>> sessions,
    required List<Map<String, dynamic>> screenDays,
  }) {
    final syntheticTopicIds = <String, int>{};
    final outTopics = <Map<String, dynamic>>[];
    var nextId = 1;
    for (final t in topics) {
      final key = (t['client_key'] as String?) ?? '';
      final id = nextId++;
      if (key.isNotEmpty) syntheticTopicIds[key] = id;
      outTopics.add({
        'id': id,
        'name': t['name'],
        'kind': t['kind'],
        'color': t['color'],
        'goalMinutes': t['goal_minutes'] ?? 0,
        'archived': t['archived'] == true,
        'createdAt': t['created_at_ms'] ?? 0,
      });
    }

    final outSessions = <Map<String, dynamic>>[
      for (final s in sessions)
        {
          'kind': s['kind'],
          'title': s['title'] ?? '',
          'nextStep': s['next_step'] ?? '',
          'start': s['start_ms'],
          'end': s['end_ms'],
          'topicId': syntheticTopicIds[s['topic_client_key']],
          'focus': s['focus'],
          'screenMs': s['screen_ms'],
          'unlocks': s['unlocks'],
          'mode': s['mode'] ?? 'stopwatch',
          'targetMs': s['target_ms'],
          'breakMs': s['break_ms'],
          'isBreak': s['is_break'] == true,
          'isManual': s['is_manual'] == true,
          'accumulatedMs': s['accumulated_ms'] ?? 0,
          'segments': (s['segments'] as List?) ?? const [],
        },
    ];

    final outDays = <Map<String, dynamic>>[
      for (final d in screenDays)
        {
          'dateKey': d['date_key'],
          'totalMs': d['total_ms'] ?? 0,
          'productiveMs': d['productive_ms'] ?? 0,
          'distractionMs': d['distraction_ms'] ?? 0,
          'neutralMs': d['neutral_ms'] ?? 0,
          'unlocks': d['unlocks'] ?? 0,
          'longestIdleMs': d['longest_idle_ms'] ?? 0,
          'hourlyMs': (d['hourly_ms'] as List?) ?? const [],
          'syncedAt': d['synced_at_ms'] ?? 0,
        },
    ];

    return jsonEncode({
      'topics': outTopics,
      'sessions': outSessions,
      'screenDays': outDays,
    });
  }
}
