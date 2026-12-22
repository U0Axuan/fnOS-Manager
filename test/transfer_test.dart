import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/files.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
 test('combine list frames, folder order and nested paths',(){
   final r=FolderReply();
   expect(r.add({'files':[{'name':'中文 1.txt','size':3,'uid':1,'v':2}]}),isNull);
   expect(r.add({'result':'doing','files':[{'name':'目录','dir':1,'v':1}]}),isNull);
   final list=entries(r.add({'result':'succ'})!,null,'4');
   expect(list.first.path,'vol1/4/目录');
   expect(list.last.path,'vol2/1/中文 1.txt');
   expect(entries({'files':[{'name':'x'}]},list.first.path,null).single.path,'vol1/4/目录/x');
   expect(()=>entries({'result':'fail','files':[]},null,null),throwsA(isA<FileProblem>()));
 });
 test('accept authorized relative links only on the same HTTPS origin',(){
   final base=Uri.parse('https://device.example:5667');
   expect(fileLink(base,{'download':[{'url':'/get?k=1'}]}).toString(),'https://device.example:5667/get?k=1');
   for(final link in ['https://other.example/a','//other.example/a','http://device.example:5667/a','https://device.example/a']){
     expect(()=>fileLink(base,{'url':link}),throwsA(isA<FileProblem>()));
   }
   expect(()=>fileLink(base,{'download':[{'errno':5,'url':'/data'}]}),throwsA(isA<FileProblem>()));
 });
 test('keep link across doing and success frames',(){
   final r=FolderReply();
   expect(r.add({'result':'doing','download':[{'url':'/ticket'}]}),isNull);
   expect(fileLink(Uri.parse('https://nas.example'),r.add({'result':'succ'})!).path,'/ticket');
 });
 test('reject path traversal and escape reserved names',(){
   for(final n in ['..','../a',r'..\a','a/b','']){
     expect(()=>localName(n),throwsA(isA<FileProblem>()));
   }
   expect(localName('CON.txt'),'_CON.txt');
 });
 test('save exact bytes without overwriting and remove interrupted transfers',()async{
   final dir=await Directory.systemTemp.createTemp();
   addTearDown(()=>dir.delete(recursive:true));
   Future<File> write(Transfer t,int n)=>t.save(Stream.fromIterable([[0,255],[1]]),dir,'测试.bin',n,(_,_) {});
   final a=await write(Transfer(),3);
   expect(await a.readAsBytes(),[0,255,1]);
   expect((await write(Transfer(),3)).path,endsWith('测试 (1).bin'));
   await expectLater(write(Transfer(),4),throwsA(isA<FileProblem>()));
   await expectLater(write(Transfer(),2),throwsA(isA<FileProblem>()));
   final task=Transfer();
   Stream<List<int>> chunks()async*{yield [1];task.cancel();yield [2];}
   await expectLater(task.save(chunks(),dir,'partial',2,(_,_){}),throwsA(isA<FileProblem>()));
   expect(dir.listSync().length,2);
 });
 for(final size in const [Size(640,480),Size(720,720),Size(1024,768)]){
   testWidgets('open directory and cancel save $size',(t)async{
     await t.binding.setSurfaceSize(size);
     addTearDown(()=>t.binding.setSurfaceSize(null));
     await t.pumpWidget(const MaterialApp(home:FilesPage(client:null,preview:true)));
     await t.tap(find.text('示例目录'));await t.pumpAndSettle();
     await t.tap(find.text('示例文件.txt'));await t.pumpAndSettle();
     await t.tap(find.text('取消'));await t.pumpAndSettle();
     await t.tap(find.byTooltip('上一级'));await t.pumpAndSettle();
     expect(find.text('示例目录'),findsOneWidget);
     expect(t.takeException(),isNull);
   });
 }
}
