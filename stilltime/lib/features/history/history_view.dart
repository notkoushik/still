import 'package:flutter/material.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({
    super.key,
    required this.sessions,
    required this.topics,
    required this.screenByDate,
    required this.now,
    required this.studyDayHour,
    required this.filterTopicOrKindId,
    required this.onFilterChanged,
    required this.onLogNew,
    required this.onTapSession,
    this.onDeleteSession,
  });

  final List<Session> sessions;
  final List<Topic> topics;
  final Map<String, ScreenDay> screenByDate;
  final DateTime now;
  final int studyDayHour;
  final int? filterTopicOrKindId;
  final ValueChanged<int?> onFilterChanged;
  final VoidCallback onLogNew;
  final ValueChanged<Session> onTapSession;
  final ValueChanged<Session>? onDeleteSession;

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history_rounded, size: 42, color: muted),
            const SizedBox(height: 12),
            const Text('No sessions yet'),
            TextButton(
              onPressed: onLogNew,
              child: const Text('Log a past session'),
            ),
          ],
        ),
      );
    }

    final byId = {for (final t in topics) t.id: t};
    final filtered = sessions.where((s) {
      if (filterTopicOrKindId == -1) return !s.isBreak && s.kind == Kind.study;
      if (filterTopicOrKindId == -2) return !s.isBreak && s.kind == Kind.work;
      if (filterTopicOrKindId != null && filterTopicOrKindId! > 0) {
        return s.topicId == filterTopicOrKindId;
      }
      return true;
    }).toList();

    final groups = groupSessionsByDay(
      filtered,
      now,
      boundaryHour: studyDayHour,
    );
    final usedTopics = topics
        .where((t) => sessions.any((s) => s.topicId == t.id))
        .toList();

    return ListView(
      key: const ValueKey('history'),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: filterTopicOrKindId == null,
                onSelected: (_) => onFilterChanged(null),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Study'),
                selected: filterTopicOrKindId == -1,
                onSelected: (_) => onFilterChanged(-1),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Work'),
                selected: filterTopicOrKindId == -2,
                onSelected: (_) => onFilterChanged(-2),
              ),
              for (final t in usedTopics) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: TopicDot(Color(t.colorValue), size: 8),
                  label: Text(t.name),
                  selected: filterTopicOrKindId == t.id,
                  onSelected: (_) => onFilterChanged(t.id),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (groups.isEmpty)
          Container(
            decoration: panel,
            padding: const EdgeInsets.all(24),
            child: const Center(
              child: Text(
                'No matching sessions for this filter.',
                style: TextStyle(color: muted),
              ),
            ),
          )
        else
          for (final group in groups) ...[
            Builder(
              builder: (_) {
                final dayScreen = screenByDate[dateKeyFor(group.date)];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          dayHeading(
                            group.date,
                            now,
                            boundaryHour: studyDayHour,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: muted,
                          ),
                        ),
                      ),
                      Text(
                        dayScreen != null && dayScreen.total > Duration.zero
                            ? '${brief(group.total)} focused · ${brief(dayScreen.total)} screen'
                            : brief(group.total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          color: muted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            for (final s in group.sessions) ...[
              s.end != null && onDeleteSession != null
                  ? Dismissible(
                      key: ValueKey('hist_${s.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: coral.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Delete',
                              style: TextStyle(
                                color: coral,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(
                              Icons.delete_outline_rounded,
                              color: coral,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                      onDismissed: (_) => onDeleteSession!(s),
                      child: _SessionTile(
                        session: s,
                        topic: s.topicId != null ? byId[s.topicId!] : null,
                        now: now,
                        onTap: () => onTapSession(s),
                      ),
                    )
                  : _SessionTile(
                      session: s,
                      topic: s.topicId != null ? byId[s.topicId!] : null,
                      now: now,
                      onTap: () => onTapSession(s),
                    ),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.topic,
    required this.now,
    required this.onTap,
  });

  final Session session;
  final Topic? topic;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final topicTitle = topic?.name ?? session.topicName;
    final hasTopic =
        !session.isBreak && topicTitle != null && topicTitle.isNotEmpty;
    final colorValue = session.isBreak
        ? null
        : (topic?.colorValue ?? session.topicColor);
    final primaryText = hasTopic ? topicTitle : session.name;
    final noteText = hasTopic && session.title.isNotEmpty
        ? session.title
        : null;
    final phoneUsage = session.screenDuration;
    final phoneSummary =
        phoneUsage != null && phoneUsage >= const Duration(minutes: 1)
        ? '${brief(phoneUsage)} phone'
        : null;
    final modeTag = switch (session.mode) {
      TimerMode.pomodoro => 'Timer',
      TimerMode.countdown when !session.isBreak => 'Timer',
      _ => null,
    };

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: session.isBreak
                      ? emerald.withValues(alpha: .12)
                      : colorValue != null
                      ? Color(colorValue).withValues(alpha: .14)
                      : (session.kind == Kind.study ? blue : coral).withValues(
                          alpha: .12,
                        ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: session.isBreak
                      ? const Icon(
                          Icons.coffee_rounded,
                          size: 18,
                          color: emerald,
                        )
                      : colorValue != null
                      ? TopicDot(Color(colorValue), size: 10)
                      : Icon(
                          session.kind == Kind.study
                              ? Icons.menu_book_rounded
                              : Icons.work_outline_rounded,
                          size: 18,
                          color: session.kind == Kind.study ? blue : coral,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        ?noteText,
                        timeRangeLabel(session),
                        if (session.isManual) 'Manual',
                        ?modeTag,
                        ?session.focus?.label,
                        ?phoneSummary,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 12.5),
                    ),
                    if (session.nextStep.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Next: ${session.nextStep}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: blue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                session.end == null
                    ? (session.isPaused ? 'Paused' : 'Live')
                    : brief(session.elapsed(now)),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: session.end == null ? blue : ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
