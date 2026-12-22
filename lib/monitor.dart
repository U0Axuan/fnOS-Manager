import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'metrics.dart';
import 'ui.dart';
import 'client.dart';

typedef FrameData=Map<String,Json>;
typedef Sample=({DateTime at,Map<String,double> values});
const channels=['CPU','内存','接收','发送','读取','写入'];
const colors=[Color(0xff528af6),Color(0xff28ae98),Color(0xff41a6cc),Color(0xff986dec),Color(0xffd68f31),Color(0xffde7191)];
List<Map> rowsOf(dynamic v)=>v is List?v.whereType<Map>().toList():[];
String clock(DateTime t)=>[t.hour,t.minute,t.second].map((v)=>v.toString().padLeft(2,'0')).join(':');

Sample sampleOf(FrameData frame,DateTime time){
  final values=<String,double>{};
  for(final k in channels.take(2)){
    final v=reading(k,frame[k]??{})?.fraction;
    if(v!=null&&v.isFinite)values[k]=v*100;
  }
  void sum(String label,List<Map> rows,String key){
    if(rows.isEmpty)return;
    double value=0;
    for(final row in rows){
      final v=row[key];
      if(v is! num||!v.isFinite||v<0)return;
      value+=v;
    }
    if(value.isFinite)values[label]=value;
  }
  final net=rowsOf(frame['网络']?['ifs']),disk=rowsOf(frame['磁盘读写']?['disk']);
  sum('接收',net,'receive');sum('发送',net,'transmit');
  sum('读取',disk,'read');sum('写入',disk,'write');
  return (at:time,values:values);
}

class Monitor{
  final samples=<Sample>[];
  FrameData latest={};
  int gap=60;
  void clear(){samples.clear();latest={};}
  void add(FrameData frame,int interval,{DateTime? time}){
    latest=frame;
    gap=interval==0?0:interval*2;
    samples.add(sampleOf(frame,time??DateTime.now()));
    if(samples.length>120)samples.removeAt(0);
  }
  void demo(FrameData frame){
    clear();
    final now=DateTime.now();
    for(int i=29;i>0;i--){
      samples.add((at:now.subtract(Duration(seconds:i*30)),values:{
        'CPU':22+12*math.sin(i*.8)+(i==7?39:0),'内存':38+3*math.cos(i*.4),
        '接收':2000+1600*math.sin(i*.6),'发送':600+200*math.cos(i*.8),
        '读取':3800+2200*math.sin(i*.5),'写入':i%5==0?2048.0:0.0}));
    }
    add(frame,30,time:now);
  }
  List<String> alerts(){
    final notices=<String>[];
    final space=reading('空间容量',latest['空间容量']??{})?.fraction;
    if(space!=null&&space>=.9)notices.add('存储已使用 ${(space*100).toStringAsFixed(1)}%');
    for(final row in rowsOf(latest['磁盘读写']?['disk'])){
      final t=row['temp'];
      if(t is num&&t>=55&&t<=150)notices.add('${row['name']} 温度 $t °C，请核对厂商温度范围');
    }
    for(final key in channels.take(2)){
      final recent=samples.reversed.take(3).toList();
      if(recent.length==3&&recent.every((s)=>(s.values[key]??0)>=90)&&
         gap>0&&recent.first.at.difference(recent.last.at).inSeconds<=gap*2){
        notices.add('$key 连续 3 次采样达到 90%');
      }
    }
    return notices;
  }
}

