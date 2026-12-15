import 'package:flutter_test/flutter_test.dart';
import 'package:stilltime/session.dart';

void main() {
  final start = DateTime(2026,12,14,23,45);
  final end = DateTime(2026,12,15,0,20);
  final study = Session(1,Kind.study,'SQL',start,end);
  test('a cross-midnight session contributes to both dates only once',(){
    expect(study.onDay(start,end),const Duration(minutes:15));
    expect(study.onDay(end,end),const Duration(minutes:20));
    expect(study.onDay(midnight(end,1),end),Duration.zero);
    expect(study.elapsed(end),const Duration(minutes:35));
  });
  test('a live session is reconstructed from a timestamp',(){
    final live = Session.decode({'id':2,'kind':'work','title':'','start':end.millisecondsSinceEpoch,'end':null});
    final now = end.add(const Duration(minutes:50));
    final day = Day(now,[live,study],now);
    expect(day.study.inMinutes,20);
    expect(day.work.inMinutes,50);
    expect(day.total.inMinutes,70);
    expect(clock(live.elapsed(now)),'00:50:00');
    expect(live.elapsed(start),Duration.zero);
  });
  test('hours do not wrap at midnight',(){
    expect(clock(const Duration(hours:25,minutes:2,seconds:5)),'25:02:05');
  });
}
