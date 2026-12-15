import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/session.dart';

const ink = Color(0xff0f1e3a);
const muted = Color(0xff5b6c86);
const blue = Color(0xff2c7be5);
const coral = Color(0xffeb7d3c);
const emerald = Color(0xff10b981);
const slateNeutral = Color(0xff8fa3bf);
const rose = Color(0xfff43f5e);
const paper = Color(0xfff1f5fb);

const displayFont = 'PlusJakartaSans';
const uiFont = 'Inter';

const List<int> topicSwatches = [
  0xff2c7be5, // Cobalt
  0xff0ea5e9, // Sky
  0xff6366f1, // Indigo
  0xff8b5cf6, // Violet
  0xff10b981, // Emerald
  0xfff59e0b, // Amber
  0xffeb7d3c, // Coral
  0xfff43f5e, // Rose
];

const panel = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(28)),
  border: Border.fromBorderSide(BorderSide(color: Color(0x0D0F1E3A))),
  boxShadow: [
    BoxShadow(color: Color(0x0E0F1E3A), blurRadius: 24, offset: Offset(0, 8)),
  ],
);

ThemeData buildStillTheme() {
  final base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: blue,
    ).copyWith(primary: ink, onSurface: ink, surface: Colors.white),
    textTheme: base.textTheme
        .apply(fontFamily: uiFont, bodyColor: ink, displayColor: ink)
        .copyWith(
          displayLarge: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
          headlineLarge: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.1,
            color: ink,
          ),
          headlineMedium: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: ink,
          ),
          titleLarge: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: ink,
          ),
          titleMedium: const TextStyle(
            fontFamily: uiFont,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: const TextStyle(
        fontFamily: uiFont,
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 84),
    ),
    chipTheme: base.chipTheme.copyWith(
      side: const BorderSide(color: Color(0x140F1E3A)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(
        fontFamily: uiFont,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
  );
}

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 40,
    this.blur = 22,
    this.tint,
    this.shadow = false,
  });

  final Widget child;
  final double radius;
  final double blur;
  final Color? tint;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final solid = MediaQuery.highContrastOf(context);
    final baseTint = tint;
    final box = ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        enabled: !solid,
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: CustomPaint(
          foregroundPainter: solid ? null : _GlassRimPainter(radius),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              border: solid
                  ? Border.all(color: ink.withValues(alpha: .35))
                  : null,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: solid
                    ? const [Colors.white, Colors.white]
                    : baseTint != null
                    ? [
                        Color.lerp(const Color(0xd8ffffff), baseTint, .18)!,
                        Color.lerp(const Color(0x96e8f1ff), baseTint, .12)!,
                      ]
                    : const [Color(0xd6ffffff), Color(0x92e6f0ff)],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
    if (!shadow) return box;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1E0D254D),
            blurRadius: 26,
            offset: Offset(0, 10),
          ),
          BoxShadow(
            color: Color(0x0C0D254D),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: box,
    );
  }
}

class _GlassRimPainter extends CustomPainter {
  const _GlassRimPainter(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(.65),
      Radius.circular(math.max(0, radius - .65)),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xF5FFFFFF), Color(0x45FFFFFF), Color(0xB8FFFFFF)],
        stops: [0.0, 0.48, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassRimPainter oldDelegate) =>
      radius != oldDelegate.radius;
}

class GlassPressable extends StatefulWidget {
  const GlassPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.haptic = true,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool haptic;

