import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/saves.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
 test('nested saves and latest version comparison',()async{
   final dir=await Directory.systemTemp.createTemp();
   addTearDown(()=>dir.delete(recursive:true));
   await File('${dir.path}/foo/a.sav').create(recursive:true);
   await File('${dir.path}/foo/test.txt').create();
   expect(await scanSaves(dir),hasLength(1));
   final a=backupName('a.sav','a'*64,DateTime.utc(2025));
   final b=backupName('a.sav','b'*64,DateTime.utc(2026));
   final rows=[NasItem(a,a,false,3),NasItem(b,b,false,3)];
   expect(sameLatest(rows,a,3),false);expect(sameLatest(rows,b,3),true);
   expect(sameLatest(rows,b,4),false);
 });
}
