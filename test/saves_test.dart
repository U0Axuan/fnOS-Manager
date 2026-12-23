import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/saves.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
  test('platform and save categories',(){
    expect(platformOf('demo.GbA'),'GBA');
    expect(platformOf('x.exe'),isNull);
    expect(saveName('test.state.auto'),isTrue);
    expect(saveName('../escape.sav'),isFalse);
    expect(parseBackup('fnsv1-bad-file.sav'),isNull);
    expect(parseBackup('fnsv1-1700000000000-${"a"*64}-../x.sav'),isNull);
  });
  test('snapshot roundtrip preserves existing progress and rejects corruption',()async{
    final dir=await Directory.systemTemp.createTemp();
    addTearDown(()=>dir.delete(recursive:true));
    final original=await File('${dir.path}/游戏.sav').writeAsBytes([1,2,3]);
    final time=DateTime.utc(2026,1,2);
    final plan=await snapshotSave(original,await dir.createTemp(),'vol1/1/saves',time);
    final version=parseBackup(plan.argument)!;
    expect(plan.request()['overwrite'],0);
    expect(version.original,'游戏.sav');
    expect(version.time.toUtc(),time);
    expect(backupName(version.original,version.digest,time.add(const Duration(seconds:1))),isNot(plan.argument));
    await original.writeAsBytes([4,5,6]);
    final copy=await Transfer().save(verified(plan.local!.openRead(),version.digest),dir,version.original,3,(_,_) {});
    expect(await copy.readAsBytes(),[1,2,3]);
    expect(await original.readAsBytes(),[4,5,6]);
    expect(copy.path,isNot(original.path));
    final count=dir.listSync().length;
    await expectLater(Transfer().save(verified(Stream.value([1,0,3]),version.digest),dir,version.original,3,(_,_){}),throwsA(isA<FileProblem>()));
    expect(dir.listSync().length,count);
  });
  test('empty snapshot and unsupported extension refused',()async{
    final dir=await Directory.systemTemp.createTemp();
    addTearDown(()=>dir.delete(recursive:true));
    final empty=await File('${dir.path}/empty.srm').create();
    await expectLater(snapshotSave(empty,dir,'vol1/1/saves',DateTime.now()),throwsA(isA<FileProblem>()));
    expect(()=>backupName('test.exe','a'*64,DateTime.now()),throwsA(isA<FileProblem>()));
  });
}
