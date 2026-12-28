import 'dart:io';
import 'package:flutter/material.dart';
import 'client.dart';
import 'profile.dart';
import 'keypad.dart';

Future<Client> preferred(Client primary,String address,Map<String,String>? settings,String? id,
    {Client Function()? create})async{
  if(settings?['lan']!=null&&settings?['key']!=null){
    final local=create?.call()??Client();
    try{
      if(id!=null)local.useDevice(id);
      await local.open(origin(settings!['lan']!)).timeout(const Duration(seconds:4));
      if(local.identity==settings['key']&&!primary.closed&&!local.closed)return local;
    }catch(_){}
    local.close();
  }
  if(primary.closed)throw StateError('Cancelled');
  await primary.open(address);
  return primary;
}

class ConnectionOptions extends StatefulWidget{
  const ConnectionOptions(this.profile,this.client,{super.key});
  final Profiles profile;
  final Client client;
  @override
  State<ConnectionOptions> createState()=>_Options();
}
class _Options extends State<ConnectionOptions>{
  final input=TextEditingController();
  Map<String,String>? saved;
  bool auto=false,busy=false;
  String error='';
  @override
  void initState(){
    super.initState();
    try{saved=widget.profile.load();}catch(_){}
    input.text=saved?['lan']??'';
    auto=saved?['auto']=='yes';
  }
  @override
  void dispose(){input.dispose();super.dispose();}
  Future<void> save()async{
    final s=saved!;
    setState((){busy=true;error='';});
    final probe=Client();
    try{
      String? lan,key;
      if(input.text.trim().isNotEmpty){
        if(!input.text.trim().startsWith('https://'))throw const FormatException();
        lan=origin(input.text.trim());
        if(lan==s['address'])throw const FormatException();
        await probe.open(lan).timeout(const Duration(seconds:8));
        if(!mounted)return;
        key=widget.client.identity;
        if(probe.identity!=key)throw StateError('Mismatch');
      }
      if(!mounted)return;
      widget.profile.save(s['address']!,s['user']!,s['password']!,did:s['did'],lan:lan,key:key,auto:auto);
      Navigator.pop(context);
    }on FormatException{error='请填写同一台 NAS 的另一条 HTTPS 地址';}
    catch(_){error='无法确认设备身份或保存配置，请检查地址、证书及设备公钥';}
    finally{probe.close();if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>AlertDialog(scrollable:true,title:const Text('连接设置'),
    content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('当前连接  ${widget.client.base.origin}'),
      if(saved==null)const Text('请记住设备和用户名后再配置') else ...[
        const SizedBox(height:16),
        TextField(controller:input,enabled:!busy,decoration:InputDecoration(labelText:'优先局域网 HTTPS 地址',suffixIcon:IconButton(
          icon:const Icon(Icons.keyboard),onPressed:busy?null:()async{
            final v=await showDialog<String>(context:context,builder:(_)=>Keypad('局域网 HTTPS 地址',secret:false,numeric:false,initial:input.text));
            if(mounted&&v!=null)input.text=v;
          }))),
        const Text('仅填写自己的可信地址。保存时校验设备公钥，下一次登录生效。不可用时回到原地址，留空关闭。'),
        if(Platform.isWindows)CheckboxListTile(contentPadding:EdgeInsets.zero,value:auto,
          title:const Text('监控断线时自动重连一次'),subtitle:const Text('需已记住密码，仍遵循两步验证。'),
          onChanged:busy||saved!['password']!.isEmpty?null:(v)=>setState(()=>auto=v==true)),
      ],
      if(busy)const LinearProgressIndicator(),
      if(error.isNotEmpty)Text(error),
    ])),actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const Text('关闭')),
      if(saved!=null)FilledButton(onPressed:busy?null:save,child:const Text('保存')),
    ]);
}