  @override
  State<GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<GlassPressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final motion = !MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? 0.965 : 1.0,
        duration: motion ? const Duration(milliseconds: 140) : Duration.zero,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class Switcher extends StatelessWidget {
  const Switcher(
    this.labels,
    this.index,
    this.onSelect, {
    super.key,
    this.shadow = false,
    this.height = 46,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;
  final bool shadow;
  final double height;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    final clamped = index.clamp(0, count - 1);
    final alignX = count <= 1 ? 0.0 : -1.0 + (2.0 * clamped / (count - 1));
    final fontSize = count >= 4 ? 13.0 : 14.0;
    return Glass(
      shadow: shadow,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: Alignment(alignX, 0),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: const Color(0x80FFFFFF)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1D002C62),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: Semantics(
                      selected: i == clamped,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: clamped == i ? ink : muted,
                          minimumSize: Size(0, height),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          onSelect(i);
                        },
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: uiFont,
                              fontSize: fontSize,
                              fontWeight: clamped == i
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class TopicDot extends StatelessWidget {
  const TopicDot(this.color, {super.key, this.size = 9});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .42),
          blurRadius: 6,
          spreadRadius: .5,
        ),
      ],
    ),
  );
}

enum HorizonMood { study, work, breakMood }

// Paint a quiet, layered horizon once. Only the timer text changes each second.
class Horizon extends CustomPainter {
  const Horizon(this.mood);
  final HorizonMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final skyColors = switch (mood) {
      HorizonMood.work => const [
        Color(0xffffddba),
        Color(0xfffff2e2),
        Color(0xfff1a472),
      ],
      HorizonMood.breakMood => const [
        Color(0xffbcebd9),
        Color(0xffeafaf3),
        Color(0xff84d3b6),
      ],
      HorizonMood.study => const [
        Color(0xffb4d8fb),
        Color(0xffedf6ff),
        Color(0xff9ac5ef),
      ],
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors,
          stops: const [0, .54, 1],
        ).createShader(rect),
    );
    final sunCenter = Offset(w * .78, h * .63);
    canvas.drawCircle(
      sunCenter,
      w * .14,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x66ffffff), Color(0x00ffffff)],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: w * .14)),
    );
    canvas.drawCircle(
      sunCenter,
      w * .085,
      Paint()..color = const Color(0xf0fffff8),
    );
    final palette = switch (mood) {
      HorizonMood.work => const [
        0xffedb18b,
        0xffcc8773,
        0xff955f60,
        0xff633f51,
        0xff392f46,
      ],
      HorizonMood.breakMood => const [
        0xff9fdac3,
        0xff71bfa2,
        0xff46987d,
        0xff2b6d5a,
        0xff18473c,
      ],
      HorizonMood.study => const [
        0xffaccbea,
        0xff82aed9,
        0xff5084ba,
        0xff325d92,
        0xff1a355d,
      ],
    };
    for (var i = 0; i < 5; i++) {
      final p = Path()..moveTo(0, h);
      for (int x = 0; x <= w.ceil(); x++) {
        final q = x / w;
        final y =
            .61 +
            i * .073 +
            .044 * math.sin(7 * q + i * 2.3) +
            .025 * math.sin(14 * q + i) +
            .009 * math.cos(31 * q + 2 * i) +
            .003 * math.sin(105 * q + i) +
            .0015 * math.sin(219 * q + i);
        p.lineTo(x.toDouble(), h * y);
      }
      p.lineTo(w, h);
      p.close();
      canvas.drawPath(p, Paint()..color = Color(palette[i]));
    }
  }

  @override
  bool shouldRepaint(Horizon oldDelegate) => mood != oldDelegate.mood;
}

class Week extends StatefulWidget {
  const Week(
    this.week, {
    super.key,
    this.topicNames = const {},
    this.screenByDate = const {},
  });

  final List<Day> week;
  final Map<int, String> topicNames;
  final Map<String, ScreenDay> screenByDate;

  @override
  State<Week> createState() => _WeekState();
}

class _WeekState extends State<Week> {
  int? _selectedIndex;
  bool _showScreen = false;

