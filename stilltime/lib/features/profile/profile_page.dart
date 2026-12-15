import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/cloud_sync.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _passCtrl;

  bool _showProjectConfig = false;
  bool _createAccount = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(stillControllerProvider);
    _urlCtrl = TextEditingController(text: state.effectiveCloudUrl);
    _keyCtrl = TextEditingController(text: state.effectiveCloudKey);
    _emailCtrl = TextEditingController();
    _passCtrl = TextEditingController();
    _showProjectConfig = !state.hasCloudProject;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _editProfileSheet() async {
    final current = ref.read(stillControllerProvider).profile;
    final edited = await showModalBottomSheet<UserProfileData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditProfileSheet(initial: current),
    );
    if (!mounted || edited == null) return;
    await ref.read(stillControllerProvider.notifier).saveProfileLocally(edited);
  }

  Future<void> _confirmSwitchAccount() async {
    final ctrl = ref.read(stillControllerProvider.notifier);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Switch account?'),
        content: const Text(
          'Clearing local sessions keeps each user’s study and work history strictly separate on this phone. Make sure you synced first if you want to keep recent changes in the cloud.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'signout_only'),
            child: const Text('Sign out only'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'reset'),
            child: const Text('Switch & clear local'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'reset') {
      await ctrl.switchAccountAndResetLocal();
    } else {
      await ctrl.signOutCloud();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    final profile = state.profile;
    final avatarColor = Color(profile.avatarColor);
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
    final goalDur = Duration(minutes: profile.dailyGoalMinutes);
    final goalProgress = goalDur.inSeconds > 0
        ? (todayFocus.inSeconds / goalDur.inSeconds).clamp(0.0, 1.0)
        : 0.0;

    final signedInEmail = state.cloudUserEmail;
    final displayTitle = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : (signedInEmail != null
              ? signedInEmail.split('@').first
              : 'Your Still Space');
    final subtitleText = profile.roleTitle.trim().isNotEmpty
        ? profile.roleTitle.trim()
        : (signedInEmail ?? 'Offline profile · Tap Edit to personalize');

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                Row(
                  children: [
                    GlassPressable(
                      onTap: () => Navigator.pop(context),
                      child: const Glass(
                        radius: 22,
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Profile',
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _editProfileSheet,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        Color.lerp(Colors.white, avatarColor, 0.08)!,
                      ],
                    ),
                    border: Border.all(
                      color: avatarColor.withValues(alpha: .16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: avatarColor.withValues(alpha: .10),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: avatarColor.withValues(alpha: .14),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: avatarColor.withValues(alpha: .4),
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                profile.initials(signedInEmail),
                                style: TextStyle(
                                  fontFamily: displayFont,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: avatarColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: displayFont,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitleText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (signedInEmail != null
                                                ? emerald
                                                : muted)
                                            .withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    signedInEmail != null
                                        ? 'Cloud profile active'
                                        : 'Local device only',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: signedInEmail != null
                                          ? emerald
                                          : muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Daily focus target',
                              style: TextStyle(
                                color: muted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${brief(todayFocus)} / ${brief(goalDur)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: avatarColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: goalProgress,
                          minHeight: 7,
                          backgroundColor: avatarColor.withValues(alpha: .12),
                          valueColor: AlwaysStoppedAnimation(avatarColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _ProfileStat(
                      label: 'Total Focus',
                      value: brief(lifetimeFocus),
                      color: blue,
                    ),
                    const SizedBox(width: 10),
                    _ProfileStat(
                      label: 'Sessions',
                      value:
                          '${state.sessions.where((s) => !s.isBreak).length}',
                      color: emerald,
                    ),
                    const SizedBox(width: 10),
                    _ProfileStat(
                      label: 'Topics',
                      value: '${state.topics.where((t) => !t.archived).length}',
                      color: coral,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: panel,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            signedInEmail != null
                                ? Icons.cloud_done_rounded
                                : Icons.cloud_queue_rounded,
                            color: signedInEmail != null ? emerald : blue,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Multi-user & Supabase Sync',
                                  style: TextStyle(
                                    fontFamily: displayFont,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  signedInEmail ??
                                      (state.hasCloudProject
                                          ? 'Sign in or create an account to sync'
                                          : 'Add your Supabase publishable key to enable sync'),
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(
                              () => _showProjectConfig = !_showProjectConfig,
                            ),
                            child: Text(
                              _showProjectConfig ? 'Hide' : 'Project',
                            ),
                          ),
                        ],
                      ),
                      if (state.lastCloudSyncAt != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Last synced: ${dayHeading(midnight(state.lastCloudSyncAt!), state.now)} at ${timeLabel(state.lastCloudSyncAt!)}',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                      if (_showProjectConfig) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: paper,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            labelText: 'Supabase Project URL',
                            hintText: CloudSyncService.defaultProjectUrl,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _keyCtrl,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: paper,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            labelText: 'Publishable key (sb_publishable_...)',
                            hintText: 'sb_publishable_...',
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonal(
                          onPressed: state.cloudBusy
                              ? null
                              : () async {
                                  final ok = await ctrl.saveCloudConfig(
                                    _urlCtrl.text,
                                    _keyCtrl.text,
                                  );
                                  if (ok && mounted) {
                                    setState(() => _showProjectConfig = false);
                                  }
                                },
                          child: Text(
                            state.cloudBusy
                                ? 'Connecting...'
                                : 'Save Supabase project',
                          ),
                        ),
                      ],
                      if (state.hasCloudProject && signedInEmail == null) ...[
                        const SizedBox(height: 14),
                        Switcher(
                          const ['Sign in', 'Create account'],
                          _createAccount ? 1 : 0,
                          (i) => setState(() => _createAccount = i == 1),
                          height: 38,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: paper,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            labelText: 'Email',
                            hintText: 'you@example.com',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _passCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: paper,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            labelText: 'Password',
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: state.cloudBusy
                              ? null
                              : () => _createAccount
                                    ? ctrl.signUpCloudPassword(
                                        _emailCtrl.text,
                                        _passCtrl.text,
                                      )
                                    : ctrl.signInCloudPassword(
                                        _emailCtrl.text,
                                        _passCtrl.text,
                                      ),
                          child: Text(
                            state.cloudBusy
                                ? 'Please wait...'
                                : _createAccount
                                ? 'Create account'
                                : 'Sign in',
                          ),
                        ),
                        TextButton(
                          onPressed: state.cloudBusy
                              ? null
                              : () => ctrl.sendCloudMagicLink(_emailCtrl.text),
                          child: const Text('Or email a magic sign-in link'),
                        ),
                      ] else if (signedInEmail != null) ...[
                        const SizedBox(height: 10),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Sync daily phone screen stats',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: const Text(
                            'Backs up hourly & daily screen totals securely',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          value: state.cloudSyncScreen,
                          onChanged: ctrl.setCloudSyncScreen,
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: state.cloudBusy
                              ? null
                              : ctrl.syncWithSupabase,
                          icon: const Icon(Icons.sync_rounded, size: 18),
                          label: Text(
                            state.cloudBusy ? 'Syncing...' : 'Sync now',
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: state.cloudBusy
                              ? null
                              : _confirmSwitchAccount,
                          icon: const Icon(
                            Icons.switch_account_outlined,
                            size: 18,
                          ),
                          label: const Text('Switch user / Sign out'),
                        ),
                      ],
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

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: displayFont,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    ),
  );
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
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      22,
      22,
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
  );
}
