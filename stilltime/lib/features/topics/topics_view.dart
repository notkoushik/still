import 'package:flutter/material.dart';
import '../../core/data/cloud_sync.dart';
import '../../core/data/still_controller.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class TopicSuggestion {
  const TopicSuggestion(this.name, this.kind, this.color, this.goalMinutes);
  final String name;
  final Kind kind;
  final int color;
  final int goalMinutes;
}

const List<TopicSuggestion> starterTopicSuggestions = [
  TopicSuggestion('DSA', Kind.study, 0xff2c7be5, 360),
  TopicSuggestion('System Design', Kind.study, 0xff6366f1, 240),
  TopicSuggestion('Coursework', Kind.study, 0xff0ea5e9, 300),
  TopicSuggestion('Core App', Kind.work, 0xffeb7d3c, 600),
  TopicSuggestion('Client Work', Kind.work, 0xfff59e0b, 480),
];

class TopicEditorSheet extends StatefulWidget {
  const TopicEditorSheet({
    this.topic,
    this.initialKind = Kind.study,
    super.key,
  });
  final Topic? topic;
  final Kind initialKind;

  @override
  State<TopicEditorSheet> createState() => _TopicEditorSheetState();
}

class _TopicEditorSheetState extends State<TopicEditorSheet> {
  late final TextEditingController _name;
  late Kind kind;
  late int colorValue;
  late int goalMinutes;
  late bool archived;

