import 'dart:async';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'client.dart';

void main()=>runApp(MaterialApp(
 debugShowCheckedModeBanner:false,
 theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff355ed5)),scaffoldBackgroundColor:const Color(0xfff1f4fa),
 inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder())),
 home:Platform.isLinux?const GizletInputScope(child:Home()):const Home()));

String summary(dynamic v,[int depth=0]){
 if(depth>4||v==null)return '';
 if(v is List)return v.take(12).map((x)=>summary(x,depth+1)).where((x)=>x.isNotEmpty).join('\n');
 if(v is Map){
   final lines=<String>[];
   for(final e in v.entries){
     final k=e.key.toString();
     if(RegExp('token|secret|reqid|password|uuid|serial|macaddr|result|^si\$|^sn\$',caseSensitive:false).hasMatch(k))continue;
     final value=summary(e.value,depth+1);
     if(value.isEmpty)continue;
     if(k=='uptime' && e.value is int){
       final d=Duration(seconds:e.value as int);
       lines.add('${d.inDays} 天 ${d.inHours%24} 小时 ${d.inMinutes%60} 分钟');
     }else{
       lines.add('${labels[k]??k}  $value');
     }
   }
   return lines.take(24).join('\n');
 }
 return v.toString();
}
const labels={'name':'名称','hostName':'主机名','hostname':'主机名','total':'总量','used':'已用','free':'空闲','temp':'温度','read':'读取','write':'写入','model':'型号','version':'版本','disk':'磁盘','num':'数量','size':'容量','busy':'繁忙度','ifs':'网卡','mem':'内存'};
class Home extends StatefulWidget{
 const Home({super.key});
 @override
 State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home>{
 final address=TextEditingController(),user=TextEditingController(),password=TextEditingController(),otp=TextEditingController();
 Client? client;
 bool second=false,online=false,busy=false;
 String status='';
 final data=<String,String>{};
 Timer? timer;
 void reset([String message='']){
   timer?.cancel();client?.close();client=null;password.clear();otp.clear();data.clear();
   if(mounted)setState((){online=false;second=false;busy=false;status=message;});
 }
 Future<void> submit()async{
   if(busy)return;
   if(second && !RegExp(r'^[0-9]{6}$').hasMatch(otp.text)){setState(()=>status='请输入六位验证码');return;}
   if(!second && (user.text.trim().isEmpty||password.text.isEmpty)){setState(()=>status='请填写用户名和密码');return;}
   setState((){busy=true;status=second?'正在验证…':'正在连接…';});
   final c=client??=Client();
   try{
     if(!second)await c.open(address.text);
     if(!mounted||client!=c)return;
     final ok=await c.login(user.text.trim(),password.text,otp:second?otp.text:null);
     if(!mounted||client!=c)return;
     password.clear();otp.clear();
     setState((){second=!ok;online=ok;busy=false;status=ok?'':'请输入身份验证器中的六位验证码';});
     if(ok){
       timer=Timer.periodic(const Duration(seconds:30),(_)=>refresh());
       await refresh();
     }
   }catch(e){
     if(mounted&&client==c)reset(e is FormatException?'请检查 HTTPS 地址或响应格式':e is HandshakeException?'证书验证失败':'连接或认证失败，请检查网络、账号及验证码');
   }
 }
 Future<void> refresh()async{
   final c=client;
   if(!online||busy||c==null)return;
   setState((){busy=true;status='正在读取设备状态…';});
   for(final e in methods.entries){
     String value;
     try{
       final r=await c.read(e.value);
       value=r==null?'请求失败或权限不足':summary(r);
       if(value.isEmpty)value='未识别到可显示的字段';
     }catch(_){value='读取失败';}
     if(!mounted||c!=client)return;
     if(c.closed){reset('连接已断开，请重新登录');return;}
     setState(()=>data[e.key]=value);
   }
   setState((){busy=false;status='上次查询 ${TimeOfDay.now().format(context)} · 每 30 秒刷新';});
 }
 @override
 void dispose(){timer?.cancel();client?.close();for(final t in [address,user,password,otp]){t.dispose();}super.dispose();}
 Widget field(TextEditingController t,String label,{bool hidden=false})=>Padding(
   padding:const EdgeInsets.only(bottom:14),child:TextField(controller:t,enabled:!busy,obscureText:hidden,
   autocorrect:false,enableSuggestions:false,autofocus:t==otp,textInputAction:t==password||t==otp?TextInputAction.done:TextInputAction.next,
   onSubmitted:t==password||t==otp?(_)=>submit():null,decoration:InputDecoration(labelText:label)));
 @override
 Widget build(BuildContext context)=>Scaffold(
 appBar:AppBar(title:const Text('fnOS Manager'),actions:[
 if(online)IconButton(tooltip:'刷新',onPressed:busy?null:refresh,icon:const Icon(Icons.refresh)),
 if(online||second||busy)TextButton(onPressed:()=>reset(),child:Text(online?'断开连接':'取消'))]),
 body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:
 ConstrainedBox(constraints:BoxConstraints(maxWidth:online?940:440),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 if(busy)const LinearProgressIndicator(),
 if(!online)Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text(second?'两步验证':'连接飞牛 NAS',style:Theme.of(context).textTheme.headlineSmall),
 const SizedBox(height:22),
 if(!second)...[field(address,'设备专属 HTTPS 地址'),field(user,'用户名'),field(password,'密码',hidden:true)]
 else field(otp,'六位验证码',hidden:true),
 FilledButton(onPressed:busy?null:submit,child:Text(second?'验证':'登录')),
 ]))),
 Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(status)),
 if(online) LayoutBuilder(builder:(context,bounds)=>Wrap(spacing:12,runSpacing:12,children:[
 for(final k in methods.keys)SizedBox(width:bounds.maxWidth>=560?(bounds.maxWidth-12)/2:bounds.maxWidth,
 child:MetricCard(k,data[k])) ]))
 ]))))));
}

class MetricCard extends StatelessWidget {
  const MetricCard(this.name, this.detail, {super.key});
  final String name;
  final String? detail;

  Future<void> copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var message = '已复制$name';
    try {
      await Clipboard.setData(ClipboardData(text: '$name\n$detail'));
    } catch (_) {
      message = '无法访问剪贴板，请选中文字后重试';
    }
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final value = detail ?? '等待读取';
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      child: ExpansionTile(
        title: Text(name),
        leading: IconButton(
          tooltip: '复制$name',
          onPressed: detail == null ? null : () => copy(context),
          icon: const Icon(Icons.copy_outlined, size: 20),
        ),
        subtitle: SelectableText(value.split('\n').first, maxLines: 1),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(alignment: Alignment.centerLeft, child: SelectableText(value)),
          ),
        ],
      ),
    );
  }
}
