import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/main.dart';
void main(){
 test('origin validation',(){
   expect(endpoint('https://device.example:5667/').toString(),'wss://device.example:5667/websocket?type=main');
   for(final s in ['http://device.example','https://bad@host','https://host/path','https://host/?k=v']){
     expect(()=>endpoint(s),throwsFormatException);
   }
 });
 test('legacy disk envelope',(){
   expect(accepted('stor.listDisk',{'disk':[]}),isTrue);
   expect(accepted('stor.listDisk',{'disk':[],'result':'fail'}),isFalse);
   expect(accepted('stor.general',{'disk':[]}),isFalse);
 });
 test('signed requests',(){
   expect(sign(bytes('key'),'The quick brown fox jumps over the lazy dog').substring(0,44),'97yD9DBThCSxMpjmqm+xQ+9NWaFJRhdZl0edvC0aPNg=');
 });
 test('nested secret and uptime',(){
   expect(summary({'token':'private','uptime':3660}), '0 天 1 小时 1 分钟');
 });
 for (final size in const [Size(640,480), Size(720,720), Size(1024,768)]) {
   testWidgets('copy displayed snapshot and select details at $size', (tester) async {
     await tester.binding.setSurfaceSize(size);
     addTearDown(() => tester.binding.setSurfaceSize(null));
     String? copied;
     final channel = tester.binding.defaultBinaryMessenger;
     channel.setMockMethodCallHandler(SystemChannels.platform, (call) async {
       if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
       return null;
     });
     addTearDown(() => channel.setMockMethodCallHandler(SystemChannels.platform, null));
     final value = summary({'name':'sample','token':'secret','temp':42});
     await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
       child:MetricCard('CPU',value)))));
     await tester.tap(find.byTooltip('复制CPU'));
     await tester.pumpAndSettle();
     expect(copied,'CPU\n名称  sample\n温度  42 °C');
     await tester.tap(find.text('CPU'));
     await tester.pumpAndSettle();
     expect(find.byType(SelectableText), findsNWidgets(2));
     expect(tester.takeException(), isNull);
   });
 }
}