class Trends extends StatelessWidget{
  const Trends(this.model,{super.key});
  final Monitor model;
  @override
  Widget build(BuildContext context){
    final list=model.samples;
    if(list.isEmpty)return const Notice('等待首次采样');
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Padding(padding:const EdgeInsets.only(bottom:10),child:Text('${clock(list.first.at)} – ${clock(list.last.at)} · ${list.length} 次采样 · 本次连接')),
      LayoutBuilder(builder:(ctx,box){
        final count=box.maxWidth>=930?3:box.maxWidth>=540?2:1;
        return Wrap(spacing:12,runSpacing:12,children:[
          for(int i=0;i<channels.length;i++)SizedBox(width:(box.maxWidth-12*(count-1))/count,child:chart(context,i)),
        ]);
      }),
      const Notice('网络和磁盘为各接口原始值之和，单位以设备为准。缺失值不按零计算。断开后清空最近 120 次采样。'),
    ]);
  }
  Widget chart(BuildContext context,int i){
    final k=channels[i],list=model.samples;
    final nums=list.map((s)=>s.values[k]).whereType<double>().toList();
    final peak=nums.isEmpty?null:nums.reduce(math.max);
    String fmt(double? n)=>n==null?'—':i<2?'${n.toStringAsFixed(1)}%':n.toStringAsFixed(0);
    final last=list.last.values[k];
    return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Text(k,style:Theme.of(context).textTheme.titleMedium),const SizedBox(width:8),
        Expanded(child:Text(fmt(last),textAlign:TextAlign.end,style:Theme.of(context).textTheme.titleMedium))]),
      const SizedBox(height:10),
      SizedBox(height:62,width:double.infinity,child:nums.isEmpty?const Center(child:Text('暂无数据')):
        CustomPaint(painter:Trace(List.of(list),k,i<2?100:math.max(1.0,peak!),colors[i],model.gap))),
      const SizedBox(height:8),
      Text('峰值 ${fmt(peak)}   均值 ${fmt(nums.isEmpty?null:nums.reduce((a,b)=>a+b)/nums.length)}',
        style:Theme.of(context).textTheme.bodySmall),
    ])));
  }
}

class Trace extends CustomPainter{
  Trace(this.list,this.keyName,this.scale,this.color,this.gap);
  final List<Sample> list;
  final String keyName;
  final double scale;
  final Color color;
  final int gap;
  @override
  void paint(Canvas canvas,Size size){
    final paint=Paint()..color=color.withValues(alpha:.22)..strokeWidth=1;
    for(final h in [0.0,.5,1.0]){
      canvas.drawLine(Offset(0,h*size.height),Offset(size.width,h*size.height),paint);
    }
    paint..color=color..strokeWidth=2..strokeCap=StrokeCap.round;
    final span=math.max(1,list.last.at.difference(list.first.at).inMilliseconds);
    Offset? previous;
    DateTime? before;
    for(final sample in list){
      final n=sample.values[keyName];
      if(n==null){previous=null;continue;}
      final x=list.length==1?size.width/2:size.width*sample.at.difference(list.first.at).inMilliseconds/span;
      final p=Offset(x,size.height*(1-n/scale));
      if(previous!=null&&(gap==0||sample.at.difference(before!).inSeconds<=gap))canvas.drawLine(previous,p,paint);
      canvas.drawCircle(p,1.6,paint);
      previous=p;before=sample.at;
    }
  }
  @override
  bool shouldRepaint(Trace old)=>true;
}

bool sleeping(Map row)=>[true,1,'1', 'true'].contains(row['standby']??row['diskStandby']);
String diskReport(Map response){
  if(sleeping(response))return '磁盘休眠中，已跳过';
  if(response['result']!=null&&response['result']!='succ'||(response['errno']??0).toString()!='0')return '读取失败或权限不足';
  final lines=<String>[];
  const names={'temperature':'温度','temp':'温度','health':'健康状态','healthStatus':'健康状态','status':'状态',
    'passed':'通过','smart_status':'SMART','powerOnHours':'通电小时','power_on_hours':'通电小时',
    'reallocatedSectorCount':'重映射扇区','percentage_used':'已用寿命百分比','media_errors':'介质错误',
    'critical_warning':'严重警告','available_spare':'可用备用空间','value':'值','raw':'原始值','worst':'最差值',
    'thresh':'阈值','threshold':'阈值','current':'当前值','life':'寿命','healthy':'健康标志','enabled':'启用'};
  void walk(dynamic v,int depth,String prefix){
    if(depth>8||lines.length>=80)return;
    if(v is List){
      for(final child in v.take(80)){walk(child,depth+1,prefix);}
    }else if(v is Map){
      if(sleeping(v)){lines.add('磁盘休眠中');return;}
      final name=v['name'];
      if(name is String&&RegExp(r'^[A-Za-z0-9 _-]{1,64}$').hasMatch(name))prefix='$name · ';
      for(final e in v.entries){
        final k=e.key.toString(),value=e.value;
        if(RegExp('token|secret|uuid|serial|password|reqid|wwn|^sn\$',caseSensitive:false).hasMatch(k))continue;
        if(value is List||value is Map){
          walk(value,depth+1,names.containsKey(k)?'$prefix${names[k]} · ':prefix);
        }else if(names.containsKey(k)&&value!=null&&value.toString().length<=80&&lines.length<80){
          lines.add('$prefix${names[k]}  $value');
        }
      }
    }
  }
  walk(response,0,'');
  return lines.isEmpty?'设备未返回可识别的健康指标':lines.join('\n');
}