  @override
  void initState() {
    super.initState();
    final t = widget.topic;
    _name = TextEditingController(text: t?.name ?? '');
    kind = t?.kind ?? widget.initialKind;
    colorValue =
        t?.colorValue ??
        (kind == Kind.study ? topicSwatches[0] : topicSwatches[6]);
    goalMinutes = t?.goalMinutes ?? 0;
    archived = t?.archived ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${widget.topic!.name}"?'),
        content: const Text(
          'Your logged sessions stay in History and keep their hours; only the topic label is removed.',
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
    if (mounted && ok == true) {
      Navigator.pop(context, <String, dynamic>{
        'id': widget.topic!.id,
        'deleteTopic': true,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = _name.text.trim().isNotEmpty;
    const goalPresets = [0, 120, 240, 360, 600, 900];
    return Padding(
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
                Expanded(
                  child: Text(
                    widget.topic == null ? 'New topic' : 'Edit topic',
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.topic != null)
                  IconButton(
                    tooltip: 'Delete topic',
                    onPressed: _confirmDelete,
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
              setState(() => kind = Kind.values[i]);
            }),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: widget.topic == null,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Topic or project name',
                hintText: kind == Kind.study
                    ? 'e.g. DSA, System Design, Calculus'
                    : 'e.g. Backend API, Portfolio, Freelance',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Color',
              style: TextStyle(
                color: muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final swatch in topicSwatches)
                  GestureDetector(
                    onTap: () => setState(() => colorValue = swatch),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(swatch),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colorValue == swatch ? ink : Colors.white,
                          width: colorValue == swatch ? 3 : 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(swatch).withValues(alpha: .35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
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
                const Expanded(
                  child: Text(
                    'Weekly goal',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  goalMinutes == 0
                      ? 'No goal'
                      : '${brief(Duration(minutes: goalMinutes))} / wk',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in goalPresets)
                  ChoiceChip(
                    label: Text(preset == 0 ? 'None' : '${preset ~/ 60}h'),
                    selected: goalMinutes == preset,
                    onSelected: (_) => setState(() => goalMinutes = preset),
                  ),
                ActionChip(
                  label: const Text('+1h'),
                  onPressed: () => setState(
                    () => goalMinutes = (goalMinutes + 60).clamp(0, 4200),
                  ),
                ),
                if (goalMinutes >= 60)
                  ActionChip(
                    label: const Text('-1h'),
                    onPressed: () => setState(
                      () => goalMinutes = (goalMinutes - 60).clamp(0, 4200),
                    ),
                  ),
              ],
            ),
            if (widget.topic != null) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Archive topic'),
                subtitle: const Text(
                  'Hide from quick pickers while keeping stats',
                ),
                value: archived,
                onChanged: (v) => setState(() => archived = v),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: !valid
                  ? null
                  : () => Navigator.pop(context, <String, dynamic>{
                      if (widget.topic != null) 'id': widget.topic!.id,
                      'name': _name.text.trim(),
                      'kind': kind.name,
                      'color': colorValue,
                      'goalMinutes': goalMinutes,
                      'archived': archived,
                    }),
              child: Text(
                widget.topic == null ? 'Create topic' : 'Save changes',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<int?> showTopicPickerSheet({
  required BuildContext context,
  required Kind kind,
  required List<Topic> topics,
  required int? currentTopicId,
  required Future<void> Function(Map<String, dynamic> payload) onCreateTopic,
}) {
  final filtered = topics.where((t) => !t.archived && t.kind == kind).toList();
  final suggestions = starterTopicSuggestions
      .where((s) => s.kind == kind && !filtered.any((t) => t.name == s.name))
      .toList();

  return showModalBottomSheet<int?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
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
              Expanded(
                child: Text(
                  '${kind.label} topic',
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final created =
                      await showModalBottomSheet<Map<String, dynamic>>(
                        context: ctx,
                        isScrollControlled: true,
                        useSafeArea: true,
                        builder: (_) => TopicEditorSheet(initialKind: kind),
                      );
                  if (created != null && ctx.mounted) {
                    await onCreateTopic(created);
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            selected: currentTopicId == null,
            selectedTileColor: paper,
            leading: const Icon(
              Icons.radio_button_unchecked_rounded,
              color: muted,
            ),
            title: const Text('Untagged session'),
            trailing: currentTopicId == null
                ? const Icon(Icons.check_rounded, color: ink)
                : null,
            onTap: () => Navigator.pop(ctx, -1),
          ),
          for (final t in filtered)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              selected: currentTopicId == t.id,
              selectedTileColor: paper,
              leading: TopicDot(Color(t.colorValue), size: 12),
              title: Text(
                t.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: t.goalMinutes > 0
                  ? Text('Goal: ${brief(t.weeklyGoal)} / wk')
                  : null,
              trailing: currentTopicId == t.id
                  ? const Icon(Icons.check_rounded, color: ink)
                  : null,
              onTap: () => Navigator.pop(ctx, t.id),
            ),
          if (filtered.isEmpty && suggestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Quick add a starter topic',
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
                for (final s in suggestions)
                  ActionChip(
                    avatar: TopicDot(Color(s.color), size: 8),
                    label: Text(s.name),
                    onPressed: () async {
                      await onCreateTopic({
                        'name': s.name,
                        'kind': s.kind.name,
                        'color': s.color,
                        'goalMinutes': s.goalMinutes,
                        'archived': false,
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class TopicsView extends StatefulWidget {
  const TopicsView({
    super.key,
    required this.topics,
    required this.sessions,
    required this.now,
    required this.studyDayHour,
    required this.onCreateOrEdit,
    required this.onStartTopic,
    required this.onTogglePin,
    required this.onQuickAddStarter,
  });

  final List<Topic> topics;
  final List<Session> sessions;
  final DateTime now;
  final int studyDayHour;
  final Future<void> Function([Topic? topic]) onCreateOrEdit;
  final Future<void> Function(Topic topic) onStartTopic;
  final Future<void> Function(Topic topic) onTogglePin;
  final Future<void> Function(TopicSuggestion suggestion) onQuickAddStarter;

  @override
  State<TopicsView> createState() => _TopicsViewState();
}

class _TopicsViewState extends State<TopicsView> {
  int _windowIndex = 0; // 0 = 7D, 1 = 30D, 2 = All

  @override
  Widget build(BuildContext context) {
    final studyToday = studyDateOf(widget.now, widget.studyDayHour);
    final DateTime? windowStart = switch (_windowIndex) {
      0 => studyDayWindow(midnight(studyToday, -6), widget.studyDayHour).$1,
      1 => studyDayWindow(midnight(studyToday, -29), widget.studyDayHour).$1,
      _ => null,
    };
    final stats = computeTopicStats(
      widget.topics,
      widget.sessions,
      widget.now,
      windowStart: windowStart,
      boundaryHour: widget.studyDayHour,
    );
    final activeStats = stats.where((s) => !s.topic.archived).toList();
    final archivedStats = stats.where((s) => s.topic.archived).toList();
    final totalTagged = activeStats.fold(
      Duration.zero,
      (sum, s) => sum + s.inWindow,
    );
    final pinnedCount = activeStats.where((s) => s.topic.pinned).length;
    final deepTotal = activeStats.fold(0, (sum, s) => sum + s.deepCount);

    return ListView(
      key: const ValueKey('topics'),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        Switcher(
          const ['7 days', '30 days', 'All time'],
          _windowIndex,
          (i) => setState(() => _windowIndex = i),
          height: 40,
        ),
        const SizedBox(height: 14),
        Container(
          decoration: panel,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tracked by topic',
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          brief(totalTagged),
                          style: const TextStyle(
                            fontFamily: displayFont,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.8,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          '$pinnedCount/3 pinned',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      if (deepTotal > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          '$deepTotal deep',
                          style: const TextStyle(
                            color: muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              if (totalTagged > Duration.zero) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        for (final s in activeStats)
                          if (s.inWindow > Duration.zero)
                            Expanded(
                              flex: s.inWindow.inSeconds.clamp(1, 1 << 30),
                              child: Container(
                                color: Color(s.topic.colorValue),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (widget.topics.isEmpty)
          Container(
            decoration: panel,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Organize what you learn & build',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pin up to 3 subjects to start directly from your home screen widget, and set weekly targets.',
                  style: TextStyle(color: muted, height: 1.4),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in starterTopicSuggestions)
                      ActionChip(
                        avatar: TopicDot(Color(s.color), size: 8),
                        label: Text('+ ${s.name}'),
                        onPressed: () => widget.onQuickAddStarter(s),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => widget.onCreateOrEdit(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create custom topic'),
                ),
              ],
            ),
          )
        else ...[
          for (final stat in activeStats) ...[
            _TopicCard(
              stat: stat,
              onTap: () => widget.onCreateOrEdit(stat.topic),
              onTogglePin: () => widget.onTogglePin(stat.topic),
              onStart: () => widget.onStartTopic(stat.topic),
            ),
            const SizedBox(height: 10),
          ],
          if (archivedStats.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(6, 12, 6, 8),
              child: Text(
                'Archived',
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final stat in archivedStats) ...[
              _TopicCard(
                stat: stat,
                onTap: () => widget.onCreateOrEdit(stat.topic),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ],
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.stat,
    required this.onTap,
    this.onTogglePin,
    this.onStart,
  });

  final TopicStat stat;
  final VoidCallback onTap;
  final VoidCallback? onTogglePin;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final t = stat.topic;
    final color = Color(t.colorValue);
    final progress = stat.weeklyProgress;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TopicDot(color, size: 11),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${t.kind.label} · ${stat.sessionCount} ${stat.sessionCount == 1 ? 'session' : 'sessions'}',
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    brief(stat.inWindow),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (onTogglePin != null)
                    IconButton(
                      tooltip: t.pinned ? 'Unpin from widget' : 'Pin to widget',
                      visualDensity: VisualDensity.compact,
                      onPressed: onTogglePin,
                      icon: Icon(
                        t.pinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 19,
                        color: t.pinned ? color : muted,
                      ),
                    ),
                  if (onStart != null) ...[
                    const SizedBox(width: 2),
                    GlassPressable(
                      onTap: onStart,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: color,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (progress != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: paper,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'This week: ${brief(stat.thisWeek)} / ${brief(t.weeklyGoal)}',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const Spacer(),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        color: progress >= 1 ? color : muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class BackupSheet extends StatefulWidget {
  const BackupSheet({
    super.key,
    required this.sessionsCount,
    required this.topicsCount,
    required this.screenDaysCount,
    required this.totalTracked,
    required this.studyDayHour,
    required this.forgottenMinutes,
    required this.hideWidgetNotes,
    required this.lastBackupAt,
    required this.now,
    this.cloudUserEmail,
    this.profile = const UserProfileData(),
    this.permissions = const DevicePermissions(),
    this.onOpenProfile,
    this.onOpenCloudSync,
    this.onGrantUsageAccess,
    this.onGrantNotifications,
    this.onGrantExactAlarms,
    required this.onChangeStudyDayHour,
    required this.onChangeForgottenMinutes,
    required this.onChangeHideWidgetNotes,
    required this.onExportJson,
    required this.onExportCsv,
    required this.onImportJson,
  });

  final int sessionsCount;
  final int topicsCount;
  final int screenDaysCount;
  final Duration totalTracked;
  final int studyDayHour;
  final int forgottenMinutes;
  final bool hideWidgetNotes;
  final DateTime? lastBackupAt;
  final DateTime now;
  final String? cloudUserEmail;
  final UserProfileData profile;
  final DevicePermissions permissions;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenCloudSync;
  final VoidCallback? onGrantUsageAccess;
  final VoidCallback? onGrantNotifications;
  final VoidCallback? onGrantExactAlarms;
  final ValueChanged<int> onChangeStudyDayHour;
  final ValueChanged<int> onChangeForgottenMinutes;
  final ValueChanged<bool> onChangeHideWidgetNotes;
  final VoidCallback onExportJson;
  final VoidCallback onExportCsv;
  final VoidCallback onImportJson;

  @override
  State<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<BackupSheet> {
  late int _dayHour;
  late int _forgottenMins;
  late bool _hideNotes;

  @override
  void initState() {
    super.initState();
    _dayHour = widget.studyDayHour;
    _forgottenMins = widget.forgottenMinutes;
    _hideNotes = widget.hideWidgetNotes;
  }

  @override
  Widget build(BuildContext context) {
    const dayHours = [0, 2, 4, 5];
    const thresholds = [60, 120, 180, 240, 360];
    final backup = widget.lastBackupAt;
    final backupText = backup == null
        ? 'No backup saved yet — export JSON before uninstalling'
        : 'Last backup: ${dayHeading(midnight(backup), widget.now)} at ${timeLabel(backup)}';

    return SingleChildScrollView(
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
                  'Settings & Backup',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 24,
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
          if (widget.onOpenProfile != null) ...[
            const SizedBox(height: 12),
            Material(
              color: paper,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                onTap: () {
                  Navigator.pop(context);
                  widget.onOpenProfile!();
                },
                leading: CircleAvatar(
                  backgroundColor: Color(
                    widget.profile.avatarColor,
                  ).withValues(alpha: .16),
                  child: Text(
                    widget.profile.initials(widget.cloudUserEmail),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(widget.profile.avatarColor),
                    ),
                  ),
                ),
                title: Text(
                  widget.profile.displayName.trim().isNotEmpty
                      ? widget.profile.displayName.trim()
                      : (widget.cloudUserEmail ?? 'Profile & Multi-User'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  widget.cloudUserEmail != null
                      ? '${widget.cloudUserEmail} · Manage account & goal'
                      : 'Personalize name, daily goal & Supabase sync',
                  style: const TextStyle(fontSize: 12.5, color: muted),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: muted),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Material(
            color: paper,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Permissions',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Text(
                        '${widget.permissions.grantedCount}/3 active',
                        style: const TextStyle(
                          color: muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _PermissionTile(
                    icon: Icons.smartphone_rounded,
                    label: 'Phone screen time (Usage access)',
                    granted: widget.permissions.usageAccess,
                    onTap: widget.onGrantUsageAccess,
                  ),
                  _PermissionTile(
                    icon: Icons.notifications_active_outlined,
                    label: 'Timer & break notifications',
                    granted: widget.permissions.notifications,
                    onTap: widget.onGrantNotifications,
                  ),
                  _PermissionTile(
                    icon: Icons.alarm_rounded,
                    label: 'Exact countdown alarms',
                    granted: widget.permissions.exactAlarms,
                    onTap: widget.onGrantExactAlarms,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.sessionsCount} sessions · ${widget.topicsCount} topics · ${widget.screenDaysCount} screen days · ${brief(widget.totalTracked)} focused',
            style: const TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: backup == null ? ink : ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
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
                  selected: _dayHour == h,
                  onSelected: (_) {
                    setState(() => _dayHour = h);
                    widget.onChangeStudyDayHour(h);
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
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
                  selected: _forgottenMins == mins,
                  onSelected: (_) {
                    setState(() => _forgottenMins = mins);
                    widget.onChangeForgottenMinutes(mins);
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Hide notes on home widget',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text(
              'Keep "Next step" breadcrumbs private on shared screens',
              style: TextStyle(fontSize: 12.5),
            ),
            value: _hideNotes,
            onChanged: (v) {
              setState(() => _hideNotes = v);
              widget.onChangeHideWidgetNotes(v);
            },
          ),
          const SizedBox(height: 12),
          if (widget.onOpenCloudSync != null) ...[
            _ActionTile(
              icon: Icons.cloud_sync_rounded,
              color: emerald,
              title: 'Cloud sync (Supabase)',
              subtitle: widget.cloudUserEmail != null
                  ? 'Signed in as ${widget.cloudUserEmail}'
                  : 'Sync sessions, topics & screen stats across devices',
              onTap: () {
                Navigator.pop(context);
                widget.onOpenCloudSync!();
              },
            ),
            const SizedBox(height: 10),
          ],
          _ActionTile(
            icon: Icons.data_object_rounded,
            color: blue,
            title: 'Export full backup (JSON)',
            subtitle:
                'Saves topics, goals, sessions, segments, notes & screen history',
            onTap: () {
              Navigator.pop(context);
              widget.onExportJson();
            },
          ),
          const SizedBox(height: 10),
          _ActionTile(
            icon: Icons.table_chart_outlined,
            color: coral,
            title: 'Export timesheet (CSV)',
            subtitle: 'Open in Excel, Google Sheets, or Notion',
            onTap: () {
              Navigator.pop(context);
              widget.onExportCsv();
            },
          ),
          const SizedBox(height: 10),
          _ActionTile(
            icon: Icons.restore_rounded,
            color: emerald,
            title: 'Restore from backup (JSON)',
            subtitle: 'Preview backup counts before merging safely',
            onTap: () {
              Navigator.pop(context);
              widget.onImportJson();
            },
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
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
    color: paper,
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

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.label,
    required this.granted,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool granted;
  final VoidCallback? onTap;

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
