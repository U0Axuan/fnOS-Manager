import 'dock.dart';
import 'maintenance.dart';
import 'ui.dart';
import 'keypad.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'client.dart';
import 'center.dart';


class AppsPage extends StatefulWidget{
  const AppsPage({super.key,required this.client,required this.preview});
  final Client? client;
  final bool preview;
  @override
  State<AppsPage> createState()=>_AppsPageState();
}
class _AppsPageState extends State<AppsPage>{
  AppCenter? center;
  final local=<String,RecordMap>{},store=<String,RecordMap>{};
  String tab='已安装',query='',status='';
  bool busy=false;
  bool get demo=>widget.preview;
  @override
  void initState(){
    super.initState();
    reload();
  }
  @override
  void dispose(){center?.disposed=true;super.dispose();}
  void report(String message){if(mounted)setState(()=>status=message);}
  Future<void> reload([String message=''])async{
    setState((){busy=true;status='读取应用中心…';});
    try{
      if(demo){
        local['demo.photo']={'appName':'demo.photo','name':'示例相册','version':'1.0','status':'running'};
        store['demo.photo']={'appName':'demo.photo','name':'示例相册','version':'1.1'};
        store['demo.note']={'appName':'demo.note','name':'示例笔记','version':'2.0'};
        status='模拟数据 · 不会访问或修改 NAS';
        return;
      }
      center??=widget.client!.apps;
      final installed=await center!.installed();
      if(!mounted)return;
      local..clear()..addEntries(installed.map((e)=>MapEntry(appId(e),e)));
      store.clear();
      final catalog=await center!.catalog();
      store.addEntries(catalog.map((e)=>MapEntry(appId(e),e)));
      status=message;
    }catch(e){status='$message ${problem(e)}';}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String problem(Object e)=>e is CenterError?e.message:'连接或响应异常，请在飞牛桌面核对状态，勿重复提交';
  Future<void> details(String id)async{
    final current=local[id],target=store[id];
    final info=<String>[
      '应用 ID  $id',
      if(current!=null)...[
        '本机版本  ${version(current)}',
        '状态  ${current['status']=='running'?'运行中':current['status']=='stopped'?'已停止':'已安装'}',
        if(volume(current)!=null)'安装卷  ${volume(current)}',
      ] else '尚未安装',
      if(target!=null)'商店版本  ${target['version']}',
    ];
    String notice='';
    if(target!=null&&!demo){
      setState(()=>busy=true);
      try{
        final raw=await center!.call('app/detail',query:{'appName':id,'version':'${target['version']}'});
        if(raw is! Map||appId(raw)!=id||raw['version']!=target['version'])throw const FormatException();
        final detail=raw['appDetail'];
        for(final item in const {'developer':'开发者','description':'介绍','changelog':'更新说明','changeLog':'更新说明','releaseNotes':'版本说明'}.entries){
          final value=raw[item.key]??(detail is Map?detail[item.key]:null);
          if(value is String&&value.trim().isNotEmpty)info.add('${item.value}\n${value.trim()}');
        }
      }catch(_){notice='商店详情暂不可用，以下为列表信息。';}
      finally{if(mounted)setState(()=>busy=false);}
    }
    if(!mounted)return;
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      scrollable:true,title:Text('${current?['name']??target?['name']??id}'),
      content:SizedBox(width:460,child:SelectableText([if(notice.isNotEmpty)notice,...info].join('\n\n'))),
      actions:[FilledButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))]));
  }
  Future<void> open([RecordMap? app])async{
    final base=demo?Uri.https('nas.invalid',''):widget.client!.base;
    final uri=app==null?base:entry(base,app);
    await webChoice(context,base,uri??base,
      app==null?'飞牛桌面':'${app['name']??appId(app)}',
      demo:demo,missing:uri==null,
      details:app==null?null:'${appId(app)} · ${version(app)} · ${app['status']=='running'?'运行中':'已安装'}');
  }
  Future<bool> ask(String title,String content,String action)async{
    if(!mounted)return false;
    return await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      scrollable:true,title:Text(title),content:Text(content),actions:[
        TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(action))]))==true;
  }
  Future<void> start(RecordMap app)async{
    if(!await ask('启动应用','${app['name']} · ${appId(app)}\n启动会占用 NAS 资源。','确认启动')||!mounted)return;
    if(demo){report('离线预览，未提交启动任务');return;}
    setState((){busy=true;status='正在启动…';});
    try{
      final body={'appName':appId(app)};
      final check=await center!.call('start/check',body:body);
      if(check is Map){
        AppCenter.validate(check);
        if(check['canStart']==false)throw const CenterError('请在飞牛桌面检查启动条件');
      }
      if(!mounted)return;
      await center!.call('start/start',body:body);
      for(int i=0;i<12;i++){
        await Future<void>.delayed(const Duration(seconds:2));
        if(!mounted)return;
        final found=(await center!.installed()).where((r)=>appId(r)==appId(app)&&r['status']=='running');
        if(found.isNotEmpty){local[appId(app)]=found.first;report('已启动，可点击打开');return;}
      }
      report('已提交启动请求，请稍后刷新确认');
    }catch(e){report(problem(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> change(RecordMap target,RecordMap? current)async{
    final op=current==null?'安装':'升级';
    final id=appId(target);
    final original=current==null?null:volume(current);
    final label="${target['name']??id} · $id\n${current==null?'':version(current)+' → '}${target['version']}";
    if(demo){await ask('模拟$op', '$label\n离线体验不会提交任何任务。','知道了');return;}
    int? selected=original;
    int selectedKey=0;
    final vol=await showDialog<int>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(
      scrollable:true,title:Text('准备$op'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('$label\n来源 ${target['source']??'应用中心'} · ${target['sourceID']??'未知'}'),
        const SizedBox(height:12),
        Text(current==null?'选择安装和数据卷号':original==null?'未返回原卷号，请核对并填写原安装卷号':'沿用原安装卷'),
        TextFormField(key:ValueKey(selectedKey),initialValue:selected?.toString(),enabled:original==null,
          keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],
          decoration:InputDecoration(prefixText:'vol',hintText:'例如 1',
            suffixIcon:IconButton(icon:const Icon(Icons.keyboard_outlined),onPressed:original!=null?null:()async{
              final v=await showDialog<String>(context:ctx,builder:(_)=>Keypad('卷号',secret:false,numeric:true,initial:selected?.toString()??''));
              if(v!=null&&ctx.mounted)update((){selected=int.tryParse(v);selectedKey++;});
            })),
          onChanged:(v)=>update(()=>selected=int.tryParse(v))),

        Text('目标卷 ${selected==null?'未选择':'vol$selected'}。确认后 NAS 将下载软件包，暂不$op。')
      ]),actions:[
        TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
        FilledButton(onPressed:(selected??0)>0?()=>Navigator.pop(ctx,selected):null,child:const Text('下载并检查'))])));
    if(!mounted||vol==null)return;
    setState(()=>busy=true);
    try{
      final done=await center!.apply(target,current,vol,(info)=>ask('确认$op',
        '$label\n${widget.client!.base.host} · ${info['installType']=='root'?'系统分区，数据卷':'卷'} vol$vol\n'
        '${current==null?'安装后启动应用。':'升级可能中断服务，请先备份数据。'}\n请先在飞牛应用中心阅读适用许可。确认即表示你同意该软件许可。','同意并$op'),report);
      if(!mounted)return;
      if(done){tab='已安装';await reload('$op完成，已核实版本');}
      else{report('已取消$op，安装包可能仍在 NAS 缓存中');}
    }catch(e){report(problem(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context){
    final apps=(tab=='已安装'?local:store).values.where((r){
      final id=appId(r);
      if(tab=='可升级'&&(!local.containsKey(id)||!newer('${r['version']}',version(local[id]!))))return false;
      return "${r['name']} $id".toLowerCase().contains(query);
    }).toList();
    return Actions(actions:{
      GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(i){
      if(Dock.shoulder(context,i.button))return true;
        if(i.button!=GizletButton.b)return null;
        if(!busy)Navigator.pop(context);
        return true;
      })
    },child:PopScope(canPop:!busy,child:Scaffold(
      appBar:AppBar(title:const Text('应用中心'),actions:[
        TextButton(onPressed:busy?null:()=>open(),child:const Text('飞牛桌面')),
        IconButton(tooltip:'刷新应用',onPressed:busy?null:()=>reload(),icon:const Icon(Icons.refresh))]),
      body:Frame(Column(children:[
        const SizedBox(height:10),
        FilterBox('搜索应用名称或 ID',(v)=>setState(()=>query=v)),
        const SizedBox(height:6),
        Wrap(spacing:8,children:[for(final name in ['已安装','应用商店','可升级'])
          ChoiceChip(autofocus:name=='已安装',selected:tab==name,label:Text(name),
            onSelected:busy?null:(_)=>setState(()=>tab=name))]),
        if(busy)...[
          const LinearProgressIndicator(),
          TextButton(onPressed:()async{
            if(await ask('停止等待','已经提交给 NAS 的任务可能继续运行。退出后请在飞牛桌面核对状态。','退出应用中心')&&context.mounted){
              center?.disposed=true;
              Navigator.pop(context);
            }
          },child:const Text('停止等待')),
        ],
        if(!busy&&tab=='已安装')Text('已安装 ${local.length} · 运行中 ${local.values.where((a)=>a["status"]=="running").length} · 已停止 ${local.values.where((a)=>["nostart","stopped"].contains(a["status"])).length} · 发现更新 ${local.entries.where((e)=>store.containsKey(e.key)&&newer("${store[e.key]!['version']}",version(e.value))).length}',style:Theme.of(context).textTheme.bodySmall),
        Notice(status,error:!busy&&!demo&&!status.contains('完成')&&!status.startsWith('已')),
        if(!busy&&apps.isEmpty)Notice(query.isNotEmpty?'暂无匹配应用，请更换关键词':tab=='可升级'?'当前列表没有可升级的数字版本':'列表为空，请刷新或检查账号权限'),
        Expanded(child:ListView.builder(key:ValueKey('$tab/$query'),itemCount:apps.length,itemBuilder:(context,i){
          final app=apps[i],id=appId(app),current=local[id],target=store[id];
          final stopped=current?['status']=='nostart';
          final upgrade=current!=null&&target!=null&&newer('${target['version']}',version(current));
          final meta=Row(children:[
            Mark(current==null?Icons.widgets_outlined:stopped?Icons.pause_circle_outline:Icons.apps_rounded),
            const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('${app['name']??id}',style:Theme.of(context).textTheme.titleMedium),
            Text('$id · ${current==null?app['version']:version(current)}${upgrade?" → ${target['version']}":""}'),
            if(current!=null)Text(stopped?'已停止':current['status']=='running'?'运行中':'已安装',style:Theme.of(context).textTheme.bodySmall)
          ]))]);
          final buttons=Wrap(spacing:8,runSpacing:6,children:[
              TextButton(onPressed:busy?null:()=>details(id),child:const Text('详情')),
              if(current!=null)OutlinedButton(onPressed:busy?null:()=>stopped?start(current):open(current),child:Text(stopped?'启动':'打开')),
              if(target!=null&&(current==null||upgrade))
                FilledButton(onPressed:busy?null:()=>change(target,current),child:Text(current==null?'安装':'升级')),
            ]);
          return Card(margin:const EdgeInsets.only(bottom:8),child:Padding(
            padding:const EdgeInsets.all(14),child:LayoutBuilder(builder:(context,box)=>
              box.maxWidth>=520&&MediaQuery.textScalerOf(context).scale(14)<18
                ? Row(children:[Expanded(child:meta),const SizedBox(width:12),buttons])
                : Column(crossAxisAlignment:CrossAxisAlignment.start,children:[meta,const SizedBox(height:8),buttons]))));
        }))
      ]))
    )));
  }
}
