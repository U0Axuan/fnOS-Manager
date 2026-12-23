import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/main.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/demo.dart';
import 'package:fnos_manager/profile.dart';

class MockLogin extends Client{
  MockLogin(this.trusted);
  final Set<String> trusted;
  @override
  Future<void> open(String address)async{}
  @override
  Future<bool> login(String username,String password,{String? otp})async{
    if(otp==null)return trusted.contains(deviceId);
    if(otp!='123456')throw StateError('Rejected');
    if(verification(otp)['isTrustedDevice']==true)trusted.add(deviceId);
    return true;
  }
  @override
  Future<Json?> read(String method)async=>demoData[methods.keys.firstWhere((k)=>methods[k]==method)];
}

void main(){
  late Directory dir;
  late Profiles p;
  setUp((){dir=Directory.systemTemp.createTempSync();p=Profiles(dir);});
  tearDown(()=>dir.deleteSync(recursive:true));
  test('scoped trust and legacy records',(){
    final c=Client();
    expect(c.verification('123456')['isTrustedDevice'],false);
    p.save('device','sample','');
    expect(p.trustedId('device','sample'),isNull);
    p.save('device','sample','',did:c.deviceId);
    expect(p.trustedId('https://device.fnos.net/','sample'),c.deviceId);
    expect(p.trustedId('device','another'),isNull);
    expect(p.trustedId('https://device.fnos.net:4433','sample'),isNull);
    expect(p.trustedId('other','sample'),isNull);
    if(!Platform.isWindows)expect(p.file.statSync().mode&63,0);
    expect(()=>p.save('device','sample','',did:'bad'),throwsFormatException);
    p.clear();
    expect(p.trustedId('device','sample'),isNull);
    c.close();
  });
  for(final width in [640.0,720.0,1024.0]){
    testWidgets('trust only after OTP and handle revocation $width',(t)async{
      t.view.devicePixelRatio=1;t.view.physicalSize=Size(width,width==640?480:width==720?720:768);
      addTearDown((){t.view.resetDevicePixelRatio();t.view.resetPhysicalSize();});
      final trusted=<String>{};
      await t.pumpWidget(MaterialApp(home:Home(profileStore:p,createClient:()=>MockLogin(trusted))));
      Future<void> tap(String label)async{
        final f=find.text(label);await t.ensureVisible(f);await t.pumpAndSettle();await t.tap(f);await t.pumpAndSettle();
      }
      Future<void> login()async{
        await t.enterText(find.byType(TextField).at(2),'sample');
        await tap('登录');
      }
      await t.enterText(find.byType(TextField).first,'device');
      await t.enterText(find.byType(TextField).at(1),'sample');
      await login();
      await tap('信任当前设备');
      expect(p.load(),isNull);
      await t.enterText(find.byType(TextField),'123456');await tap('验证');
      expect(trusted.single,p.load()!['did']);
      expect(p.load()!['password'],'');
      await tap('断开连接');await login();
      expect(find.text('信任当前设备'),findsNothing);
      await tap('断开连接');trusted.clear();await login();
      expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,false);
      await t.enterText(find.byType(TextField),'123456');await tap('验证');
      expect(p.load()!['did'],isNull);
      await tap('断开连接');
      expect(t.takeException(),isNull);
    });
  }
}
