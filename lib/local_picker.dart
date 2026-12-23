import 'saves.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'ui.dart';

class LocalPicker extends StatefulWidget{
  const LocalPicker({super.key,required this.start,this.directory=false,this.saves=false});
  final Directory start;
  final bool directory,saves;
  @override
  State<LocalPicker> createState()=>_LocalPickerState();
}
class _LocalPickerState extends State<LocalPicker>{
  late Directory dir=widget.start;
  List<FileSystemEntity> rows=[];
  String query='',error='';
  bool busy=false;
  @override
  void initState(){super.initState();load(dir);}
  Future<void> load(Directory next)async{
    if(busy)return;
    setState((){busy=true;error='';});
    try{
      final results=await next.list(followLinks:false).where((f)=>f is Directory||(!widget.directory&&f is File&&(!widget.saves||saveName(name(f))&&parseBackup(name(f))==null))).take(10001).toList();
      if(!mounted)return;
      if(results.length>10000){error='目录过大，请使用手动路径';return;}
      results.sort((a,b)=>(a is Directory)==(b is Directory)?a.path.toLowerCase().compareTo(b.path.toLowerCase()):a is Directory?-1:1);
      dir=next;rows=results;query='';
    }catch(_){error='无法打开该目录，请检查权限';}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String name(FileSystemEntity f)=>f.path.split(Platform.pathSeparator).last;
  @override
  Widget build(BuildContext context){
    final filtered=rows.where((f)=>name(f).toLowerCase().contains(query)).toList();
    return Actions(actions:{GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
      if(i.button==GizletButton.b){
        if(dir.path==widget.start.path||dir.parent.path==dir.path){Navigator.pop(context);}
        else{load(dir.parent);}
        return true;
      }
      return null;
    })},child:Scaffold(
      appBar:AppBar(title:Text(widget.directory?'选择保存目录':widget.saves?'选择本机存档':'选择本机文件'),actions:[
        if(widget.directory)FilledButton(onPressed:busy||error.isNotEmpty?null:()=>Navigator.pop(context,dir.path),child:const Text('保存到这里'))
        else if(!widget.saves)TextButton(onPressed:()=>Navigator.pop(context,''),child:const Text('手动路径'))]),
      body:Frame(Column(children:[
        const SizedBox(height:8),
        FilterBox('搜索本地目录', (s)=>setState(()=>query=s),key:ObjectKey(rows)),
        ListTile(leading:const Icon(Icons.arrow_upward),title:Text(dir.path,maxLines:2,overflow:TextOverflow.ellipsis),
          onTap:busy||dir.path==dir.parent.path?null:()=>load(dir.parent)),
        if(busy)const LinearProgressIndicator(),
        if(error.isNotEmpty)Notice(error,error:true),
        if(!busy&&filtered.isEmpty)Notice(widget.directory?'没有子目录，可保存到这里':'未找到可选文件'),
        Expanded(child:ListView.builder(key:ValueKey('${dir.path}/$query'),itemCount:filtered.length,itemBuilder:(_,i){
          final f=filtered[i];
          return ListTile(autofocus:i==0,leading:Icon(f is Directory?Icons.folder:Icons.insert_drive_file_outlined),
            title:Text(name(f),maxLines:2,overflow:TextOverflow.ellipsis),
            onTap:busy?null:(){if(f is Directory){load(f);}else{Navigator.pop(context,f.path);}});
        }))
      ]))));
  }
}