class Diagnostics extends StatelessWidget{
  const Diagnostics(this.model,this.client,this.failures,{super.key});
  final Monitor model;
  final Client? client;
  final Set<String> failures;
  Future<String> inspect(String disk)async{
    final parts=<String>[];
    for(final smart in [false,true]){
      try{
        final r=client==null?(smart?{'powerOnHours':2180,'reallocatedSectorCount':0}:{'health':'模拟正常'}):
          await client!.diskRead(disk,smart);
        parts.add('${smart?"SMART":"磁盘健康"}\n${diskReport(r)}');
        if(sleeping(r))break;
      }catch(_){parts.add('查询失败，请检查权限和连接');}
    }
    return parts.join('\n\n');
  }
  @override
  Widget build(BuildContext context){
    final disks=rowsOf(model.latest['物理磁盘']?['disk']);
    final io=rowsOf(model.latest['磁盘读写']?['disk']);
    final space=model.latest['空间容量'];
    final free=space?['frsizeSys'];
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('系统检查',style:Theme.of(context).textTheme.titleMedium),
        Text('已读取 ${model.latest.length} / ${methods.length} 项 · 系统分区剩余 ${free is num&&free>=0?capacity(free):"未知"}'),
        Text('存储空间  ${reading("空间容量",space??{})?.text??"未知"}'),
        if(failures.isNotEmpty)Text('未能读取  ${failures.join("、")}'),
      ]))),
      const SizedBox(height:12),
      Text('物理磁盘 · ${disks.length}',style:Theme.of(context).textTheme.titleMedium),
      const Notice('手动查询健康和 SMART，不启动自检。已知休眠盘跳过，未知状态不代表健康。'),
      if(disks.isEmpty)const Notice('暂无磁盘信息，请检查权限或刷新'),
      for(final disk in disks)diskCard(context,disk,io),
    ]);
  }
  Widget diskCard(BuildContext context,Map disk,List<Map> io){
    final id=disk['name']?.toString()??'';
    final live=io.where((e)=>e['name']==id).firstOrNull??{};
    final asleep=sleeping(live)||sleeping(disk);
    final size=disk['size'];
    return Card(margin:const EdgeInsets.only(bottom:8),child:ListTile(
      title:Text('$id  ${disk["modelName"]??disk["type"]??""}'),
      subtitle:Text([if(size is num)capacity(size),if(asleep)'休眠中' else if(live['temp'] is num)'${live["temp"]} °C',
        if(disk['protocol']!=null)disk['protocol']].join(' · ')),
      trailing:OutlinedButton(onPressed:asleep||!validDisk(id)?null:(){
        final result=inspect(id);
        showDialog<void>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,title:Text('$id · 只读诊断'),
          content:SizedBox(width:430,child:FutureBuilder<String>(future:result,builder:(_,snapshot)=>
            snapshot.hasData?SelectableText(snapshot.data!):const LinearProgressIndicator())),
          actions:[TextButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))]));
      },child:const Text('查看健康'))));
  }
}
