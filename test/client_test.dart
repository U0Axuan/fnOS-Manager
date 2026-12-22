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
}
