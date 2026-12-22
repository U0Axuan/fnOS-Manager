import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'client.dart';
import 'launch.dart';
import 'metrics.dart';
import 'demo.dart';

Future<void> webChoice(BuildContext context,Uri base,Uri uri,String title,
    {bool demo=false,bool missing=false,String? details,
    Future<bool> Function(Uri,Uri) launch=launchWeb})async{
  if(uri.scheme!='https'||uri.host!=base.host||uri.userInfo.isNotEmpty||
      uri.hasQuery||uri.hasFragment||uri.toString().length>2048)return;
  String note='';
  bool busy=false,qr=false;
  await showDialog<void>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>
    AlertDialog(scrollable:true,title:Text(title),content:SizedBox(width:440,child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        if(details!=null)Text(details),
        if(missing)const Text('此应用没有独立 HTTPS 入口，以下地址将打开飞牛桌面。'),
        const Text('是否打开外部浏览器？也可用手机扫码，在另一台设备上登录。'),
        const SizedBox(height:8),SelectableText(uri.toString()),
        if(demo)const Text('模拟地址 · 不会启动浏览器'),
        if(qr)Center(child:SizedBox.square(dimension:180,child:QrImageView(data:uri.toString(),size:180,backgroundColor:Colors.white,
          errorStateBuilder:(_,e)=>const Text('无法生成二维码，请复制地址')))),
        if(note.isNotEmpty)Text(note),
      ])),actions:[
        TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
        TextButton(onPressed:()=>update(()=>qr=!qr),child:Text(qr?'收起二维码':'二维码')),
        TextButton(onPressed:()async{
          var result='地址已复制';
          try{await Clipboard.setData(ClipboardData(text:uri.toString()));}
          catch(_){result='无法复制，请扫码';}
          if(ctx.mounted)update(()=>note=result);
        },child:const Text('复制地址')),
        FilledButton(onPressed:busy||demo?null:()async{
          update(()=>busy=true);
          final ok=await launch(uri,base);
          if(!ctx.mounted)return;
          if(ok){Navigator.pop(ctx);return;}
          update((){busy=false;qr=true;note='未能启动浏览器，请扫码或复制地址';});
        },child:const Text('打开浏览器')),
      ])));
}

class Maintenance extends StatefulWidget{
  const Maintenance(this.client,{super.key});
  final Client? client;
  @override
  State<Maintenance> createState()=>_MaintenanceState();
}
class _MaintenanceState extends State<Maintenance>{
  String? initial,version,space,uptime;
  bool busy=true;
  @override
  void initState(){super.initState();check();}
  Future<void> check()async{
    setState(()=>busy=true);
    final c=widget.client;
    Future<Json?> read(String label)async{
      if(c==null)return demoData[label];
      if(!mounted||c.closed)return null;
      try{return await c.read(methods[label]!);}catch(_){return null;}
    }
    final v=(await read('系统版本'))?['trimVersion'];
    final free=(await read('空间容量'))?['frsizeSys'];
    final seconds=(await read('运行时间'))?['uptime'];
    if(!mounted)return;
    setState((){
      version=v is String&&v.isNotEmpty?v:null;
      initial??=version;
      space=free is num&&free>=0?capacity(free):null;
      uptime=seconds is int&&seconds>=0?'${seconds~/3600} 小时 ${seconds%3600~/60} 分钟':null;
      busy=false;
    });
  }
  @override
  Widget build(BuildContext context)=>AlertDialog(scrollable:true,title:const Text('系统升级'),
    content:SizedBox(width:460,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(widget.client==null)const Text('离线预览 · 模拟数据'),
      if(busy)const LinearProgressIndicator() else ...[
        SelectableText('当前 fnOS  ${version??"未知，请重新连接"}\n系统分区剩余  ${space??"未知"}\n已运行  ${uptime??"未知"}'),
        if(version!=null&&initial!=version)Text('版本发生变化，原版本 $initial'),
      ],
      const Divider(),
      const Text('升级前请备份数据、暂停传输并保证供电。系统可能重启，连接会中断。'),
      const SizedBox(height:8),
      const Text('请在飞牛桌面的系统设置中检查并确认更新。可扫码用手机操作。重启后重新登录核对版本。本页仅查询设备，不提交固件。'),
    ])),actions:[
      TextButton(autofocus:true,onPressed:()=>Navigator.pop(context),child:const Text('关闭')),
      TextButton(onPressed:busy?null:check,child:const Text('重新读取')),
      FilledButton(onPressed:(){
        final base=widget.client?.base??Uri.https('nas.invalid','');
        webChoice(context,base,base,'飞牛桌面',demo:widget.client==null);
      },child:const Text('升级入口')),
    ]);
}
