import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/transfer.dart';
import 'package:fnos_manager/file_ops.dart';

void main(){
  for(final changed in [false,true]){
    test('range recovery validates identity changed=$changed',()async{
      final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
      addTearDown(()=>server.close(force:true));
      int attempts=0;
      server.listen((req)async{
        final out=req.response;
        out.headers.set('ETag',changed&&attempts>0?'"b"':'"a"');
        if(attempts++==0){
          out.add([1,2]);
        }else{
          expect(req.headers.value('range'),'bytes=2-');
          expect(req.headers.value('if-range'),'"a"');
          out.statusCode=206;
          out.headers.set('Content-Range','bytes 2-3/4');
          out.add([3,4]);
        }
        await out.close();
      });
      final stream=Transfer().read(Uri.http('127.0.0.1:${server.port}','/'),const NasItem('a','a',false,4));
      final result=stream.expand((chunk)=>chunk).toList();
      if(changed){await expectLater(result,throwsA(isA<FileProblem>()));}
      else{expect(await result,[1,2,3,4]);}
      expect(attempts,2);
    });
  }
  test('local multipart has exact payload and does not overwrite',()async{
    final dir=await Directory.systemTemp.createTemp();
    final file=await File('${dir.path}/a.txt').writeAsString('test-content');
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    final client=HttpClient();
    addTearDown(()async{client.close(force:true);await server.close(force:true);await dir.delete(recursive:true);});
    server.listen((req)async{
      expect(req.uri.path,'/upload');
      expect(req.headers.value('trim-overwrite'),'0');
      expect(req.headers.value('trim-path'),'/vol1/2/docs/a.txt.~%232');
      expect(await req.cast<List<int>>().transform(utf8.decoder).join(),contains('test-content'));
      req.response.write('{"result":"succ"}');
      await req.response.close();
    });
    final plan=FilePlan(Change.upload,'vol1/2/docs','a.txt',file,12,(await file.stat()).modified.millisecondsSinceEpoch);
    Future<void> attempt(Map result)=>sendLocal(client,Uri.http('127.0.0.1:${server.port}','/'),plan,result,'mock',(_)=>'mock',(_){});
    await expectLater(attempt({'skip':1}),throwsA(isA<FileProblem>()));
    await expectLater(attempt({'uploadName':'../escape'}),throwsA(isA<FileProblem>()));
    await attempt({'uploadName':'a.txt.~#2'});
  });
}
