import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/center.dart';
import 'package:fnos_manager/apps.dart';

const target={'appName':'notes','name':'Notes','version':'2.0','sourceID':'official'};
const old={'appName':'notes','version':'1.9','volumeID':2,'status':'running'};

class MockCenter {
  List<String> calls=[];
  bool wizard=false,failed=false,stale=false;
  RecordMap? submitted;
  Future<dynamic> request(String path,{RecordMap? body,Map<String,String>? query})async{
    calls.add(path);
    switch(path){
      case 'app/detail':return target;
      case 'download/task':return {'downloadTaskId':'d'};
      case 'download/status':return {'status':failed?3:2,'version':'2.0','appName':'notes'};
      case 'install/info':
      case 'update/info':return {'wizardInfo':{'hasWizard':wizard},'installType':'volume'};
      case 'app/installed':return {'list':[
        if(submitted!=null&&!stale)target else if(calls.contains('update/info'))old]};
      case 'install/task':
      case 'update/task':submitted=body;return {'taskId':'a'};
      case 'install/status':
      case 'update/status':return {'status':2};
      default:throw StateError(path);
    }
  }
}
void main(){
 test('entry enforces NAS HTTPS and excludes credentials',(){
   final base=Uri.parse('https://nas.example');
   expect(entry(base,{'appServiceInfo':{'urls':[{'path':'/app/notes/','port':9999}]}}).toString(),'https://nas.example/app/notes/');
   for(final url in ['https://other.example','http://nas.example','//other','javascript:test','/app/x?token=hidden','https://u@nas.example/x']){
     expect(entry(base,{'url':url}),isNull);
   }
 });
 test('numeric upgrade only',(){
   expect(newer('1.10','1.9'),isTrue);
   expect(newer('1.2.0','1.2'),isFalse);
   expect(newer('1.1','1.2'),isFalse);
   expect(newer('2-beta','1'),isFalse);
 });
 for(final update in [false,true]){
   test('verified ${update?"update":"install"} with two task IDs',()async{
     final mock=MockCenter();
     final api=AppCenter(mock.request,delay:Duration.zero);
     expect(await api.apply(target,update?old:null,2,(info)async=>true,(_){ }),isTrue);
     expect(mock.submitted![update?'updateVersion':'version'],'2.0');
     expect(mock.submitted!['systemParameters']['installVolumeID'],2);
     expect(mock.calls.last,'app/installed');
   });
 }
 test('cancel does not install',()async{
   final mock=MockCenter();
   expect(await AppCenter(mock.request).apply(target,null,2,(_)async=>false,(_){}),isFalse);
   expect(mock.submitted,isNull);
 });
 for(final scenario in ['wizard','failed','volume','stale']){
   test('block or detect $scenario',()async{
     final mock=MockCenter()..wizard=scenario=='wizard'..failed=scenario=='failed'..stale=scenario=='stale';
     await expectLater(AppCenter(mock.request).apply(target,old,scenario=='volume'?3:2,(_)async=>true,(_){}),throwsA(isA<CenterError>()));
     if(scenario!='stale')expect(mock.submitted,isNull);
   });
 }
 for(final size in const [Size(640,480),Size(720,720),Size(1024,768)]){
   testWidgets('preview app store and upgrade $size',(t)async{
     await t.binding.setSurfaceSize(size);
     addTearDown(()=>t.binding.setSurfaceSize(null));
     await t.pumpWidget(const MaterialApp(home:AppsPage(client:null,preview:true)));
     expect(find.text('打开'),findsOneWidget);
     await t.tap(find.text('应用商店'));await t.pumpAndSettle();
     await t.ensureVisible(find.text('安装'));await t.pumpAndSettle();
     await t.tap(find.text('安装'));await t.pumpAndSettle();
     expect(find.text('模拟安装'),findsOneWidget);
     await t.tap(find.text('取消'));await t.pumpAndSettle();
     await t.tap(find.text('可升级'));await t.pumpAndSettle();
     expect(find.text('升级'),findsOneWidget);
     expect(t.takeException(),isNull);
   });
 }
}
