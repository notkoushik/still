import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'session.dart';

const ink = Color(0xff142444);
const muted = Color(0xff50617a);
const blue = Color(0xff347be4);
const coral = Color(0xffec884a);
const paper = Color(0xfff2f5fa);
const panel = BoxDecoration(color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(26)));

class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 40});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final solid = MediaQuery.highContrastOf(context);
    return ClipRRect(borderRadius: r, child: BackdropFilter(
      enabled: !solid, filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: DecoratedBox(decoration: BoxDecoration(
        borderRadius: r, border: Border.all(color: Colors.white70),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: solid ? const [Colors.white, Colors.white] :
          const [Color(0xcaffffff), Color(0x88e6efff)])), child: child),
    ));
  }
}

class Switcher extends StatelessWidget {
  const Switcher(this.labels, this.index, this.onSelect, {super.key});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Glass(child: Padding(
    padding: const EdgeInsets.all(4),
    child: Stack(children: [
      Positioned.fill(child: AnimatedAlign(
        alignment: index == 0 ? Alignment.centerLeft : Alignment.centerRight,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic, child: FractionallySizedBox(widthFactor: .5, heightFactor: 1,
          child: DecoratedBox(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(40),
          boxShadow: const [BoxShadow(color: Color(0x19002c62), blurRadius: 7, offset: Offset(0,2))]))))),
      Row(children: [
        for (var i = 0; i < 2; i++)
          Expanded(child: Semantics(selected: i == index, child: TextButton(
            style: TextButton.styleFrom(foregroundColor: index == i ? ink : muted,
              minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => onSelect(i), child: Text(labels[i], style: const TextStyle(fontWeight: FontWeight.w600)),
          ))),
      ]),
    ]),
  ));
}

// Paint a quiet, layered horizon once. Only the timer text changes each second.
class Horizon extends CustomPainter {
  const Horizon(this.work);
  final bool work;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: work ? const [Color(0xffffe0be),Color(0xfffff1df),Color(0xfff2a776)] :
      const [Color(0xffb7d9fa),Color(0xffecf6ff),Color(0xff9ec8f1)],
      stops: const [0,.56,1]).createShader(rect));
    canvas.drawCircle(Offset(w*.78,h*.64), w*.087, Paint()..color = const Color(0xeafffff5));
    final palette = work ? const [0xffedb18b,0xffcc8773,0xff955f60,0xff633f51,0xff392f46] :
       const [0xffaccbea,0xff82aed9,0xff5084ba,0xff325d92,0xff1a355d];
    for (var i=0; i<5; i++) {
      final p = Path()..moveTo(0,h);
      for (int x=0; x<=w.ceil(); x++) {
        final q=x/w;
        final y = .61 + i*.073 + .044*math.sin(7*q+i*2.3)
          + .025*math.sin(14*q+i) + .009*math.cos(31*q+2*i)
          + .003*math.sin(105*q+i) + .0015*math.sin(219*q+i);
        p.lineTo(x.toDouble(), h*y);
      }
      p.lineTo(w,h);
      p.close();
      canvas.drawPath(p, Paint()..color = Color(palette[i]));
    }
  }
  @override
  bool shouldRepaint(Horizon oldDelegate) => work != oldDelegate.work;
}

class Week extends StatelessWidget {
  const Week(this.week, {super.key});
  final List<Day> week;
  @override
  Widget build(BuildContext context) {
    final total = week.fold(Duration.zero,(t,d)=>t+d.total);
    final peak = week.fold(1,(int v,d)=>math.max(v,d.total.inSeconds));
    return Container(decoration: panel,padding: const EdgeInsets.all(20),
      child: Column(children: [
        Row(children: [
          const Expanded(child: Text('Last 7 days',style: TextStyle(fontWeight: FontWeight.w600,fontSize: 17))),
          Text(brief(total),style: const TextStyle(color: muted)),
        ]),
        const SizedBox(height: 20),
        Row(crossAxisAlignment: CrossAxisAlignment.end,children: [
          for (final day in week)
            Expanded(child: Tooltip(message: '${dateLabel(day.date)}\nStudy ${brief(day.study)} · Work ${brief(day.work)}',
              triggerMode: TooltipTriggerMode.tap,
              child: Column(children: [
                SizedBox(height: 76,child: Align(alignment: Alignment.bottomCenter,
                  child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (day.total.inSeconds == 0) Container(color: const Color(0xffdae3ef),width: 19,height: 4),
                    Container(color: coral,width: 19,height: 76*day.work.inSeconds/peak),
                    Container(color: blue,width: 19,height: 76*day.study.inSeconds/peak),
                  ])))),
                const SizedBox(height: 8),
                FittedBox(child: Text(days[day.date.weekday-1], style: TextStyle(fontSize: 12,
                  fontWeight: day == week.last ? FontWeight.bold : FontWeight.normal,
                  color: day == week.last ? ink : muted))),
              ]))),
        ]),
      ]));
  }
}
