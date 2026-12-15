import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/app_updater.dart';
import '../../core/data/cloud_sync.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';
import '../timer/focus_sounds_sheet.dart';
import '../topics/cloud_sync_sheet.dart';
import 'auth_page.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  Future<void> _editProfileSheet(
    BuildContext context,
    WidgetRef ref,
    UserProfileData current,
  ) async {
    final edited = await showModalBottomSheet<UserProfileData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditProfileSheet(initial: current),
    );
    if (edited == null) return;
    await ref.read(stillControllerProvider.notifier).saveProfileLocally(edited);
  }

  Future<void> _pickDailyGoal(
    BuildContext context,
    WidgetRef ref,
    UserProfileData profile,
  ) async {
    var goalMins = profile.dailyGoalMinutes;
    const presets = [60, 90, 120, 180, 240, 360];
    final nextMins = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            22,
            22,
            22,
            24 + MediaQuery.paddingOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Daily focus goal',
                      style: TextStyle(
                        fontFamily: displayFont,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    brief(Duration(minutes: goalMins)),
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: blue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Slider(
                value: goalMins.toDouble().clamp(30, 480),
                min: 30,
                max: 480,
                divisions: 30,
                onChanged: (v) =>
                    setModalState(() => goalMins = (v / 15).round() * 15),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in presets)
                    ChoiceChip(
                      label: Text(brief(Duration(minutes: m))),
                      selected: goalMins == m,
                      onSelected: (_) => setModalState(() => goalMins = m),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, goalMins),
                child: const Text('Save daily goal'),
              ),
            ],
          ),
        ),
      ),
    );
    if (nextMins == null) return;
    await ref
        .read(stillControllerProvider.notifier)
        .saveProfileLocally(
          UserProfileData(
            displayName: profile.displayName,
            roleTitle: profile.roleTitle,
            dailyGoalMinutes: nextMins,
            avatarColor: profile.avatarColor,
          ),
        );
  }

  void _openFocusSounds(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FocusSoundsSheet(),
    );
  }

  void _openBackupSync(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CloudSyncSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stillControllerProvider);
    final profile = state.profile;
    final avatarColor = Color(profile.avatarColor);
    final signedInEmail = state.cloudUserEmail;
    final studyToday = studyDateOf(state.now, state.studyDayHour);
    final todayFocus = Day(
      studyToday,
      state.sessions,
      state.now,
      boundaryHour: state.studyDayHour,
    ).total;
    final lifetimeFocus = state.sessions
        .where((s) => !s.isBreak)
        .fold(Duration.zero, (sum, s) => sum + s.elapsed(state.now));
    final totalSessions = state.sessions.where((s) => !s.isBreak).length;
    final totalTopics = state.topics.where((t) => !t.archived).length;

    final goalDur = Duration(minutes: profile.dailyGoalMinutes);
    final progress = goalDur.inSeconds > 0
        ? (todayFocus.inSeconds / goalDur.inSeconds).clamp(0.0, 1.0)
        : 0.0;
    final pct = (progress * 100).round();
    final remaining = goalDur - todayFocus;

    final displayTitle = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : (signedInEmail != null
              ? signedInEmail.split('@').first
              : 'Sign in to Still');
    final deviceStatus = profile.roleTitle.trim().isNotEmpty
        ? profile.roleTitle.trim()
        : (signedInEmail != null
              ? 'Synced · $signedInEmail'
              : 'Sync sessions & profile via Supabase');

    final todayFocusLabel = todayFocus.inHours == 0
        ? '${todayFocus.inMinutes} min'
        : brief(todayFocus);
    final goalShort = goalDur.inMinutes % 60 == 0
        ? '${goalDur.inHours}h'
        : brief(goalDur);
    final goalWord = goalDur.inMinutes % 60 == 0
        ? '${goalDur.inHours} ${goalDur.inHours == 1 ? 'hour' : 'hours'}'
        : brief(goalDur);

    final soundLabel = state.audio.isPlaying
        ? state.audio.track.title
        : state.audio.track.title.split(' ').last;

    return Scaffold(
      backgroundColor: paper,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SizedBox(
                      height: 255 + MediaQuery.paddingOf(context).top,
                      width: double.infinity,
                      child: CustomPaint(painter: _ProfileHorizonPainter()),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                GlassPressable(
                                  onTap: () => Navigator.pop(context),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: .78,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: .9,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.chevron_left_rounded,
                                      size: 24,
                                      color: ink,
                                    ),
                                  ),
                                ),
                                const Expanded(
                                  child: Center(
                                    child: Text(
                                      'Profile',
                                      style: TextStyle(
                                        fontFamily: displayFont,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                ),
                                GlassPressable(
                                  onTap: () =>
                                      _editProfileSheet(context, ref, profile),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: .82,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: .95,
                                        ),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.edit_outlined,
                                          size: 15,
                                          color: ink,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'Edit',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x1C0F1E3A),
                                        blurRadius: 16,
                                        offset: Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: avatarColor.withValues(alpha: .16),
                                    ),
                                    child: Center(
                                      child: Text(
                                        profile.initials(signedInEmail),
                                        style: TextStyle(
                                          fontFamily: displayFont,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w700,
                                          color: avatarColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: displayFont,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.6,
                                          color: ink,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Icon(
                                            signedInEmail != null
                                                ? Icons.cloud_done_outlined
                                                : Icons.smartphone_rounded,
                                            size: 14,
                                            color: ink.withValues(alpha: .68),
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              deviceStatus,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: ink.withValues(
                                                  alpha: .74,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Transform.translate(
                  offset: const Offset(0, -34),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .94),
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(color: Colors.white),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x120F1E3A),
                                    blurRadius: 26,
                                    offset: Offset(0, 10),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                20,
                                18,
                                18,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () =>
                                        _pickDailyGoal(context, ref, profile),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 82,
                                          height: 82,
                                          child: CustomPaint(
                                            painter: _GoalRingPainter(
                                              progress: progress,
                                              color: blue,
                                            ),
                                            child: Center(
                                              child: Text(
                                                '$pct%',
                                                style: const TextStyle(
                                                  fontFamily: displayFont,
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w700,
                                                  color: ink,
                                                  fontFeatures: [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 18),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                "Today's focus",
                                                style: TextStyle(
                                                  color: muted,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.baseline,
                                                textBaseline:
                                                    TextBaseline.alphabetic,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      todayFocusLabel,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontFamily: displayFont,
                                                        fontSize: 27,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: -0.7,
                                                        color: ink,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '/ $goalShort',
                                                    style: const TextStyle(
                                                      color: muted,
                                                      fontSize: 17,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                remaining <= Duration.zero
                                                    ? 'Daily goal reached!'
                                                    : '${brief(remaining)} left',
                                                style: TextStyle(
                                                  color:
                                                      remaining <= Duration.zero
                                                      ? emerald
                                                      : muted,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Divider(
                                    height: 1,
                                    color: muted.withValues(alpha: .16),
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'All time',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      _AllTimeMetric(
                                        value: brief(lifetimeFocus),
                                        label: 'Total focus',
                                      ),
                                      Container(
                                        width: 1,
                                        height: 30,
                                        color: muted.withValues(alpha: .16),
                                      ),
                                      _AllTimeMetric(
                                        value: '$totalSessions',
                                        label: 'Sessions',
                                      ),
                                      Container(
                                        width: 1,
                                        height: 30,
                                        color: muted.withValues(alpha: .16),
                                      ),
                                      _AllTimeMetric(
                                        value: '$totalTopics',
                                        label: 'Topics',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Padding(
                              padding: EdgeInsets.only(left: 4, bottom: 10),
                              child: Text(
                                'Preferences',
                                style: TextStyle(
                                  fontFamily: displayFont,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                            ),
                            Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  _GroupedRow(
                                    icon: Icons.track_changes_rounded,
                                    title: 'Daily goal',
                                    trailingText: goalWord,
                                    onTap: () =>
                                        _pickDailyGoal(context, ref, profile),
                                  ),
                                  _RowDivider(),
                                  _GroupedRow(
                                    icon: Icons.graphic_eq_rounded,
                                    title: 'Focus sounds',
                                    trailingText: soundLabel,
                                    onTap: () => _openFocusSounds(context),
                                  ),
                                  _RowDivider(),
                                  _GroupedRow(
                                    icon: Icons.tune_rounded,
                                    title: 'Settings & permissions',
                                    trailingText:
                                        '${state.permissions.grantedCount}/3',
                                    onTap: () {
                                      Navigator.pop(context);
                                      onOpenSettings?.call();
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            const Padding(
                              padding: EdgeInsets.only(left: 4, bottom: 10),
                              child: Text(
                                'Your data',
                                style: TextStyle(
                                  fontFamily: displayFont,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                            ),
                            Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  _GroupedRow(
                                    icon: signedInEmail != null
                                        ? Icons.verified_user_outlined
                                        : Icons.login_rounded,
                                    title: signedInEmail != null
                                        ? 'Account'
                                        : 'Sign in or create account',
                                    subtitle:
                                        signedInEmail ??
                                        'Sync across devices & protect your data',
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => const AuthPage(
                                            allowOfflineContinue: false,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  _RowDivider(),
                                  _GroupedRow(
                                    icon: Icons.cloud_outlined,
                                    title: 'Backup & sync',
                                    subtitle: signedInEmail != null
                                        ? 'Synced · $signedInEmail'
                                        : 'Saved on this device only',
                                    onTap: () => _openBackupSync(context),
                                  ),
                                  _RowDivider(),
                                  _GroupedRow(
                                    icon: Icons.system_update_alt_rounded,
                                    title: 'App version & CI/CD updates',
                                    subtitle:
                                        state.updateInfo != null &&
                                            state.updateInfo!.isUpdateAvailable
                                        ? 'Update v${state.updateInfo!.latestVersion} available!'
                                        : 'v${AppUpdateService.currentVersion} (${AppUpdateService.currentBuild}) · GitHub releases',
                                    onTap: () {
                                      Navigator.pop(context);
                                      onOpenSettings?.call();
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllTimeMetric extends StatelessWidget {
  const _AllTimeMetric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontFamily: displayFont,
            fontSize: 18.5,
            fontWeight: FontWeight.w700,
            color: ink,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: muted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _GroupedRow extends StatelessWidget {
  const _GroupedRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: blue),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: muted),
                  ),
                ],
              ],
            ),
          ),
          if (trailingText != null) ...[
            Text(
              trailingText!,
              style: const TextStyle(
                color: muted,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.chevron_right_rounded, color: muted, size: 21),
        ],
      ),
    ),
  );
}

class _RowDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 54, right: 16),
    child: Divider(height: 1, color: muted.withValues(alpha: .14)),
  );
}

class _GoalRingPainter extends CustomPainter {
  const _GoalRingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: .16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_GoalRingPainter old) =>
      old.progress != progress || old.color != color;
}

class _ProfileHorizonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffb8dcff), Color(0xffdceeff), Color(0xfff4f8ff)],
          stops: [0.0, 0.56, 1.0],
        ).createShader(rect),
    );

    final sunCenter = Offset(w * .83, h * .52);
    canvas.drawCircle(
      sunCenter,
      w * .14,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x66fff6dc), Color(0x00fff6dc)],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: w * .14)),
    );
    canvas.drawCircle(
      sunCenter,
      w * .065,
      Paint()..color = const Color(0xf5fff6dc),
    );

    // Distant blue mountains mirroring the Horizon signature motif
    final palette = const [0xffb7d7f4, 0xff8ab9e2, 0xff5a91c6];
    for (var i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, h * .82);
      for (int x = 0; x <= w.ceil(); x += 2) {
        final q = x / w;
        final y =
            .58 +
            i * .065 +
            .048 * math.sin(6.5 * q + i * 2.1) +
            .022 * math.sin(13 * q + i);
        p.lineTo(x.toDouble(), h * y);
      }
      p.lineTo(w, h * .82);
      p.close();
      canvas.drawPath(p, Paint()..color = Color(palette[i]));
    }

    // Soft lake surface fading smoothly into page background
    final lakeRect = Rect.fromLTWH(0, h * .76, w, h * .24);
    canvas.drawRect(
      lakeRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff9dc6ea), Color(0xffeaf2fd), paper],
          stops: [0.0, 0.55, 1.0],
        ).createShader(lakeRect),
    );
  }

  @override
  bool shouldRepaint(covariant _ProfileHorizonPainter oldDelegate) => false;
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.initial});
  final UserProfileData initial;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _roleCtrl;
  late int _goalMins;
  late int _color;

  static const _swatches = [
    0xFF2C7BE5,
    0xFFF06449,
    0xFF1F9D6E,
    0xFF6B5CE7,
    0xFFD97706,
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial.displayName);
    _roleCtrl = TextEditingController(text: widget.initial.roleTitle);
    _goalMins = widget.initial.dailyGoalMinutes;
    _color = widget.initial.avatarColor;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _roleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        22,
        22,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Edit profile',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            maxLength: 40,
            decoration: InputDecoration(
              filled: true,
              fillColor: paper,
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              labelText: 'Your name',
              hintText: 'e.g. Koushik',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _roleCtrl,
            maxLength: 50,
            decoration: InputDecoration(
              filled: true,
              fillColor: paper,
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              labelText: 'Focus role / headline',
              hintText: 'e.g. Computer Science · Building Still',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daily focus target',
                  style: TextStyle(
                    color: muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                brief(Duration(minutes: _goalMins)),
                style: const TextStyle(
                  fontFamily: displayFont,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Slider(
            value: _goalMins.toDouble().clamp(30, 480),
            min: 30,
            max: 480,
            divisions: 30,
            onChanged: (v) => setState(() => _goalMins = (v / 15).round() * 15),
          ),
          const SizedBox(height: 8),
          const Text(
            'Profile accent',
            style: TextStyle(
              color: muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final hex in _swatches) ...[
                GestureDetector(
                  onTap: () => setState(() => _color = hex),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(hex),
                      shape: BoxShape.circle,
                      border: _color == hex
                          ? Border.all(color: ink, width: 3)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              UserProfileData(
                displayName: _nameCtrl.text.trim(),
                roleTitle: _roleCtrl.text.trim(),
                dailyGoalMinutes: _goalMins,
                avatarColor: _color,
              ),
            ),
            child: const Text('Save profile'),
          ),
        ],
      ),
    ),
  );
}
