import 'dock.dart';
import 'jobs.dart';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'client.dart';
import 'file_ops.dart';
import 'local_picker.dart';
import 'metrics.dart';
import 'profile.dart';
import 'saves.dart';
import 'transfer.dart';
import 'ui.dart';

class GamesPage extends StatefulWidget{
  const GamesPage({super.key,this.downloads,required this.client,required this.profiles,required this.account});
  final Downloads? downloads;
  final Client? client;
  final Profiles profiles;
  final String account;
  @override
  State<GamesPage> createState()=>_GamesPageState();
}

class _GamesPageState extends State<GamesPage>{
  final pins=<String>{};
  final trail=<NasItem>[];
  List<NasItem> items=[];
  String tab='游戏',query='',filter='全部',status='';
  bool busy=false;
  Transfer? transfer;
  double? progress;
  Directory? lastDir,lastSaveDir,lastSource;
  bool get demo=>widget.client==null;
  String get here=>trail.isEmpty?'':trail.last.path;
  File get bookmarks{
    final key=sha256.convert(utf8.encode(jsonEncode([widget.client!.base.origin,widget.account])));
    return File('${widget.profiles.file.parent.path}/games-$key.json');
  }
  @override
  void initState(){
    super.initState();
    if(!demo){
      try{
        final f=bookmarks;
        if(f.existsSync()&&f.lengthSync()<512*1024){
          pins.addAll((jsonDecode(f.readAsStringSync()) as List).whereType<String>().where(validRemote).take(100));
        }
      }catch(_){status='收藏读取失败';}
    }
    load([]);
  }
  @override
  void dispose(){transfer?.cancel();super.dispose();}
  void pin(){
    if(busy||here.isEmpty)return;
    setState((){
      final old=pins.contains(here);
      if(!old&&pins.length>=100){status='最多收藏 100 个目录';return;}
      if(old){pins.remove(here);}else{pins.add(here);}
      try{
        if(!demo){
          final f=bookmarks;
          f.parent.createSync(recursive:true);
          final tmp=File('${f.path}.tmp');
          tmp.writeAsStringSync(jsonEncode(pins.toList()),flush:true);
          tmp.renameSync(f.path);
        }
        status=old?'已取消收藏':'已收藏，点击顶栏星标列表可快速进入';
      }catch(_){status='本机无法保存，收藏仅当前页面有效';}
    });
  }
  Future<void> favorites()async{
    final selected=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('收藏目录'),content:SizedBox(width:460,height:180,child:pins.isEmpty?
        const Text('进入 NAS 目录后，点星标收藏'):ListView(children:[
          for(final path in pins)ListTile(title:Text(path),onTap:()=>Navigator.pop(ctx,path))
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))]));
    if(!mounted||selected==null)return;
    final parts=selected.split('/');
    await load([for(int i=2;i<parts.length;i++)NasItem(parts[i],parts.take(i+1).join('/'),true,null)]);
  }
  List<NasItem> examples(String path){
    if(path.isEmpty)return [const NasItem('游戏库','vol1/1/games',true,null)];
    final stamp=DateTime.utc(2026,1,1);
    final name=backupName('星轨.sav',sha256.convert([1,2,3]).toString(),stamp);
    return [for(final f in ['星轨.gba','雨林探险.sfc','远航.gb','星轨.sav',name])
      NasItem(f,'$path/$f',false,f==name?3:saveName(f)?32768:4194304)];
  }
  Future<void> load(List<NasItem> next,{String message=''})async{
    if(busy)return;
    final path=next.isEmpty?'':next.last.path;
    setState((){busy=true;status='';progress=null;});
    try{
      final list=demo?examples(path):await widget.client!.folder(path.isEmpty?null:path);
      if(!mounted)return;
      trail..clear()..addAll(next);
      items=list;query='';filter='全部';status=message;
    }catch(_){status='无法读取游戏目录，请检查权限或连接';}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void back(){
    if(busy)return;
    if(trail.isEmpty){Navigator.pop(context);}else{load(trail.sublist(0,trail.length-1));}
  }
  void switchTab(String value){
    if(busy||value==tab)return;
    setState((){tab=value;query='';filter='全部';status='';});
  }
  Future<bool> confirm(String title,String body,String action)async{
    return await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      scrollable:true,title:Text(title),content:Text(body),actions:[
        TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(action))]))==true;
  }
  Future<String?> choose(bool directory)async{
    final home=Platform.environment[Platform.isWindows?'USERPROFILE':'HOME'];
    if(home==null||home.isEmpty){setState(()=>status='本机用户目录不可用');return null;}
    final previous=directory?(tab=='存档'?lastSaveDir:lastDir):lastSource;
    final start=previous!=null&&previous.existsSync()?previous:Directory(home);
    return Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>LocalPicker(
      start:start,directory:directory,saves:!directory)));
  }
  Future<void> batch()async{
    if(busy||here.isEmpty)return;
    if(demo){await confirm('目录增量备份','选择本机存档目录，逐个对比最近版本。演示模式不会读取本机文件。','知道了');return;}
    final path=await choose(true);
    if(!mounted||path==null)return;
    setState((){busy=true;status='扫描存档目录…';progress=null;});
    int sent=0,skipped=0;
    String message='';
    try{
      final files=await scanSaves(Directory(path));
      if(files.isEmpty)throw const FileProblem('没有支持的存档文件');
      if(!mounted)return;
      if(!await confirm('备份 ${files.length} 个候选存档','请退出游戏。将对比 NAS 中同路径的最近版本。变更逐项确认，取消将停止后续操作。\n$path\n→ $here','开始对比'))return;
      for(final file in files){
        if(!mounted)return;
        final relative=file.path.substring(path.length).split(Platform.pathSeparator).where((v)=>v.isNotEmpty).toList();
        String parent=here;
        var rows=await widget.client!.folder(parent);
        for(final folder in relative.take(relative.length-1)){
          validName(folder);
          if(!rows.any((r)=>r.folder&&r.name==folder)){
            if(!mounted||!await confirm('新建备份子目录','$parent/$folder','确认新建')||!mounted)throw const FileProblem('已停止');
            await widget.client!.changeFile(FilePlan(Change.mkdir,parent,folder),(_,_) {});
          }
          parent='$parent/$folder';
          rows=await widget.client!.folder(parent);
        }
        final temp=await Directory.systemTemp.createTemp('fnos-batch-');
        try{
          final plan=await snapshotSave(file,temp,parent,DateTime.now());
          if(sameLatest(rows,plan.argument,plan.size!)){skipped++;continue;}
          if(!mounted||!await confirm('上传存档新版本','${file.path}\n→ $parent\n${capacity(plan.size!)}','确认上传')||!mounted)throw const FileProblem('已停止');
          await widget.client!.changeFile(plan,(n){
            if(mounted)setState((){progress=n/plan.size!;status='正在备份 ${relative.last}';});
          });
          sent++;
        }finally{await temp.delete(recursive:true);}
      }
    }catch(e){message=e is FileProblem?e.message:'目录备份中断，请刷新核对';}
    finally{
      if(mounted){
        setState((){busy=false;progress=null;});
        final result='备份 $sent 项 · 未变更 $skipped 项  $message';
        widget.downloads?.log(result);
        await load([...trail],message:result);
      }
    }
  }
  Future<void> backup()async{
    if(busy||here.isEmpty)return;
    if(demo){
      await confirm('备份存档','模拟备份 · 星轨.sav\n每次保留新版本，离线体验不会读写文件。','知道了');return;
    }
    final path=await choose(false);
    if(!mounted||path==null)return;
    final file=File(path);
    if(!saveName(file.uri.pathSegments.last)||parseBackup(file.uri.pathSegments.last)!=null){
      setState(()=>status='请选择原始存档，例如 .sav、.srm、.state、.dsv、.mcr 或 .dat');return;
    }
    if(!await confirm('备份存档','请先退出游戏。将此文件作为新版本上传，已有备份不变。\n\n本机  $path\nNAS  $here\n\n备份以普通文件保存，目录内其他用户可能有权读取。','确认上传')||!mounted)return;
    setState((){busy=true;lastSource=file.parent;progress=null;status='正在生成存档快照';});
    Directory? temp;
    bool done=false;
    try{
      temp=await Directory.systemTemp.createTemp('fnos-save-');
      final plan=await snapshotSave(file,temp,here,DateTime.now());
      if(!mounted)return;
      await widget.client!.changeFile(plan,(n){
        if(mounted)setState((){progress=n/plan.size!;status='正在备份 · ${capacity(n)}';});
      });
      done=true;
    }catch(e){status=e is FileProblem?e.message:'备份结果未确认，请刷新目录核对';}
    finally{
      try{await temp?.delete(recursive:true);}catch(_){status='本机临时快照未能清理';done=false;}
      if(mounted)setState((){busy=false;progress=null;});
    }
    if(done&&mounted){
      widget.downloads?.log('存档备份完成');
      switchTab('存档');
      await load([...trail],message:'已备份，NAS 目录已核对文件大小');
    }
  }
  Future<void> download(NasItem item)async{
    if(busy)return;
    final version=parseBackup(item.name);
    final title=version==null?'下载到本机':'恢复存档';
    if(demo){
      await confirm(title,'模拟演示 · ${version?.original??item.name}\n离线体验不会写入本机。','知道了');return;
    }
    final path=await choose(true);
    if(path==null||!mounted)return;
    final dir=Directory(path);
    final name=version?.original??item.name;
    if(!await confirm(title,'NAS  ${item.path}\n\n本机  $path${Platform.pathSeparator}$name\n\n${version==null?"":"校验通过后保存。"}同名文件自动编号，不覆盖原文件。','确认保存')||!mounted)return;
    if(version==null&&widget.downloads!=null){
      try{
        widget.downloads!.add(item,path);
        setState((){lastDir=dir;status='已加入后台下载队列';});
      }catch(e){setState(()=>status='请检查下载队列和保存目录');}
      return;
    }
    final active=Transfer();
    setState((){busy=true;transfer=active;if(tab=='存档'){lastSaveDir=dir;}else{lastDir=dir;}status='正在获取下载地址';progress=null;});
    try{
      final uri=await widget.client!.downloadLink(item);
      void report(int n,int? size){
        if(mounted)setState((){status='${capacity(n)} / ${size==null?"未知":capacity(size)}';progress=size!=null&&size>0?n/size:null;});
      }
      final saved=version==null?await active.fetch(uri,item,dir,report):
        await active.save(verified(active.read(uri,item),version.digest),dir,name,item.size,report);
      status='${version==null?"已下载":"已校验并恢复"} · ${saved.path}';
    }catch(e){status=active.cancelled?'已取消':e is FileProblem?e.message:'保存失败，请检查目录权限、空间和连接';}
    finally{if(mounted)setState((){busy=false;progress=null;transfer=null;});}
  }
  @override
  Widget build(BuildContext context){
    final available=items.where((e)=>!e.folder).map((e)=>platformOf(e.name)).whereType<String>().toSet();
    final folders=items.where((e)=>e.folder&&e.name!=recycle);
    final files=items.where((e)=>!e.folder&&(tab=='存档'?saveName(e.name):
        platformOf(e.name)!=null&&(filter=='全部'||platformOf(e.name)==filter))).toList();
    if(tab=='存档')files.sort((a,b)=>b.name.compareTo(a.name));
    final list=[...folders,...files].where((e)=>e.name.toLowerCase().contains(query)).toList();
    return Actions(actions:{
      GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
      if(Dock.shoulder(context,i.button))return true;
        if(busy)return true;
        if(i.button==GizletButton.b){back();return true;}
        if(i.button==GizletButton.x){switchTab(tab=='游戏'?'存档':'游戏');return true;}
        return null;
      })
    },child:PopScope(canPop:!busy,child:Scaffold(
      appBar:AppBar(title:Text(demo?'游戏资源 · 离线':'游戏资源'),actions:[
        if(widget.downloads!=null)IconButton(tooltip:'任务与消息',onPressed:()=>showJobs(context,widget.downloads!),icon:const Icon(Icons.downloading)),
        IconButton(tooltip:'收藏目录',onPressed:busy?null:favorites,icon:const Icon(Icons.bookmarks_outlined)),
        IconButton(tooltip:pins.contains(here)?'取消收藏':'收藏当前目录',onPressed:busy||here.isEmpty?null:pin,
          icon:Icon(pins.contains(here)?Icons.star:Icons.star_border)),
        IconButton(tooltip:'刷新游戏库',onPressed:busy?null:()=>load([...trail]),icon:const Icon(Icons.refresh))]),
      body:Frame(Column(children:[
        const SizedBox(height:6),
        Row(children:[
          IconButton(tooltip:'上一级',onPressed:busy||here.isEmpty?null:back,icon:const Icon(Icons.arrow_upward)),
          Expanded(child:Text(['我的文件',...trail.map((f)=>f.name)].join(' / '),overflow:TextOverflow.ellipsis)),
          if(tab=='存档')IconButton(tooltip:'目录增量备份',onPressed:busy||here.isEmpty?null:batch,icon:const Icon(Icons.create_new_folder_outlined)),
          if(tab=='存档')FilledButton.icon(onPressed:busy||here.isEmpty?null:backup,icon:const Icon(Icons.cloud_upload_outlined),label:const Text('备份存档')),
        ]),
        Row(children:[
          for(final k in ['游戏','存档'])Padding(padding:const EdgeInsets.only(right:6),child:
            ChoiceChip(label:Text(k),selected:k==tab,onSelected:busy?null:(_)=>switchTab(k))),
          if(tab=='游戏')PopupMenuButton<String>(enabled:!busy,tooltip:'平台筛选',onSelected:(s)=>setState(()=>filter=s),
            itemBuilder:(_)=>[for(final v in ['全部',...available])PopupMenuItem(value:v,child:Text(v))],
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:12),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(filter),const Icon(Icons.arrow_drop_down,size:18)]))),
          Expanded(child:FilterBox('搜索当前目录',(s)=>setState(()=>query=s),key:ValueKey('$here/$tab/${identityHashCode(items)}'))),
        ]),
        const SizedBox(height:8),
        if(busy)LinearProgressIndicator(value:progress),
        if(status.isNotEmpty)Row(children:[
          Expanded(child:ConstrainedBox(constraints:const BoxConstraints(maxHeight:68),child:SingleChildScrollView(child:Notice(status,selectable:true)))),
          if(transfer!=null)TextButton(onPressed:transfer!.cancel,child:const Text('取消下载'))]),
        Expanded(child:Card(child:list.isEmpty?Center(child:Text(busy?'读取中…':query.isNotEmpty?'没有匹配结果':tab=='游戏'?'当前目录没有识别到游戏资源':'暂无存档，请选择备份存档')):
          ListView.builder(key:ValueKey('$here/$tab/$filter/$query'),itemCount:list.length,itemBuilder:(ctx,i){
            final item=list[i],version=parseBackup(list[i].name);
            final label=item.folder?'文件夹':version!=null?'备份 · ${version.time.toString().substring(0,19)}':platformOf(item.name)??'原始存档';
            return ListTile(autofocus:i==0,enabled:!busy&&item.path.isNotEmpty,
              leading:Mark(item.folder?Icons.folder:tab=='游戏'?Icons.sports_esports:Icons.save_outlined),
              title:Text(version?.original??item.name,maxLines:1,overflow:TextOverflow.ellipsis),
              subtitle:Text('$label${item.size==null?"":" · ${capacity(item.size!)}"}'),
              trailing:item.folder?const Icon(Icons.chevron_right):Text(version==null?'下载':'恢复'),
              onTap:busy||item.path.isEmpty?null:(){if(item.folder){load([...trail,item]);}else{download(item);}});
          }))),
        Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Text('方向键  移动     A  确认     B  返回     X  切换游戏 / 存档',style:Theme.of(context).textTheme.bodySmall)),
      ]))
    )));
  }
}
