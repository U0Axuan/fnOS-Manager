import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/jobs.dart';
import 'package:fnos_manager/transfer.dart';

void main(){
  test('checkpoint reopens held and validates range after restart',()async{
    final dir=await Directory.systemTemp.createTemp();
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    addTearDown(()async{await server.close(force:true);await dir.delete(recursive:true);});
    final f=jobIndex(dir,'test','user');
    final a=Downloads(null,f);
    a.visit('vol1/1/roms',pin:true);
    const item=NasItem('data','vol1/1/data',false,4);
    final j=Job(item,dir.path)..tag='"version"';
    a.queue.add(j);
    await j.part.writeAsBytes([1,2]);
    a.dispose();
    final b=Downloads(null,f);
    final restored=b.queue.single;
    expect(restored.held,true);
    expect(b.pinned.single,'vol1/1/roms');
    expect(jobIndex(dir,'test','other').existsSync(),false);
    server.listen((req)async{
      expect(req.headers.value('range'),'bytes=2-');
      expect(req.headers.value('if-range'),'"version"');
      req.response.statusCode=206;
      req.response.headers..set('etag','"version"')..set('content-range','bytes 2-3/4');
      req.response.add([3,4]);await req.response.close();
    });
    final t=Transfer();
    final data=t.read(Uri.http('127.0.0.1:${server.port}','/'),item,offset:2,tag:restored.tag);
    final file=await t.save(data,dir,item.name,4,(_,_) {},checkpoint:restored.part,start:2);
    expect(await file.readAsBytes(),[1,2,3,4]);b.dispose();
  });
}
