import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/app_updater.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';
import '../topics/cloud_sync_sheet.dart';
import 'profile_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, required this.onImportJson});

  final VoidCallback onImportJson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stillControllerProvider);
    final ctrl = ref.read(stillControllerProvider.notifier);
    const dayHours = [0, 2, 4, 5];
    const thresholds = [60, 120, 180, 240, 360];
    final backup = state.lastBackupAt;
    final backupText = backup == null
        ? 'No backup saved yet — export JSON before uninstalling'
        : 'Last backup: ${dayHeading(midnight(backup), state.now)} at ${timeLabel(backup)}';
    final update = state.updateInfo;

    return Scaffold(
      backgroundColor: paper,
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
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 24,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Settings & Backup',
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfilePage(),
                        ),
                      );
                    },
                    leading: CircleAvatar(
                      backgroundColor: Color(
                        state.profile.avatarColor,
                      ).withValues(alpha: .16),
                      child: Text(
                        state.profile.initials(state.cloudUserEmail),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(state.profile.avatarColor),
                        ),
                      ),
                    ),
                    title: Text(
                      state.profile.displayName.trim().isNotEmpty
                          ? state.profile.displayName.trim()
                          : (state.cloudUserEmail ?? 'Profile & Multi-User'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      state.cloudUserEmail != null
                          ? '${state.cloudUserEmail} · Manage account & goal'
                          : 'Personalize name, daily goal & Supabase sync',
                      style: const TextStyle(fontSize: 12.5, color: muted),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: muted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Permissions',
                                style: TextStyle(
                                  fontFamily: displayFont,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              '${state.permissions.grantedCount}/3 active',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _SettingsPermissionTile(
                          icon: Icons.smartphone_rounded,
                          label: 'Phone screen time (Usage access)',
                          granted: state.permissions.usageAccess,
                          onTap: ctrl.openUsageSettings,
                        ),
                        if (!state.permissions.usageAccess)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: ctrl.openAppInfoSettings,
                                icon: const Icon(
                                  Icons.settings_applications_outlined,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Restricted setting? Open App Info (⋮ -> Allow)',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                        _SettingsPermissionTile(
                          icon: Icons.notifications_active_outlined,
                          label: 'Timer & break notifications',
                          granted: state.permissions.notifications,
                          onTap: () =>
                              ctrl.sync('requestNotificationPermission'),
                        ),
                        _SettingsPermissionTile(
                          icon: Icons.alarm_rounded,
                          label: 'Exact countdown alarms',
                          granted: state.permissions.exactAlarms,
                          onTap: ctrl.openExactAlarmSettings,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: blue.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.system_update_alt_rounded,
                              color: blue,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'CI/CD App Updates',
                                  style: TextStyle(
                                    fontFamily: displayFont,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'Current: v${state.appVersion} (Build ${state.appBuild}) · notkoushik/still',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (update != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (update.isUpdateAvailable ? emerald : blue)
                                .withValues(alpha: .09),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                update.isUpdateAvailable
                                    ? 'Update available: v${update.latestVersion} (${update.tagName})'
                                    : 'Up to date · ${update.tagName}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: update.isUpdateAvailable
                                      ? emerald
                                      : ink,
                                ),
                              ),
                              if (update.notes.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  update.notes,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (update.isUpdateAvailable) ...[
                                const SizedBox(height: 10),
                                if (state.updateDownloadProgress != null) ...[
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: state.updateDownloadProgress! > 0
                                          ? state.updateDownloadProgress
                                          : null,
                                      minHeight: 6,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Downloading APK... ${(state.updateDownloadProgress! * 100).round()}%',
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ] else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.icon(
                                          onPressed:
                                              ctrl.downloadAndInstallUpdate,
                                          icon: const Icon(
                                            Icons.download_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Download & install update',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.outlined(
                                        tooltip: 'Download in browser',
                                        onPressed: () =>
                                            AppUpdateService.openUrl(
                                              update.downloadUrl,
                                            ),
                                        icon: const Icon(
                                          Icons.open_in_browser_rounded,
                                          size: 18,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: state.checkingUpdate
                                  ? null
                                  : ctrl.checkForUpdates,
                              icon: state.checkingUpdate
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                state.checkingUpdate
                                    ? 'Checking...'
                                    : 'Check for updates',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Open GitHub Releases',
                            onPressed: () => AppUpdateService.openUrl(
                              AppUpdateService.releasesPageUrl,
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Focus preferences',
                          style: TextStyle(
                            fontFamily: displayFont,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Study day starts at',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final h in dayHours)
                              ChoiceChip(
                                label: Text(h == 0 ? 'Midnight' : '$h:00 AM'),
                                selected: state.studyDayHour == h,
                                onSelected: (_) => ctrl.setStudyDayHour(h),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Forgotten timer alert',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final mins in thresholds)
                              ChoiceChip(
                                label: Text('${mins ~/ 60}h'),
                                selected:
                                    state.forgottenThresholdMinutes == mins,
                                onSelected: (_) =>
                                    ctrl.setForgottenThreshold(mins),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Hide notes on home widget',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14.5,
                            ),
                          ),
                          subtitle: const Text(
                            'Keep "Next step" breadcrumbs private on shared screens',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          value: state.hideWidgetNotes,
                          onChanged: ctrl.setHideWidgetNotes,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: backup == null
                        ? coral.withValues(alpha: .12)
                        : emerald.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        backup == null
                            ? Icons.info_outline_rounded
                            : Icons.verified_user_outlined,
                        size: 18,
                        color: backup == null ? coral : emerald,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          backupText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SettingsActionTile(
                  icon: Icons.cloud_sync_rounded,
                  color: emerald,
                  title: 'Cloud sync (Supabase)',
                  subtitle: state.cloudUserEmail != null
                      ? 'Signed in as ${state.cloudUserEmail}'
                      : 'Sync sessions, topics & screen stats across devices',
                  onTap: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) => const CloudSyncSheet(),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _SettingsActionTile(
                  icon: Icons.data_object_rounded,
                  color: blue,
                  title: 'Export full backup (JSON)',
                  subtitle:
                      'Saves topics, goals, sessions, segments, notes & screen history',
                  onTap: () => ctrl.runExportAction('exportJson'),
                ),
                const SizedBox(height: 10),
                _SettingsActionTile(
                  icon: Icons.table_chart_outlined,
                  color: coral,
                  title: 'Export timesheet (CSV)',
                  subtitle: 'Open in Excel, Google Sheets, or Notion',
                  onTap: () => ctrl.runExportAction('exportCsv'),
                ),
                const SizedBox(height: 10),
                _SettingsActionTile(
                  icon: Icons.restore_rounded,
                  color: emerald,
                  title: 'Restore from backup (JSON)',
                  subtitle: 'Preview backup counts before merging safely',
                  onTap: onImportJson,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsPermissionTile extends StatelessWidget {
  const _SettingsPermissionTile({
    required this.icon,
    required this.label,
    required this.granted,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: granted ? emerald : coral),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: (granted ? emerald : coral).withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              granted ? 'Allowed' : 'Allow',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: granted ? emerald : coral,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: color),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );
}
