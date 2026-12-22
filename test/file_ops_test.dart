import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/file_ops.dart';
import 'package:fnos_manager/files.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
 const root='vol1/1000/docs';
 test('validated path and no overwrite',(){
   expect(const FilePlan(Change.mkdir,root,'ok').request()['path'],'/$root/ok');
   for(final s in ['..','a/b','a\\b','\n','']){
     expect(()=>FilePlan(Change.rename,'$root/a',s).request(),throwsA(isA<FileProblem>()));
   }
   for(final op in [Change.copy,Change.move]){
     expect(()=>FilePlan(op,root,'$root/sub').request(),throwsA(isA<FileProblem>()));
     final r=FilePlan(op,'$root/a','$root/$recycle').request();
     expect(r['overwrite'],2);
     expect(r['req'],op==Change.move?'file.mv':'file.cp');
   }
   expect(FilePlan(Change.upload,root,'a',File('a'),10,1).request()['overwrite'],0);
 });
 test('pause resume and cancel while paused',()async{
   final t=Transfer()..pause();
   bool progressed=false;
   final wait=t.ready().then((_){progressed=true;});
   await Future<void>.delayed(Duration.zero);expect(progressed,false);
   t.resume();await wait;expect(progressed,true);
   t.pause();final stopped=t.ready();t.cancel();
   await expectLater(stopped,throwsA(isA<FileProblem>()));
 });
 testWidgets('preview and reversible recycle without a server',(t)async{
   await t.pumpWidget(const MaterialApp(home:FilesPage(client:null,preview:true)));
   Future<void> tap(Finder f)async{await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();}
   await tap(find.text('示例目录'));
   await tap(find.byTooltip('预览'));
   expect(find.textContaining('offline example'),findsOneWidget);
   await t.pageBack();await t.pumpAndSettle();
   await tap(find.byTooltip('文件操作'));await tap(find.text('移入回收站'));
   await tap(find.text('取消'));expect(find.text('示例文件.txt'),findsOneWidget);
   await tap(find.byTooltip('文件操作'));await tap(find.text('移入回收站'));
   await tap(find.text('确认移入回收站').last);
   expect(find.text('示例文件.txt'),findsNothing);
   await tap(find.text(recycle));
   await tap(find.byTooltip('文件操作'));await tap(find.text('还原'));
   await tap(find.text('确认还原').last);
   await tap(find.byTooltip('上一级'));
   expect(find.text('示例文件.txt'),findsOneWidget);
 });
}
