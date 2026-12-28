import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'client.dart';
import 'file_ops.dart';
import 'metrics.dart';
import 'transfer.dart';

class Job{
  Job(this.file,this.dir):id=base64UrlEncode(randomBytes(18));
  final NasItem file;
  final String dir;
  String id;
  String? tag;
  bool held=false;
  File get part=>File('$dir/.fnos-$id.part');
  Map toMap()=>{'path':file.path,'dir':dir,'size':file.size,'id':id,'etag':tag};
  static Job? parse(Map m){
    final path=m['path'],dir=m['dir'],id=m['id'],size=m['size'];
    if(path is! String||!validRemote(path)||dir is! String||!Directory(dir).isAbsolute||
      id is! String||!RegExp(r'^[a-zA-Z0-9_-]{24}$').hasMatch(id)||size!=null&&size is! int)return null;
    return Job(NasItem(path.split('/').last,path,false,size as int?),dir)
      ..id=id..tag=m['etag'] as String?
      ..held=true;
  }
}
File jobIndex(Directory root,String address,String user)=>File('${root.path}/tasks-${sha256.convert(utf8.encode(jsonEncode([origin(address),user])))}.json');

class Downloads extends ChangeNotifier{
  Downloads(this.client,[this.index]){
    try{
      final f=index;
      if(f==null||!f.existsSync()||f.lengthSync()>2097152)return;
      final record=jsonDecode(f.readAsStringSync());
      directory=record['directory'] as String? ?? '';
      for(final key in ['recent','pinned']){
        (key=='recent'?recent:pinned).addAll((record[key] as List).whereType<String>().where(validRemote).take(50));
      }
      for(final m in (record['jobs'] as List).whereType<Map>().take(100)){
        final job=Job.parse(m);
        if(job!=null)queue.add(job);
      }
    }catch(_){events.add('无法读取上次的任务记录');}
  }
  final Client? client;
  final File? index;
  final queue=<Job>[];
  final events=<String>[],recent=<String>[],pinned=<String>[];
  String directory='';
  Transfer? active;
  Job? current;
  bool closed=false;
  int unread=0;
  int bytes=0;
  bool get running=>active!=null;
  void log(String line){
    if(closed)return;
    unread++;
    events.insert(0,'${DateTime.now().toString().substring(11,19)}  $line');
    if(events.length>50)events.removeLast();
    notifyListeners();
  }
  void write(){
    if(closed||index==null)return;
    try{
      final f=index!;
      f.parent.createSync(recursive:true);
      final tmp=File('${f.path}.tmp');
      tmp.writeAsStringSync(jsonEncode({'jobs':queue.map((j)=>j.toMap()).toList(),'directory':directory,
        'recent':recent,'pinned':pinned}),flush:true);
      tmp.renameSync(f.path);
    }catch(_){log('无法在本机保存任务记录');}
  }
  void visit(String path,{bool pin=false}){
    if(!validRemote(path))return;
    final items=pin?pinned:recent;
    final was=items.remove(path);
    if(!pin||!was)items.insert(0,path);
    if(items.length>(pin?50:10))items.removeLast();
    write();
  }
  void add(NasItem f,String dir){
    if(closed||queue.length>=100||!Directory(dir).isAbsolute||!validRemote(f.path)||
      queue.any((j)=>j.file.path==f.path&&j.dir==dir))throw const FileProblem('任务已存在、队列已满或路径无效');
    directory=dir;
    queue.add(Job(f,dir));write();notifyListeners();pump();
  }
  void seen(){unread=0;notifyListeners();}
  void toggle(){if(active?.paused==true){active?.resume();}else{active?.pause();}notifyListeners();}
  void remove(Job job){
    if(job==current){active?.cancel();return;}
    queue.remove(job);discard(job);write();notifyListeners();
  }
  void discard(Job job){
    try{if(FileSystemEntity.typeSync(job.part.path,followLinks:false)==FileSystemEntityType.file)job.part.deleteSync();}catch(_){log('请手动清理未完成的临时文件');}
  }
  void start(Job job,{bool restart=false}){
    if(job==current||closed)return;
    if(restart){discard(job);job.tag=null;job.id=base64UrlEncode(randomBytes(18));}
    job.held=false;write();notifyListeners();pump();
  }
  Future<void> pump()async{
    if(running||closed)return;
    final j=queue.where((v)=>!v.held).firstOrNull;
    if(j==null)return;
    current=j;bytes=0;
    final t=active=Transfer();
    notifyListeners();
    void report(int n,int? total){if(!closed){bytes=n;notifyListeners();}}
    try{
      final file=j.file;
      final uri=client==null?null:await client!.downloadLink(file);
      t.check();
      int start=0;
      if(j.part.existsSync()){
        start=j.part.lengthSync();
        if(start==0||file.size==null||j.tag==null||start>=file.size!){
          discard(j);start=0;j.tag=null;
        }
      }
      report(start,file.size);
      final stream=uri==null?Stream<List<int>>.value(utf8.encode('fnOS Manager · offline example\n')):
        t.read(uri,file,offset:start,tag:j.tag,onTag:(v){j.tag=v;write();});
      final result=await t.save(stream,Directory(j.dir),file.name,file.size,report,checkpoint:j.part,start:start);
      queue.remove(j);log('下载完成 · ${result.path}');
    }catch(e){
      if(closed)return;
      if(t.cancelled){discard(j);queue.remove(j);log('已取消 · ${j.file.name}');}
      else{j.held=true;log('${j.file.name} · ${e is FileProblem?e.message:"传输中断，请检查连接和本机空间"}');}
    }finally{
      active=null;current=null;
      if(!closed){write();notifyListeners();pump();}
    }
  }
  @override
  void dispose(){
    write();closed=true;active?.cancel();
    if(index==null){for(final j in queue){discard(j);}}
    super.dispose();
  }
}

Future<void> showJobs(BuildContext context,Downloads store)async{
 store.seen();
 await showDialog<void>(context:context,builder:(ctx)=>
 ListenableBuilder(listenable:store,builder:(_,child)=>AlertDialog(
  title:Text('任务与消息 · ${store.queue.length}'),content:SizedBox(width:520,height:260,child:ListView(children:[
   if(store.queue.isEmpty&&store.events.isEmpty)const Text('暂无任务或消息'),
   for(final j in store.queue)ListTile(title:Text(j.file.name,maxLines:1,overflow:TextOverflow.ellipsis),
    subtitle:Text(j==store.current?'${capacity(store.bytes)} / ${j.file.size==null?"未知":capacity(j.file.size!)}':j.held?'待恢复 · ${j.dir}':'等待中'),
    trailing:Wrap(children:[
     if(j==store.current&&store.active!=null)IconButton(tooltip:store.active!.paused?'继续':'暂停',
       onPressed:()=>store.toggle(),icon:Icon(store.active!.paused?Icons.play_arrow:Icons.pause)),
     if(j.held)...[
       IconButton(tooltip:'恢复下载',onPressed:()=>store.start(j),icon:const Icon(Icons.play_arrow)),
       IconButton(tooltip:'从头下载',onPressed:()=>store.start(j,restart:true),icon:const Icon(Icons.replay))],
     IconButton(tooltip:'取消下载',onPressed:()=>store.remove(j),icon:const Icon(Icons.close)),
    ])),
   for(final line in store.events)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:SelectableText(line)),
  ])),actions:[TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))])));
}
