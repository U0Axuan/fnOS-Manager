import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/main.dart';
import 'package:fnos_manager/profile.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/demo.dart';

class FakeNas extends Client {
  bool offline=false;
  @override
  Future<void> open(String address) async {}
  @override
  Future<bool> login(String username,String password,{String? otp}) async=>otp=='012345';
  @override
  Future<Json?> read(String method) async {
    if(offline){close();return null;}
    final key=methods.keys.firstWhere((k)=>methods[k]==method);
    return key=='GPU'?null:demoData[key];
  }
}

Future<void> hit(WidgetTester t,Finder f)async{
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main(){
 late Directory dir;
 late Profiles profiles;
 setUp((){
   dir=Directory.systemTemp.createTempSync();
   profiles=Profiles(dir);
 });
 tearDown(()=>dir.deleteSync(recursive:true));
 for(final size in const [Size(640,480),Size(720,720),Size(1024,768)]){
   testWidgets('keyboard preview tabs and exit $size',(t)async{
     await t.binding.setSurfaceSize(size);
     addTearDown(()=>t.binding.setSurfaceSize(null));
     await t.pumpWidget(MaterialApp(home:Home(profileStore:profiles,createClient:()=>throw StateError('unexpected network'))));
     await hit(t,find.byTooltip('输入用户名'));
     await hit(t,find.text('a'));
     await hit(t,find.text('完成'));
     expect(find.text('a'),findsOneWidget);
     await hit(t,find.text('离线体验 · 无需账号'));
     expect(find.text('模拟数据 · 未连接 NAS'),findsOneWidget);
     await hit(t,find.text('存储'));
     expect(find.text('物理磁盘'),findsOneWidget);
     await hit(t,find.text('硬件'));
     expect(find.text('GPU'),findsOneWidget);
     await hit(t,find.text('退出预览'));
     expect(find.text('连接飞牛 NAS'),findsOneWidget);
     expect(profiles.load(),isNull);
     expect(t.takeException(),isNull);
   });
 }
 testWidgets('TOTP persistence partial results disconnect and forget',(t)async{
   final nas=FakeNas();
   await t.pumpWidget(MaterialApp(home:Home(profileStore:profiles,createClient:()=>nas)));
   for(final e in ['device','test','example-only'].asMap().entries){
     await t.enterText(find.byType(TextField).at(e.key),e.value);
   }
   await hit(t,find.text('登录'));
   expect(profiles.load(),isNull);
   await t.enterText(find.byType(TextField),'012345');
   await hit(t,find.text('验证'));
   expect(profiles.load()!['user'],'test');
   expect(find.text('暂时不可用 · GPU'),findsOneWidget);
   expect(find.text('CPU'),findsOneWidget);
   nas.offline=true;
   await hit(t,find.byTooltip('刷新'));
   expect(find.text('CPU'),findsNothing);
   await hit(t,find.text('清除本机登录信息'));
   expect(profiles.load(),isNull);
 });
}