  @override
  Widget build(BuildContext context) {
    final week = widget.week;
    final hasScreenData = widget.screenByDate.values.any(
      (s) => s.total > Duration.zero,
    );
    if (!hasScreenData && _showScreen) _showScreen = false;

    final screenDays = [
      for (final d in week)
        widget.screenByDate[dateKeyFor(d.date)] ?? ScreenDay.empty(d.date),
    ];

    final total = _showScreen
        ? screenDays.fold(Duration.zero, (t, s) => t + s.total)
        : week.fold(Duration.zero, (t, d) => t + d.total);
    final peak = _showScreen
        ? screenDays.fold(1, (int v, s) => math.max(v, s.total.inSeconds))
        : week.fold(1, (int v, d) => math.max(v, d.total.inSeconds));

    final selected = _selectedIndex != null && _selectedIndex! < week.length
        ? week[_selectedIndex!]
        : null;
    final selectedScreen =
        _selectedIndex != null && _selectedIndex! < screenDays.length
        ? screenDays[_selectedIndex!]
        : null;

    String? topTopicName(Day day) {
      if (day.byTopic.isEmpty) return null;
      final top = day.byTopic.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      return widget.topicNames[top.key];
    }

    return Container(
      decoration: panel,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Last 7 days',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
              if (hasScreenData) ...[
                _MiniToggle(
                  left: 'Focus',
                  right: 'Screen',
                  rightSelected: _showScreen,
                  onChanged: (v) => setState(() => _showScreen = v),
                ),
                const SizedBox(width: 10),
              ],
              Text(
                brief(total),
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < week.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedIndex = _selectedIndex == i ? null : i;
                      });
                    },
                    child: Column(
                      children: [
                        SizedBox(
                          height: 82,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: _selectedIndex == i
                                      ? ink.withValues(alpha: .35)
                                      : Colors.transparent,
                                  width: 1.4,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: _showScreen
                                    ? Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (screenDays[i].total.inSeconds ==
                                              0)
                                            Container(
                                              color: const Color(0xffdae3ef),
                                              width: 20,
                                              height: 4,
                                            ),
                                          Container(
                                            color: coral,
                                            width: 20,
                                            height:
                                                74 *
                                                screenDays[i]
                                                    .distraction
                                                    .inSeconds /
                                                peak,
                                          ),
                                          Container(
                                            color: slateNeutral,
                                            width: 20,
                                            height:
                                                74 *
                                                screenDays[i]
                                                    .neutral
                                                    .inSeconds /
                                                peak,
                                          ),
                                          Container(
                                            color: emerald,
                                            width: 20,
                                            height:
                                                74 *
                                                screenDays[i]
                                                    .productive
                                                    .inSeconds /
                                                peak,
                                          ),
                                        ],
                                      )
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (week[i].total.inSeconds == 0)
                                            Container(
                                              color: const Color(0xffdae3ef),
                                              width: 20,
                                              height: 4,
                                            ),
                                          Container(
                                            color: coral,
                                            width: 20,
                                            height:
                                                74 *
                                                week[i].work.inSeconds /
                                                peak,
                                          ),
                                          Container(
                                            color: blue,
                                            width: 20,
                                            height:
                                                74 *
                                                week[i].study.inSeconds /
                                                peak,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          child: Text(
                            days[week[i].date.weekday - 1],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  week[i] == week.last || _selectedIndex == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: week[i] == week.last || _selectedIndex == i
                                  ? ink
                                  : muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: selected == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            dateLabel(selected.date),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Study ${brief(selected.study)}',
                            style: const TextStyle(
                              color: blue,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Work ${brief(selected.work)}',
                            style: const TextStyle(
                              color: coral,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (selectedScreen != null &&
                              selectedScreen.total > Duration.zero)
                            Text(
                              'Screen ${brief(selectedScreen.total)} · ${selectedScreen.unlocks} unlocks',
                              style: const TextStyle(
                                color: emerald,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (topTopicName(selected) != null)
                            Text(
                              'Top: ${topTopicName(selected)}',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle({
    required this.left,
    required this.right,
    required this.rightSelected,
    required this.onChanged,
  });

  final String left;
  final String right;
  final bool rightSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _pill(left, !rightSelected, () => onChanged(false)),
        _pill(right, rightSelected, () => onChanged(true)),
      ],
    ),
  );

  Widget _pill(String label, bool active, VoidCallback onTap) =>
      GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x140F1E3A),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? ink : muted,
            ),
          ),
        ),
      );
}
