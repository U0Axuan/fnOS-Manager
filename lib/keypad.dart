import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';

class Keypad extends StatefulWidget {
  const Keypad(this.label,{super.key,required this.secret,required this.numeric,required this.initial});
  final String label,initial;
  final bool secret,numeric;
  @override
  State<Keypad> createState()=>_KeypadState();
}

class _KeypadState extends State<Keypad>{
  late String value=widget.initial;
  bool upper=false,symbol=false;
  void erase(){
    if(value.isNotEmpty)setState(()=>value=String.fromCharCodes(value.runes.take(value.runes.length-1)));
  }
  @override
  Widget build(BuildContext context){
    final keys=widget.numeric?'1234567890':symbol?
        r"""!@#$%^&*()_+-=[]{}|;:'",.<>?/~`\ """:
        '1234567890'+(upper?'ABCDEFGHIJKLMNOPQRSTUVWXYZ':'abcdefghijklmnopqrstuvwxyz')+'.-/:';
    return Actions(actions:{
      GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(intent){
        if(intent.button==GizletButton.b){Navigator.pop(context);return true;}
        if(intent.button==GizletButton.x){erase();return true;}
        return null;
      })
    },child:Dialog(insetPadding:const EdgeInsets.all(10),child:SingleChildScrollView(
      padding:const EdgeInsets.all(12),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(widget.label),
        Text(widget.secret?'•'*value.length:value,maxLines:2,overflow:TextOverflow.ellipsis),
        const SizedBox(height:8),
        Wrap(alignment:WrapAlignment.center,children:[
          for(int i=0;i<keys.length;i++) SizedBox(width:48,height:43,child:OutlinedButton(
            autofocus:i==0,
            style:OutlinedButton.styleFrom(padding:EdgeInsets.zero),
            onPressed:()=>setState((){if(!widget.numeric||value.length<6)value+=keys[i];}),
            child:Text(keys[i]==' '?'空格':keys[i]))),
        ]),
        Wrap(children:[
          if(!widget.numeric)...[
            TextButton(onPressed:()=>setState((){upper=!upper;symbol=false;}),child:const Text('大小写')),
            TextButton(onPressed:()=>setState(()=>symbol=!symbol),child:Text(symbol?'字母':'符号')),
          ],
          TextButton(onPressed:erase,child:const Text('退格')),
          TextButton(onPressed:()=>setState(()=>value=''),child:const Text('清空')),
          TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),
          FilledButton(onPressed:()=>Navigator.pop(context,value),child:const Text('完成')),
        ])
      ])
    )));
  }
}
