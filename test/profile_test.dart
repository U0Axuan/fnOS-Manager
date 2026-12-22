import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/profile.dart';
import 'package:fnos_manager/metrics.dart';

void main(){
 test('normalize only supported device addresses',(){
   for(final value in ['device','https://fnos.net/device/','https://device.fnos.net']){
     expect(origin(value),'https://device.fnos.net');
   }
   for(final s in ['https://fnos.net/', 'http://fnos.net/device','https://fnos.net/u?a=b','https://x@bad.example','id/other']){
     expect(()=>origin(s),throwsFormatException);
   }
 });
 test('profile roundtrip, opt-out and deletion',(){
   final dir=Directory.systemTemp.createTempSync();
   addTearDown(()=>dir.deleteSync(recursive:true));
   final p=Profiles(dir);
   expect(p.load(),isNull);
   p.save('device','sample','example-only-密码');
   expect(utf8.decode(p.file.readAsBytesSync(),allowMalformed:true),isNot(contains('example-only')));
   expect(p.load()!['password'],Platform.isWindows?'example-only-密码':'');
   expect(p.load()!['address'],'https://device.fnos.net');
   p.save('device','other','');
   expect(p.load()!['password'],'');
   p.clear();
   expect(p.load(),isNull);
 });
 test('reject modified encrypted profile',(){
   final dir=Directory.systemTemp.createTempSync();
   addTearDown(()=>dir.deleteSync(recursive:true));
   final p=Profiles(dir);
   p.save('device','sample','example-only');
   final bytes=p.file.readAsBytesSync();
   bytes[bytes.length~/2]^=1;
   p.file.writeAsBytesSync(bytes);
   expect(p.load,throwsA(anything));
 },skip:!Platform.isWindows);
 test('dashboard ratios and per-interface readings',(){
   expect(reading('CPU',{'cpu':{'busy':{'all':4}}})!.fraction,.04);
   expect(reading('内存',{'mem':{'used':1,'total':4}})!.fraction,.25);
   expect(reading('空间容量',{'fssizeStor':10,'frsizeStor':4})!.fraction,.6);
   expect(reading('空间容量',{'fssizeStor':0,'frsizeStor':0}),isNull);
   expect(reading('网络',{'ifs':[{'name':'test','receive':12,'transmit':6}]})!.text,contains('↓ 12   ↑ 6'));
   expect(capacity(1073741824),'1.00 GiB');
 });
}
