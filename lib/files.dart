import 'local_picker.dart';
import 'file_ops.dart';
import 'preview.dart';
import 'keypad.dart';
import 'ui.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'client.dart';
import 'transfer.dart';
import 'metrics.dart';

class FilesPage extends StatefulWidget{
  const FilesPage({super.key,required this.client,required this.preview});
  final Client? client;
  final bool preview;
  @override
  State<FilesPage> createState()=>_FilesPageState();
}

class _FilesPageState extends State<FilesPage>{
  final trail=<NasItem>[];
  final sample=utf8.encode('fnOS Manager · offline example\n');
  List<NasItem> items=[];
  bool loading=false;
  String notice='',query='';
  Transfer? task;
  int received=0;
  int? total;
  String target='';
  String directory='';
  bool get locked=>loading||writing;
  void updateJobs(VoidCallback action){setState(action);changes.value++;}
  String get here=>trail.isEmpty?'':trail.last.path;
  NasItem? pending;
  bool moving=false;
  final waiting=<({NasItem file,String dir})>[];
  final history=<String>[];
  Transfer? viewing;
  final demoFolders=<String,List<NasItem>>{};
  bool writing=false;
  Future<void> previewFile(NasItem file)async{
    if(locked)return;
    final transfer=viewing=Transfer();
    setState((){loading=true;notice='';});
    try{
      if((file.size??0)>(imageFile(file.name)?8388608:524288))throw const FileProblem('预览上限为图片 8 MiB、文本 512 KiB');
      final body=await previewContent(file,widget.preview?Stream.value(sample):
        transfer.read(await widget.client!.downloadLink(file),file));
      if(!mounted)return;
      setState(()=>loading=false);
      await Navigator.push<void>(context,MaterialPageRoute(builder:(ctx)=>Actions(actions:{
        GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
          if(i.button==GizletButton.b)Navigator.pop(ctx);
          return null;
        })},child:Scaffold(appBar:AppBar(title:Text(file.name),actions:[
          IconButton(tooltip:'保存到本机',onPressed:()=>download(file),icon:const Icon(Icons.download))]),
          body:SafeArea(child:body)))));
    }catch(e){notice=e is FileProblem?e.message:'预览失败，请下载查看或检查 UTF-8 编码';}
    finally{viewing=null;if(mounted)setState(()=>loading=false);}
  }
  Future<String?> enter(String label,[String value=''])async{
    final input=TextEditingController(text:value);
    return showDialog<String>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,
      title:Text(label),content:TextField(controller:input,autofocus:!Platform.isLinux,
        decoration:InputDecoration(suffixIcon:IconButton(tooltip:'屏幕键盘',autofocus:Platform.isLinux,
          icon:const Icon(Icons.keyboard),onPressed:()async{
            final text=await showDialog<String>(context:ctx,builder:(_)=>Keypad(label,secret:false,numeric:false,initial:input.text));
            if(ctx.mounted&&text!=null)input.text=text;
          }))),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,input.text.trim()),child:const Text('下一步'))]));
  }
  Future<void> action(String op,[NasItem? source])async{
    if(locked)return;
    if(op=='复制'||op=='移动'){
      setState((){pending=source;moving=op=='移动';notice='请选择目标目录，再点粘贴';});return;
    }
    if(op=='粘贴'){source=pending;op=moving?'移动':'复制';}
    if(here.isEmpty){setState(()=>notice='请进入目标文件夹');return;}
    final plans=<FilePlan>[];
    String destination=here;
    String? name;
    try{
      if(op=='新建文件夹'||op=='重命名'){
        name=await enter(op,source?.name??'');
        if(name==null||!mounted)return;
        validName(name);
        plans.add(FilePlan(source==null?Change.mkdir:Change.rename,source?.path??here,name));
      }else if(op=='上传'){
        final home=Platform.environment[Platform.isWindows?'USERPROFILE':'HOME'];
        String? path=home==null||home.isEmpty?'':await Navigator.push<String>(context,
          MaterialPageRoute(builder:(_)=>LocalPicker(start:Directory(home))));
        if(!mounted)return;
        if(path=='')path=await enter('本地文件绝对路径');
        if(path==null||!mounted)return;
        final file=File(path);
        if(!file.isAbsolute||(Platform.isWindows&&!RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path))||
            await FileSystemEntity.type(path,followLinks:false)!=FileSystemEntityType.file){
          throw const FileProblem('请选择本机普通文件，不能使用链接');
        }
        final stat=await file.stat();
        name=file.uri.pathSegments.last;
        validName(name);
        plans.add(FilePlan(Change.upload,here,name,file,stat.size,stat.modified.millisecondsSinceEpoch));
      }else{
        if(source==null)return;
        name=source.name;
        if(op=='移入回收站'){
          destination='$here/$recycle';
          final bins=items.where((e)=>e.name==recycle);
          if(bins.isEmpty){plans.add(FilePlan(Change.mkdir,here,recycle));}
          else if(!bins.first.folder)throw const FileProblem('回收站目录与文件同名');
        }else if(op=='还原'){destination=parentOf(here);}
        plans.add(FilePlan(op=='复制'?Change.copy:Change.move,source.path,destination));
      }
      if(destination==here&&items.any((e)=>e.name.toLowerCase()==name!.toLowerCase())){
        throw const FileProblem('当前目录已有同名项目，请换一个名称或目录');
      }
      for(final p in plans){p.request();}
      if(!mounted)return;
      final description=[
        if(widget.preview)'离线演示，不写入设备',
        if(source!=null)'来源  ${source.path}',
        if(plans.last.local!=null)'来源  ${plans.last.local!.path} · ${capacity(plans.last.size!)}',
        '目标  $destination/$name',
        if(op=='移入回收站')'移动到当前目录的专用回收站，可进入该目录还原。不会永久删除。',
        if(plans.length>1)'将同时创建回收站目录。',
        if(plans.last.action==Change.move||op=='复制')'遇到同名项目保留两者。',
      ].join('\n');
      if(await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,
        title:Text('确认$op'),content:SelectableText(description),actions:[
          TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text('确认$op'))]))!=true||!mounted)return;
      setState((){writing=true;loading=true;notice='正在$op…';});
      for(final p in plans){
        if(!mounted)return;
        if(widget.preview){
          if(p.action==Change.upload){notice='离线演示不上传本机文件';return;}
          simulate(p);
        }else{
          if(p.action==Change.rename||p.action==Change.mkdir||p.action==Change.upload){
            final fresh=await widget.client!.folder(here);
            if(!mounted)return;
            if(fresh.any((f)=>f.name.toLowerCase()==p.argument.toLowerCase())){
              throw const FileProblem('目录已变化，操作已停止，请刷新');
            }
          }
          await widget.client!.changeFile(p,(n){
            if(mounted)setState(()=>notice='上传中  ${capacity(n)} / ${capacity(p.size!)}');
          });
        }
      }
      if(!mounted)return;
      setState((){loading=false;writing=false;pending=null;});
      await load([...trail]);
      if(notice.isEmpty)notice=widget.preview?'已模拟$op':'已提交$op，请核对目录';
    }catch(e){notice=e is FileProblem?e.message:'操作结果未确认，请刷新核对，勿重复提交';}
    finally{if(mounted)setState((){loading=false;writing=false;});}
  }
  void simulate(FilePlan p){
    if(p.action==Change.mkdir){
      demoFolders[p.path]!.add(NasItem(p.argument,'${p.path}/${p.argument}',true,null));return;
    }
    final from=demoFolders[parentOf(p.path)]!;
    final item=from.firstWhere((e)=>e.path==p.path);
    final target=p.action==Change.rename?parentOf(p.path):p.argument;
    final list=demoFolders.putIfAbsent(target,()=>[]);
    final name=p.action==Change.rename?p.argument:item.name;
    if(list.any((f)=>f.name==name))throw const FileProblem('同名项目已存在');
    void clone(NasItem f,String dir,String n){
      final next=NasItem(n,'$dir/$n',f.folder,f.size);
      demoFolders[dir]!.add(next);
      if(f.folder){
        demoFolders[next.path]=[];
        for(final row in demoFolders[f.path]??<NasItem>[]){clone(row,next.path,row.name);}
      }
    }
    clone(item,target,name);
    if(p.action!=Change.copy){
      from.remove(item);
      demoFolders.removeWhere((k,v)=>k==item.path||k.startsWith('${item.path}/'));
    }
  }

  @override
  void initState(){
    super.initState();
    final home=Platform.environment[Platform.isWindows?'USERPROFILE':'HOME'];
    if(home!=null&&home.isNotEmpty)directory=Directory('$home/Downloads/fnOS').absolute.path;
    if(widget.preview)demoFolders['vol1/1/demo']=[NasItem('示例文件.txt','vol1/1/demo/示例文件.txt',false,sample.length)];
    load([]);
  }
  @override
  void dispose(){viewing?.cancel();task?.cancel();changes.dispose();super.dispose();}
  String error(Object e)=>e is FileProblem?e.message:
    e is TimeoutException?'请求超时，请重试':
    e is SocketException?'网络中断，请重试':
    e is FileSystemException?'无法写入，请检查目录、权限和剩余空间':'请求失败，请重新登录或检查文件权限';
  Future<void> load(List<NasItem> next)async{
    if(locked)return;
    setState((){loading=true;notice='';});
    try{
      final list=widget.preview?
        (next.isEmpty?[const NasItem('示例目录','vol1/1/demo',true,null)]:[...demoFolders.putIfAbsent(next.last.path,()=>[])]):
        await widget.client!.folder(next.isEmpty?null:next.last.path);
      if(!mounted)return;
      trail..clear()..addAll(next);
      query='';
      items=list;
    }catch(e){notice=error(e);}
    finally{if(mounted)setState(()=>loading=false);}
  }
  void up(){
    if(!locked&&trail.isNotEmpty)load(trail.sublist(0,trail.length-1));
  }
  Future<void> download(NasItem file)async{
    if(locked)return;
    String path=directory;
    final selected=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      scrollable:true,title:Text(widget.preview?'保存离线示例':'下载到本机'),
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(file.name),const SizedBox(height:16),
        TextFormField(initialValue:directory,onChanged:(v)=>path=v,
          decoration:const InputDecoration(labelText:'保存文件夹（绝对路径）')),
        const SizedBox(height:10),const Text('同名文件自动编号，离开文件页将取消下载。')
      ]),
      actions:[TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,path.trim()),child:const Text('保存'))]));
    if(!mounted||selected==null||locked)return;
    if(selected.isEmpty||!Directory(selected).isAbsolute||
        (Platform.isWindows&&!RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(selected))){
      setState(()=>notice='请指定本机绝对路径');
      return;
    }
    directory=selected;
    updateJobs(()=>waiting.add((file:file,dir:selected)));
    pumpQueue();
  }
  Future<void> pumpQueue()async{
    if(task!=null||waiting.isEmpty||!mounted)return;
    final job=waiting.removeAt(0),transfer=Transfer();
    final file=job.file;
    updateJobs((){task=transfer;target=file.name;received=0;total=file.size;notice='';});
    void report(int n,int? length){
      if(mounted)updateJobs((){received=n;total=length;});
    }
    String result;
    try{
      final dir=Directory(job.dir);
      final saved=widget.preview?
        await transfer.save(Stream.value(sample),dir,file.name,file.size,report):
        await transfer.fetch(await widget.client!.downloadLink(file),file,dir,report);
      result='已保存到 ${saved.path}';
    }catch(e){result=transfer.cancelled?'已取消 ${file.name}':'${file.name} · ${error(e)}';}
    if(!mounted)return;
    updateJobs((){
      task=null;
      history.insert(0,result);
      if(history.length>30)history.removeLast();
      if(!loading)notice=result;
    });
    pumpQueue();
  }
  final changes=ValueNotifier<int>(0);
  void jobs()=>showDialog<void>(context:context,builder:(ctx)=>ValueListenableBuilder<int>(
    valueListenable:changes,builder:(_,v,child)=>AlertDialog(title:const Text('下载队列'),
    content:SizedBox(width:480,height:240,child:ListView(children:[
      if(task!=null)ListTile(title:Text(target),subtitle:Text('${task!.paused?"已暂停":"下载中"} · ${capacity(received)}'),
        trailing:Wrap(children:[
          IconButton(tooltip:task!.paused?'继续':'暂停',onPressed:()=>updateJobs((){
            if(task!.paused){task!.resume();}else{task!.pause();}
          }),icon:Icon(task!.paused?Icons.play_arrow:Icons.pause)),
          IconButton(tooltip:'取消下载',onPressed:task!.cancel,icon:const Icon(Icons.close))])),
      for(final job in waiting)ListTile(title:Text(job.file.name),subtitle:const Text('等待中'),
        trailing:IconButton(tooltip:'移出队列',onPressed:()=>updateJobs(()=>waiting.remove(job)),icon:const Icon(Icons.remove_circle_outline))),
      if(history.isEmpty&&task==null&&waiting.isEmpty)const Text('暂无下载任务'),
      for(final line in history)Padding(padding:const EdgeInsets.all(8),child:SelectableText(line)),
    ])),actions:[TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))])));
  @override
  Widget build(BuildContext context){
    final filtered=items.where((x)=>x.name.toLowerCase().contains(query)).toList();
    return Actions(actions:{
    GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
      if(i.button!=GizletButton.b)return null;
      if(locked)return true; if(trail.isEmpty){Navigator.maybePop(context);return true;}else{up();}
      return true;
    })
  },child:PopScope(canPop:!writing&&task==null,onPopInvokedWithResult:(popped,result)async{
    if(popped||writing||task==null)return;
    if(await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('离开并取消全部下载？'),actions:[
      TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx,false),child:const Text('继续下载')),
      TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('取消并离开'))]))==true&&context.mounted){
      waiting.clear();task?.cancel();Navigator.pop(context);
    }
  },child:Scaffold(
    appBar:AppBar(title:Text(widget.preview?'文件 · 离线预览':'我的文件'),actions:[
      IconButton(tooltip:'下载队列',onPressed:jobs,icon:Badge.count(count:waiting.length+(task==null?0:1),
        isLabelVisible:task!=null,child:const Icon(Icons.downloading))),
      if(here.isNotEmpty&&trail.last.name!=recycle)...[
        IconButton(tooltip:'新建文件夹',onPressed:locked?null:()=>action('新建文件夹'),icon:const Icon(Icons.create_new_folder_outlined)),
        IconButton(tooltip:'上传',onPressed:locked?null:()=>action('上传'),icon:const Icon(Icons.upload_file))],
      IconButton(tooltip:'刷新目录',onPressed:locked?null:()=>load([...trail]),icon:const Icon(Icons.refresh))]),
    body:Frame(Column(children:[
      const SizedBox(height:10),
      KeyedSubtree(key:ObjectKey(items),child:FilterBox('搜索当前目录',(v)=>setState(()=>query=v))),
      ListTile(leading:IconButton(tooltip:'上一级',onPressed:locked||trail.isEmpty?null:up,icon:const Icon(Icons.arrow_upward)),
        title:Text(['我的文件',...trail.map((x)=>x.name)].join(' / '),maxLines:2,overflow:TextOverflow.ellipsis),
        trailing:Text('${filtered.length} 项')),
      if(pending!=null)Row(children:[
        Expanded(child:Text('${moving?"移动":"复制"} · ${pending!.name}',maxLines:1,overflow:TextOverflow.ellipsis)),
        TextButton(onPressed:locked?null:()=>setState((){pending=null;notice='';}),child:const Text('取消')),
        FilledButton(onPressed:locked||here.isEmpty||trail.last.name==recycle?null:()=>action('粘贴'),child:const Text('粘贴'))]),
      if(loading)const LinearProgressIndicator(),
      if(notice.isNotEmpty)ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*.18),
        child:SingleChildScrollView(child:Notice(notice,selectable:true,error:!notice.startsWith('已')))),
      if(task!=null&&pending==null)ListTile(onTap:jobs,title:Text(target,maxLines:1,overflow:TextOverflow.ellipsis),
        subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${capacity(received)} / ${total==null?'未知':capacity(total!)}'),
          LinearProgressIndicator(value:(total??0)>0?received/total!:null)]),
        trailing:TextButton(onPressed:task!.cancel,child:const Text('取消下载'))),
      if(!loading&&filtered.isEmpty&&notice.isEmpty)Notice(query.isEmpty?'此目录为空':'没有匹配的文件，请更换关键词'),
      Expanded(child:Card(clipBehavior:Clip.antiAlias,child:ListView.separated(
        separatorBuilder:(_,index)=>const Divider(height:1,indent:66),
        key:ValueKey('${trail.isEmpty?'':trail.last.path}/$query'),
        itemCount:filtered.length,itemBuilder:(context,i){
          final f=filtered[i];
          return ListTile(autofocus:i==0,enabled:!locked&&f.path.isNotEmpty,
            leading:Mark(f.folder?Icons.folder:Icons.insert_drive_file_outlined),
            title:Text(f.name,maxLines:2,overflow:TextOverflow.ellipsis),
            subtitle:Text(f.path.isEmpty?'路径信息不完整':f.folder?'文件夹':f.size==null?'大小未知':capacity(f.size!)),
            trailing:Row(mainAxisSize:MainAxisSize.min,children:[
              if(!f.folder&&canPreview(f.name))IconButton(tooltip:'预览',onPressed:locked||f.path.isEmpty?null:()=>previewFile(f),icon:const Icon(Icons.visibility_outlined)),
              Icon(f.folder?Icons.chevron_right:Icons.download_outlined),
              if(here.isNotEmpty&&f.name!=recycle)PopupMenuButton<String>(tooltip:'文件操作',enabled:!locked&&f.path.isNotEmpty,
                onSelected:(op)=>action(op,f),itemBuilder:(_)=>[
                for(final op in trail.last.name==recycle?['还原']:['重命名','复制','移动','移入回收站'])PopupMenuItem(value:op,child:Text(op))]),
            ]),
            onTap:locked||f.path.isEmpty?null:(){if(f.folder){load([...trail,f]);}else{download(f);}});
        })))
    ]))
  )));
  }
}
