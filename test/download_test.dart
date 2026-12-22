import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
 test('local transfer streams binary bytes and refuses redirects and error pages',()async{
   // The production client checks HTTPS and origin in fileLink before fetch.
   final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
   final dir=await Directory.systemTemp.createTemp();
   addTearDown(()async{
     await server.close(force:true);
     await dir.delete(recursive:true);
   });
   final chunk=List<int>.generate(65536,(i)=>i%256);
   var seen=0;
   server.listen((r)async{
     seen++;
     final out=r.response;
     switch(r.uri.path){
       case '/redirect':
         out.statusCode=302;
         out.headers.set('Location','/data');
         break;
       case '/login':
         out.headers.contentType=ContentType.html;
         out.write('sign in');
         break;
       default:
         out.contentLength=chunk.length*32;
         for(int i=0;i<32;i++){out.add(chunk);await out.flush();}
     }
     await out.close();
   });
   const item=NasItem('data.bin','vol1/1/data.bin',false,2097152);
   int bytes=0;
   Future<File> get(String path)=>Transfer().fetch(
     Uri.http('127.0.0.1:${server.port}',path),item,dir,(n,total){bytes=n;});
   final saved=await get('/data');
   expect(bytes,item.size);
   expect(await saved.length(),bytes);
   expect((await saved.readAsBytes()).last,255);
   await expectLater(get('/redirect'),throwsA(isA<FileProblem>()));
   await expectLater(get('/login'),throwsA(isA<FileProblem>()));
   expect(seen,3);
   expect(dir.listSync().length,1);
 });
}
