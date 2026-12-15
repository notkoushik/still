import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stilltime/main.dart';

void main() {
  testWidgets('starts work, stops it and opens history', (tester) async {
    const channel = MethodChannel('still/log');
    final messenger = tester.binding.defaultBinaryMessenger;
    final rows = <Map<String,dynamic>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'start') {
        rows.add({'id':1,'kind':call.arguments['kind'],'title':'',
          'start':DateTime.now().millisecondsSinceEpoch,'end':null});
      } else if (call.method == 'stop') {
        rows.single['end']=DateTime.now().millisecondsSinceEpoch;
      }
      return rows;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    await tester.pumpWidget(const StillApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton,'Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    expect(rows.single['kind'],'work');
    await tester.tap(find.text('Stop and save'));
    await tester.pumpAndSettle();
    expect(rows.single['end'],isNotNull);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Work session'),findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
