import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'jobs.dart';

class Dock extends StatelessWidget{
  const Dock(this.page,this.current,this.select,this.jobs,{super.key});
  final Widget page;
  final int current;
  final ValueChanged<int> select;
  final Downloads jobs;
  static bool shoulder(BuildContext context,GizletButton button){
    if(button!=GizletButton.l1&&button!=GizletButton.r1)return false;
    final bar=context.findAncestorWidgetOfExactType<Dock>();
    if(bar==null)return false;
    bar.select((bar.current+(button==GizletButton.l1?3:1))%4);
    return true;
  }
  static const labels=['首页','文件','游戏资源','应用','任务','设置'];
  static const icons=[Icons.dashboard_outlined,Icons.folder_outlined,Icons.sports_esports_outlined,
    Icons.apps_rounded,Icons.downloading,Icons.settings_outlined];
  @override
  Widget build(BuildContext context){
    final wide=MediaQuery.sizeOf(context).width>=960;
    final buttons=List<Widget>.generate(labels.length,(i){
      final icon=Icon(icons[i],size:20);
      final content=Column(mainAxisSize:MainAxisSize.min,children:[
        if(i==4)ListenableBuilder(listenable:jobs,builder:(_,child)=>Badge.count(count:jobs.queue.length+jobs.unread,
          isLabelVisible:jobs.queue.isNotEmpty||jobs.unread>0,child:icon))else icon,
        Text(i==2?'游戏资源':labels[i],style:const TextStyle(fontSize:12))]);
      final button=Tooltip(message:i==2?'游戏资源':i==4?'任务与消息':labels[i],child:TextButton(
        style:TextButton.styleFrom(backgroundColor:current==i?Theme.of(context).colorScheme.primaryContainer:null,
          padding:const EdgeInsets.symmetric(vertical:4,horizontal:6)),
        onPressed:()=>select(i),child:content));
      return wide?Padding(padding:const EdgeInsets.symmetric(vertical:4),child:button):Expanded(child:button);
    });
    final bar=Material(color:Theme.of(context).colorScheme.surface,child:SafeArea(child:Padding(
        padding:const EdgeInsets.all(4),child:wide?Column(children:buttons):Row(children:buttons))));
    return CallbackShortcuts(bindings:{
      for(int i=0;i<6;i++)SingleActivator([LogicalKeyboardKey.digit1,LogicalKeyboardKey.digit2,LogicalKeyboardKey.digit3,LogicalKeyboardKey.digit4,LogicalKeyboardKey.digit5,LogicalKeyboardKey.digit6][i],control:true):()=>select(i)
    },child:Actions(actions:{GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(v){
      if(v.button==GizletButton.l1||v.button==GizletButton.r1){
        select((current+(v.button==GizletButton.l1?3:1))%4);return true;
      }
      return null;
    })},child:wide?Row(children:[bar,Expanded(child:page)]):Column(children:[Expanded(child:page),bar])));
  }
}
