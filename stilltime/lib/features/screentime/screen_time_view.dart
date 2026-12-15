import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';
import '../../core/theme/hourly_timeline.dart';

class ScreenTimeView extends StatefulWidget {
  const ScreenTimeView({
    super.key,
    required this.hasPermission,
    required this.screenDays,
    required this.todayApps,
    required this.now,
    required this.appIcons,
    required this.onRequestPermission,
    this.onOpenAppInfo,
    required this.onRefresh,
    required this.onFetchAppsRange,
    required this.onRequestIcons,
    required this.onSetAppCategory,
  });

  final bool hasPermission;
  final List<ScreenDay> screenDays;
  final List<AppUsage> todayApps;
  final DateTime now;
  final Map<String, Uint8List> appIcons;
  final VoidCallback onRequestPermission;
  final VoidCallback? onOpenAppInfo;
  final Future<void> Function() onRefresh;
  final Future<List<AppUsage>> Function(String fromKey, String toKey)
  onFetchAppsRange;
  final Future<void> Function(List<String> packages) onRequestIcons;
  final Future<void> Function(String packageName, AppCategory category)
  onSetAppCategory;

  @override
  State<ScreenTimeView> createState() => _ScreenTimeViewState();
}

class _ScreenTimeViewState extends State<ScreenTimeView> {
  int _windowIndex = 0; // 0 = Today, 1 = 7D, 2 = 30D, 3 = All
  String? _selectedDayKey;
  List<AppUsage>? _rangeApps;
  bool _loadingApps = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadIconsFor(widget.todayApps);
    });
  }

  @override
  void didUpdateWidget(covariant ScreenTimeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_windowIndex == 0 && _selectedDayKey == null) {
      if (oldWidget.todayApps != widget.todayApps) {
        _loadIconsFor(widget.todayApps);
      }
    } else if (oldWidget.screenDays != widget.screenDays) {
      _reloadRangeApps();
    }
  }

  Future<void> _loadIconsFor(List<AppUsage> apps) async {
    final missing = [
      for (final a in apps.take(40))
        if (!widget.appIcons.containsKey(a.packageName)) a.packageName,
    ];
    if (missing.isNotEmpty) {
      await widget.onRequestIcons(missing);
    }
  }

  (String, String) _currentRangeKeys() {
    if (_selectedDayKey != null) {
      return (_selectedDayKey!, _selectedDayKey!);
    }
    final todayKey = dateKeyFor(widget.now);
    return switch (_windowIndex) {
      0 => (todayKey, todayKey),
      1 => (dateKeyFor(midnight(widget.now, -6)), todayKey),
      2 => (dateKeyFor(midnight(widget.now, -29)), todayKey),
      _ => ('0000-00-00', '9999-12-31'),
    };
  }

  Future<void> _reloadRangeApps() async {
    if (_windowIndex == 0 && _selectedDayKey == null) {
      setState(() {
        _rangeApps = null;
        _loadingApps = false;
      });
      await _loadIconsFor(widget.todayApps);
      return;
    }
    setState(() => _loadingApps = true);
    final (fromKey, toKey) = _currentRangeKeys();
    final fetched = await widget.onFetchAppsRange(fromKey, toKey);
    if (!mounted) return;
    setState(() {
      _rangeApps = fetched;
      _loadingApps = false;
    });
    await _loadIconsFor(fetched);
  }

  Future<void> _pickCategory(AppUsage app) async {
    final picked = await showModalBottomSheet<AppCategory>(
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
                _AppIconBox(app: app, bytes: widget.appIcons[app.packageName]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: displayFont,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'Updates today and saved history',
                        style: TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            for (final cat in AppCategory.values) ...[
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                selected: app.category == cat,
                selectedTileColor: paper,
                leading: TopicDot(_categoryColor(cat), size: 11),
                title: Text(
                  cat.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(_categoryHint(cat)),
                trailing: app.category == cat
                    ? const Icon(Icons.check_rounded, color: ink)
                    : null,
                onTap: () => Navigator.pop(ctx, cat),
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
    if (!mounted || picked == null || picked == app.category) return;
    await widget.onSetAppCategory(app.packageName, picked);
    await _reloadRangeApps();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasPermission && widget.screenDays.isEmpty) {
      return ListView(
        key: const ValueKey('screen-onboarding'),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          _PermissionCard(
            onGrant: widget.onRequestPermission,
            onOpenAppInfo: widget.onOpenAppInfo,
            onRefresh: widget.onRefresh,
          ),
        ],
      );
    }

    final byKey = {for (final d in widget.screenDays) d.dateKey: d};
    final List<ScreenDay> windowDays;
    if (_selectedDayKey != null) {
      final picked = byKey[_selectedDayKey!];
      windowDays = picked != null
          ? [picked]
          : [ScreenDay.empty(parseDateKey(_selectedDayKey!))];
    } else if (_windowIndex == 0) {
      windowDays = [
        byKey[dateKeyFor(widget.now)] ?? ScreenDay.empty(widget.now),
      ];
    } else if (_windowIndex == 1) {
      windowDays = fillScreenWindow(byKey, widget.now, 7);
    } else if (_windowIndex == 2) {
      windowDays = fillScreenWindow(byKey, widget.now, 30);
    } else {
      windowDays = widget.screenDays.isEmpty
          ? [ScreenDay.empty(widget.now)]
          : widget.screenDays.reversed.toList();
    }

    final total = windowDays.fold(Duration.zero, (s, d) => s + d.total);
    final prod = windowDays.fold(Duration.zero, (s, d) => s + d.productive);
    final neut = windowDays.fold(Duration.zero, (s, d) => s + d.neutral);
    final dist = windowDays.fold(Duration.zero, (s, d) => s + d.distraction);
    final unlocks = windowDays.fold(0, (s, d) => s + d.unlocks);
    final activeDays = windowDays.where((d) => d.total > Duration.zero).length;
    final avg = activeDays > 1
        ? Duration(milliseconds: total.inMilliseconds ~/ activeDays)
        : total;
    final longestIdle = windowDays.fold(
      Duration.zero,
      (best, d) => d.longestIdle > best ? d.longestIdle : best,
    );

    final chartDays = _windowIndex == 0
        ? fillScreenWindow(byKey, widget.now, 7)
        : windowDays;

    final apps = (_windowIndex == 0 && _selectedDayKey == null)
        ? widget.todayApps
        : (_rangeApps ?? const []);
    final topAppSeconds = apps.isEmpty
        ? 1
        : math.max(1, apps.first.duration.inSeconds);

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefresh();
        await _reloadRangeApps();
      },
      child: ListView(
        key: const ValueKey('screen'),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          if (!widget.hasPermission) ...[
            Container(
              decoration: panel,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.privacy_tip_outlined, color: coral),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Usage access is off. Showing saved history.',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onRequestPermission,
                    child: const Text('Enable'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Switcher(const ['Today', '7 days', '30 days', 'All'], _windowIndex, (
            i,
          ) {
            setState(() {
              _windowIndex = i;
              _selectedDayKey = null;
            });
            _reloadRangeApps();
          }, height: 40),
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
                          Text(
                            _selectedDayKey != null
                                ? dayHeading(
                                    parseDateKey(_selectedDayKey!),
                                    widget.now,
                                  )
                                : (_windowIndex == 0
                                      ? 'Screen time today'
                                      : 'Total screen time'),
                            style: const TextStyle(
                              color: muted,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            brief(total),
                            style: const TextStyle(
                              fontFamily: displayFont,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_selectedDayKey != null)
                      ActionChip(
                        label: const Text('Clear day'),
                        onPressed: () {
                          setState(() => _selectedDayKey = null);
                          _reloadRangeApps();
                        },
                      )
                    else if (_windowIndex > 0 && activeDays > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          '${brief(avg)} / day',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _StatPill(
                      icon: Icons.lock_open_rounded,
                      label: '$unlocks unlocks',
                    ),
                    if (longestIdle >= const Duration(minutes: 10))
                      _StatPill(
                        icon: Icons.bedtime_outlined,
                        label: '${brief(longestIdle)} screen-free',
                      ),
                  ],
                ),
                if (total > Duration.zero) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 10,
                      child: Row(
                        children: [
                          if (prod > Duration.zero)
                            Expanded(
                              flex: prod.inSeconds.clamp(1, 1 << 30),
                              child: Container(color: emerald),
                            ),
                          if (neut > Duration.zero)
                            Expanded(
                              flex: neut.inSeconds.clamp(1, 1 << 30),
                              child: Container(color: slateNeutral),
                            ),
                          if (dist > Duration.zero)
                            Expanded(
                              flex: dist.inSeconds.clamp(1, 1 << 30),
                              child: Container(color: coral),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _LegendDot(emerald, 'Productive', prod),
                      _LegendDot(slateNeutral, 'Neutral', neut),
                      _LegendDot(coral, 'Distraction', dist),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_windowIndex > 0) ...[
            const SizedBox(height: 14),
            _ScreenHistoryChart(
              daysList: chartDays,
              selectedKey: _selectedDayKey,
              onSelectDay: (key) {
                setState(() {
                  _selectedDayKey = _selectedDayKey == key ? null : key;
                });
                _reloadRangeApps();
              },
            ),
          ],
          const SizedBox(height: 14),
          Container(
            decoration: panel,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'App usage',
                        style: TextStyle(
                          fontFamily: displayFont,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Tap app to tag',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loadingApps)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (apps.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No app activity recorded for this range yet.',
                        style: TextStyle(color: muted),
                      ),
                    ),
                  )
                else
                  for (final app in apps.take(30))
                    _AppUsageRow(
                      app: app,
                      iconBytes: widget.appIcons[app.packageName],
                      share: (app.duration.inSeconds / topAppSeconds).clamp(
                        0.04,
                        1.0,
                      ),
                      onTap: () => _pickCategory(app),
                    ),
              ],
            ),
          ),
          if (_windowIndex == 0 || _selectedDayKey != null) ...[
            const SizedBox(height: 14),
            DayHourlyTimelineCard(
              slices: computeDayHours(
                windowDays.single.date,
                const [],
                widget.now,
                screenDay: windowDays.single,
              ),
              mode: HourlyTimelineMode.screen,
              title: 'Phone usage by hour',
              currentHour: windowDays.single.dateKey == dateKeyFor(widget.now)
                  ? widget.now.hour
                  : null,
            ),
          ],
          if (_windowIndex == 0) ...[
            const SizedBox(height: 14),
            _ScreenHistoryChart(
              daysList: chartDays,
              selectedKey: _selectedDayKey,
              onSelectDay: (key) {
                setState(() {
                  _selectedDayKey = _selectedDayKey == key ? null : key;
                });
                _reloadRangeApps();
              },
            ),
          ],
          if (widget.screenDays.isNotEmpty) ...[
            const SizedBox(height: 14),
            _SavedHistoryList(
              daysList: widget.screenDays,
              now: widget.now,
              selectedKey: _selectedDayKey,
              onSelectDay: (key) {
                setState(() {
                  _selectedDayKey = _selectedDayKey == key ? null : key;
                });
                _reloadRangeApps();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.onGrant,
    this.onOpenAppInfo,
    required this.onRefresh,
  });
  final VoidCallback onGrant;
  final VoidCallback? onOpenAppInfo;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => Container(
    decoration: panel,
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Glass(
          radius: 20,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined, size: 15, color: emerald),
                SizedBox(width: 6),
                Text(
                  '100% On-device',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Track real screen time & full history',
          style: TextStyle(
            fontFamily: displayFont,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Android only keeps app usage events for ~7 days. Still snapshots every day into your local database so you never lose your screen time history.',
          style: TextStyle(color: muted, height: 1.45),
        ),
        const SizedBox(height: 18),
        const _BulletRow(
          Icons.apps_rounded,
          'Exact per-app foreground time & daily unlocks',
        ),
        const SizedBox(height: 10),
        const _BulletRow(
          Icons.category_outlined,
          'Tag apps as Productive, Neutral, or Distraction',
        ),
        const SizedBox(height: 10),
        const _BulletRow(
          Icons.timer_outlined,
          'Measure phone distractions during Study & Work sessions',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: blue),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'See "Controlled by restricted setting"?',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'On Android 13+, apps installed outside Play Store need a one-time unlock: tap Open App Info below, tap ⋮ (or Restricted settings) -> Allow restricted settings, then tap Enable Usage Access.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.38),
              ),
              if (onOpenAppInfo != null) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: onOpenAppInfo,
                  icon: const Icon(
                    Icons.settings_applications_outlined,
                    size: 16,
                  ),
                  label: const Text('Open App Info'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: onGrant,
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Enable Usage Access'),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filledTonal(
              tooltip: 'Check permission',
              onPressed: () => onRefresh(),
              icon: const Icon(Icons.refresh_rounded),
              style: IconButton.styleFrom(minimumSize: const Size.square(50)),
            ),
          ],
        ),
      ],
    ),
  );
}

