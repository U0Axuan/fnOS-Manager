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
  bool get locked=>loading||task!=null;
  @override
  void initState(){
    super.initState();
    final home=Platform.environment[Platform.isWindows?'USERPROFILE':'HOME'];
    if(home!=null&&home.isNotEmpty)directory=Directory('$home/Downloads/fnOS').absolute.path;
    load([]);
  }
  @override
  void dispose(){task?.cancel();super.dispose();}
  String error(Object e)=>e is FileProblem?e.message:
    e is TimeoutException?'请求超时，请重试':
    e is SocketException?'网络中断，请重试':
    e is FileSystemException?'无法写入，请检查目录、权限和剩余空间':'请求失败，请重新登录或检查文件权限';
  Future<void> load(List<NasItem> next)async{
    if(locked)return;
    setState((){loading=true;notice='';});
    try{
      final list=widget.preview?
        (next.isEmpty?[const NasItem('示例目录','demo',true,null)]:[NasItem('示例文件.txt','demo/sample',false,sample.length)]):
        await widget.client!.folder(next.isEmpty?null:next.last.path);
      if(!mounted)return;
      trail..clear()..addAll(next);
      if(items.isNotEmpty&&list!=items)query='';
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
    final transfer=Transfer();
    setState((){task=transfer;target=file.name;received=0;total=file.size;notice='';});
    void report(int n,int? length){
      if(mounted)setState((){received=n;total=length;});
    }
    try{
      final dir=Directory(directory);
      final saved=widget.preview?
        await transfer.save(Stream.value(sample),dir,file.name,file.size,report):
        await transfer.fetch(await widget.client!.downloadLink(file),file,dir,report);
      notice='已保存到 ${saved.path}';
    }catch(e){notice=transfer.cancelled?'下载已取消':error(e);}
    finally{if(mounted)setState(()=>task=null);}
  }
  @override
  Widget build(BuildContext context){
    final filtered=items.where((x)=>x.name.toLowerCase().contains(query)).toList();
    return Actions(actions:{
    GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
      if(i.button!=GizletButton.b)return null;
      if(task!=null){task!.cancel();}else if(trail.isEmpty){Navigator.pop(context);}else{up();}
      return true;
    })
  },child:Scaffold(
    appBar:AppBar(title:Text(widget.preview?'文件 · 离线预览':'我的文件'),actions:[
      IconButton(tooltip:'刷新目录',onPressed:locked?null:()=>load([...trail]),icon:const Icon(Icons.refresh))]),
    body:Frame(Column(children:[
      const SizedBox(height:10),
      KeyedSubtree(key:ObjectKey(items),child:FilterBox('搜索当前目录',(v)=>setState(()=>query=v))),
      ListTile(leading:IconButton(tooltip:'上一级',onPressed:locked||trail.isEmpty?null:up,icon:const Icon(Icons.arrow_upward)),
        title:Text(['我的文件',...trail.map((x)=>x.name)].join(' / '),maxLines:2,overflow:TextOverflow.ellipsis),
        trailing:Text('${filtered.length} 项')),
      if(loading)const LinearProgressIndicator(),
      if(notice.isNotEmpty)ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*.18),
        child:SingleChildScrollView(child:Notice(notice,selectable:true,error:!notice.startsWith('已')))),
      if(task!=null)ListTile(title:Text(target,maxLines:1,overflow:TextOverflow.ellipsis),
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
            trailing:Icon(f.folder?Icons.chevron_right:Icons.download_outlined),
            onTap:locked||f.path.isEmpty?null:(){if(f.folder){load([...trail,f]);}else{download(f);}});
        })))
    ]))
  ));
  }
}