class _BulletRow extends StatelessWidget {
  const _BulletRow(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: blue),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
        ),
      ),
    ],
  );
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: muted),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label, this.duration);
  final Color color;
  final String label;
  final Duration duration;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TopicDot(color, size: 8),
      const SizedBox(width: 6),
      Text(
        '$label ${brief(duration)}',
        style: const TextStyle(
          fontSize: 12.5,
          color: muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _ScreenHistoryChart extends StatelessWidget {
  const _ScreenHistoryChart({
    required this.daysList,
    required this.selectedKey,
    required this.onSelectDay,
  });

  final List<ScreenDay> daysList;
  final String? selectedKey;
  final ValueChanged<String> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final visible = daysList.length > 30
        ? daysList.sublist(daysList.length - 30)
        : daysList;
    final peak = visible.fold(1, (int v, d) => math.max(v, d.total.inSeconds));
    final compact = visible.length > 10;

    return Container(
      decoration: panel,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Screen time history',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${visible.length}d',
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < visible.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelectDay(visible[i].dateKey);
                    },
                    child: Column(
                      children: [
                        SizedBox(
                          height: 80,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: EdgeInsets.all(compact ? 1 : 2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  compact ? 6 : 10,
                                ),
                                border: Border.all(
                                  color: selectedKey == visible[i].dateKey
                                      ? ink.withValues(alpha: .45)
                                      : Colors.transparent,
                                  width: 1.4,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  compact ? 4 : 7,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (visible[i].total.inSeconds == 0)
                                      Container(
                                        color: const Color(0xffdae3ef),
                                        width: compact ? 6 : 18,
                                        height: 3,
                                      ),
                                    Container(
                                      color: coral,
                                      width: compact ? 6 : 18,
                                      height:
                                          72 *
                                          visible[i].distraction.inSeconds /
                                          peak,
                                    ),
                                    Container(
                                      color: slateNeutral,
                                      width: compact ? 6 : 18,
                                      height:
                                          72 *
                                          visible[i].neutral.inSeconds /
                                          peak,
                                    ),
                                    Container(
                                      color: emerald,
                                      width: compact ? 6 : 18,
                                      height:
                                          72 *
                                          visible[i].productive.inSeconds /
                                          peak,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 7),
                          FittedBox(
                            child: Text(
                              days[visible[i].date.weekday - 1],
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                    i == visible.length - 1 ||
                                        selectedKey == visible[i].dateKey
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color:
                                    i == visible.length - 1 ||
                                        selectedKey == visible[i].dateKey
                                    ? ink
                                    : muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (compact) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dateLabel(visible.first.date),
                  style: const TextStyle(color: muted, fontSize: 11.5),
                ),
                Text(
                  dateLabel(visible.last.date),
                  style: const TextStyle(color: muted, fontSize: 11.5),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AppUsageRow extends StatelessWidget {
  const _AppUsageRow({
    required this.app,
    required this.iconBytes,
    required this.share,
    required this.onTap,
  });

  final AppUsage app;
  final Uint8List? iconBytes;
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final catColor = _categoryColor(app.category);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            _AppIconBox(app: app, bytes: iconBytes),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          app.appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        brief(app.duration),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 5,
                      backgroundColor: paper,
                      valueColor: AlwaysStoppedAnimation(catColor),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      TopicDot(catColor, size: 7),
                      const SizedBox(width: 6),
                      Text(
                        app.category.label,
                        style: TextStyle(
                          color: catColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (app.opens > 0) ...[
                        const Text(
                          ' · ',
                          style: TextStyle(color: muted, fontSize: 11.5),
                        ),
                        Text(
                          '${app.opens} opens',
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppIconBox extends StatelessWidget {
  const _AppIconBox({required this.app, required this.bytes});
  final AppUsage app;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final letter = app.appName.isNotEmpty
        ? app.appName.characters.first.toUpperCase()
        : '?';
    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        width: 40,
        height: 40,
        child: bytes != null
            ? Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: _categoryColor(app.category).withValues(alpha: .14),
                ),
                child: Center(
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontFamily: displayFont,
                      fontWeight: FontWeight.w700,
                      color: _categoryColor(app.category),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _SavedHistoryList extends StatelessWidget {
  const _SavedHistoryList({
    required this.daysList,
    required this.now,
    required this.selectedKey,
    required this.onSelectDay,
  });

  final List<ScreenDay> daysList;
  final DateTime now;
  final String? selectedKey;
  final ValueChanged<String> onSelectDay;

  @override
  Widget build(BuildContext context) => Container(
    decoration: panel,
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Saved daily log',
          style: TextStyle(
            fontFamily: displayFont,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final day in daysList.take(30))
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelectDay(day.dateKey),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: selectedKey == day.dateKey ? paper : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dayHeading(day.date, now),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${day.unlocks} unlocks · ${brief(day.distraction)} distraction',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    brief(day.total),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

Color _categoryColor(AppCategory cat) => switch (cat) {
  AppCategory.productive => emerald,
  AppCategory.neutral => slateNeutral,
  AppCategory.distraction => coral,
};

String _categoryHint(AppCategory cat) => switch (cat) {
  AppCategory.productive => 'Learning, coding, notes, docs, or tools',
  AppCategory.neutral => 'Messaging, utilities, maps, or browsing',
  AppCategory.distraction => 'Social feeds, short video, streaming, or games',
};
