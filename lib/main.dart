import 'dock.dart';
import 'routes.dart';
import 'jobs.dart';
import 'games.dart';
import 'monitor.dart';
import 'maintenance.dart';
import 'ui.dart';
import 'apps.dart';
import 'files.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'client.dart';
import 'metrics.dart';
import 'keypad.dart';
import 'demo.dart';
import 'updates.dart';
import 'profile.dart';

void main()=>runApp(MaterialApp(
 debugShowCheckedModeBanner:false,
 title:'fnOS Manager',theme:managerTheme(Brightness.light),darkTheme:managerTheme(Brightness.dark),
 home:Platform.isLinux?const GizletInputScope(child:Home()):const Home()));

String summary(dynamic v,[int depth=0]){
 if(depth>4||v==null)return '';
 if(v is List)return v.take(12).map((x)=>summary(x,depth+1)).where((x)=>x.isNotEmpty).join('\n');
 if(v is Map){
   final lines=<String>[];
   for(final e in v.entries){
     final k=e.key.toString();
     if(RegExp('token|secret|reqid|password|uuid|serial|macaddr|result|^si\$|^sn\$',caseSensitive:false).hasMatch(k))continue;
     final raw=e.value;
     final value=raw is num && const {'used','free','available','reserved','total','cached','buffers','size','frsize','fssize','frsizeSys','fssizeSys','frsizeStor','fssizeStor','partSize'}.contains(k)
         ? capacity(raw) : raw is num && k=='temp' ? '$raw °C' : summary(raw,depth+1);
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
 return v is bool?(v?'是':'否'):v.toString();
}
const labels={'trimVersion':'系统版本','reserved':'保留','available':'可用','cached':'缓存','buffers':'缓冲区','swap':'交换空间','core':'核心','thread':'线程','maxFreq':'最高频率','all':'总计','user':'用户','system':'系统','receive':'接收','transmit':'发送','bond':'链路聚合','standby':'待机','array':'存储阵列','mountpoint':'挂载点','frsize':'剩余空间','fssize':'总容量','frsizeSys':'系统剩余','fssizeSys':'系统容量','frsizeStor':'存储剩余','fssizeStor':'存储容量','modelName':'硬件型号','vendor':'厂商','device':'设备','index':'序号','ifType':'接口类型','name':'名称','hostName':'主机名','hostname':'主机名','total':'总量','used':'已用','free':'空闲','temp':'温度','read':'读取','write':'写入','model':'型号','version':'版本','disk':'磁盘','num':'数量','size':'容量','busy':'繁忙度','ifs':'网卡','mem':'内存'};
class Home extends StatefulWidget{
 const Home({super.key,this.profileStore,this.createClient});
 final Profiles? profileStore;
 final Client Function()? createClient;
 @override
 State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home>{
 final address=TextEditingController(),user=TextEditingController(),password=TextEditingController(),otp=TextEditingController();
 Client? client;
 bool second=false,online=false,busy=false;
 String status='';
 final data=<String,String>{};
 final readings=<String,Reading?>{};
 late final profiles=widget.profileStore??Profiles();
 String group='概览';
 bool demo=false;
 int interval=30;
 Downloads? downloads;
 final monitor=Monitor();
 void initJobs(){
   File? index;
   try{if(!demo&&remember)index=jobIndex(profiles.file.parent,address.text,user.text.trim());}catch(_){}
   downloads=Downloads(client,index);
 }
 final failures=<String>{};
 void preview(){
   monitor.demo(demoData);
   password.clear();
   for(final e in demoData.entries){
     data[e.key]=summary(e.value);
     readings[e.key]=reading(e.key,e.value);
   }
   setState((){demo=true;initJobs();online=true;status='模拟数据 · 未连接 NAS';});
 }
 void schedule(){
   timer?.cancel();
   if(interval>0 && online && !demo){
     timer=Timer.periodic(Duration(seconds:interval),(_)=>refresh());
   }
 }
 void leave(){
   reset();
   if(stored)restore();
 }
 Future<void> keypad(TextEditingController t,String label,bool secret)async{
   final result=await showDialog<String>(context:context,builder:(_)=>Keypad(label,
     secret:secret,numeric:t==otp,initial:secret?'':t.text));
   if(!mounted||busy||result==null||online)return;
   if((t==address||t==user)&&result!=t.text)password.clear();
   t.text=result;
 }

 bool trust=false,hasDevice=false;
 bool remember=true,savePassword=false,stored=false;
 String warning='';
 @override
 void initState(){
   super.initState();
   restore();
 }
 void restore(){
   try {
     final saved=profiles.load();
     stored=saved!=null;hasDevice=saved?['did']!=null;
     if(saved!=null){
       address.text=saved['address']!;
       user.text=saved['user']!;
       password.text=saved['password']!;
       savePassword=password.text.isNotEmpty;
     }
   }catch(_){stored=true;warning='无法读取本机登录信息，可清除后重新登录';}
 }
 void forget(){
   try{
     profiles.clear();
     address.clear();user.clear();password.clear();
     setState((){stored=false;hasDevice=false;trust=false;savePassword=false;remember=false;warning='';status='已清除本机登录信息';});
   }catch(_){setState(()=>warning='清除失败，请检查本机文件权限');}
 }
 Map<String,String>? matching(){
   try{
     final s=profiles.load();
     if(remember&&s!=null&&s['address']==origin(address.text)&&s['user']==user.text.trim())return s;
   }catch(_){}
   return null;
 }
 void removeTrust(){
   try{
     final record=profiles.load();
     if(record!=null)profiles.save(record['address']!,record['user']!,record['password']!,lan:record['lan'],key:record['key'],auto:record['auto']=='yes');
     setState((){hasDevice=false;trust=false;status='已清除本机信任标识，服务器授权请在飞牛端管理';});
   }catch(_){setState(()=>warning='清除失败，请检查本机存储权限');}
 }
 void persist(Client c){
   try{
     if(remember){
       final old=matching();
       profiles.save(address.text,user.text.trim(),savePassword?password.text:'',
         lan:old?['lan'],key:old?['key'],auto:old?['auto']=='yes',
         did:trust&&!c.trustDeclined?c.deviceId:null);
     }else{profiles.clear();}
     stored=remember;hasDevice=remember&&trust&&!c.trustDeclined;
     warning=trust&&c.trustDeclined?'飞牛未确认设备信任，下次可能仍需验证码':'';
   }catch(_){warning='本机登录信息未能更新，请检查文件权限';}
 }
 Timer? timer;
 void reset([String message='']){
   downloads?.dispose();downloads=null;trust=false;monitor.clear();demo=false;group='概览';failures.clear();timer?.cancel();client?.close();client=null;password.clear();otp.clear();data.clear();readings.clear();
   if(mounted)setState((){online=false;second=false;busy=false;status=message;});
 }
 Future<void> submit()async{
   if(busy)return;
   if(second && !RegExp(r'^[0-9]{6}$').hasMatch(otp.text)){setState(()=>status='请输入六位验证码');return;}
   if(!second && (user.text.trim().isEmpty||password.text.isEmpty)){setState(()=>status='请填写用户名和密码');return;}
   setState((){busy=true;status=second?'正在验证…':'正在连接…';});
   var c=client??=widget.createClient?.call()??Client();
   try{
     if(!second){
       address.text=origin(address.text);
       String? id;
       if(remember){
         try{id=profiles.trustedId(address.text,user.text.trim());}catch(_){id=null;}
       }
       trust=id!=null;
       if(id!=null)c.useDevice(id);
       final connected=await preferred(c,address.text,matching(),id);
       if(!mounted||client!=c){connected.close();return;}
       if(connected!=c){c.close();client=c=connected;}
     }
     if(!mounted||client!=c)return;
     c.requestTrust=second&&trust;
     final ok=await c.login(user.text.trim(),password.text,otp:second?otp.text:null);
     if(!mounted||client!=c)return;
     if(ok){persist(c);initJobs();password.clear();}else{trust=false;}
     otp.clear();
     setState((){second=!ok;online=ok;busy=false;status=ok?'':'请输入身份验证器中的六位验证码';});
     if(ok){
       schedule();
       await refresh();
     }
   }catch(e){
     if(mounted&&client==c){
       reset(e is FormatException?'请输入有效的 HTTPS 地址或设备 ID，或检查服务响应':
         e is HandshakeException?'证书验证失败，请检查域名和证书':
         e is TimeoutException?'连接超时，请检查网络后重试':
         e is SocketException?'无法访问设备，请检查地址和网络':
         second?'动态验证码验证失败，请重新登录':'连接或认证失败，请核对设备与账号');
     }
   }
 }
 bool recovering=false;
 Future<void> lost(String message)async{
   final settings=matching();
   final again=!recovering&&settings?['auto']=='yes'&&settings!['password']!.isNotEmpty;
   reset(message);
   if(!again||!mounted)return;
   recovering=true;
   try{
     password.text=settings['password']!;
     await submit();
     if(mounted&&online)downloads?.log('连接已恢复，请手动恢复未完成的下载');
   }finally{recovering=false;}
 }
 Future<void> refresh()async{
   final c=client;
   if(!online||busy||c==null)return;
   setState((){busy=true;status='正在读取设备状态…';});
   final frame=<String,Json>{};
   for(final e in methods.entries){
     bool failed=false;
     String value;
     Reading? current;
     try{
       final r=await c.read(e.value);
       if(r!=null){current=reading(e.key,r);}else{failed=true;}
       value=r==null?'请求失败或权限不足':summary(r);
       if(value.isEmpty){failed=true;value='未识别到可显示的字段';}
       if(!failed&&r!=null)frame[e.key]=r;
     }on TimeoutException{
       if(mounted&&client==c)await lost('设备响应超时，请重新连接');
       return;
     }catch(_){failed=true;value='读取失败';}
     if(!mounted||c!=client)return;
     if(c.closed){await lost('连接已断开，请重新登录');return;}
     setState((){if(failed){failures.add(e.key);}else{failures.remove(e.key);}data[e.key]=value;readings[e.key]=current;});
   }
   final old=monitor.alerts();
   monitor.add(frame,interval);
   for(final a in monitor.alerts()){if(!old.contains(a))downloads?.log(a);}
   setState((){busy=false;status='上次查询 ${TimeOfDay.now().format(context)}';});
 }
 @override
 void dispose(){downloads?.dispose();timer?.cancel();client?.close();for(final t in [address,user,password,otp]){t.dispose();}super.dispose();}
 Widget destination()=>ValueListenableBuilder<TextEditingValue>(
   valueListenable:address,
   builder:(_,input,child){
     String hint='请核对目标设备，再输入密码';
     if(input.text.trim().isNotEmpty){
       try{hint='连接至 ${origin(input.text)}';}
       catch(_){hint='地址无效，请检查协议和路径';}
     }
     return Padding(padding:const EdgeInsets.only(bottom:12),child:Text(hint,style:Theme.of(context).textTheme.bodySmall));
   });
 Widget field(TextEditingController t,String label,{bool hidden=false})=>Padding(
   padding:const EdgeInsets.only(bottom:14),child:TextField(controller:t,enabled:!busy,obscureText:hidden,
   onChanged:t==address||t==user?(_)=>password.clear():null,
   autocorrect:false,enableSuggestions:false,autofocus:!Platform.isLinux&&(t==otp||t==address),textInputAction:t==password||t==otp?TextInputAction.done:TextInputAction.next,
   onSubmitted:t==password||t==otp?(_)=>submit():null,decoration:InputDecoration(labelText:label,
   prefixIcon:Icon(t==address?Icons.dns_outlined:t==user?Icons.person_outline:t==otp?Icons.pin_outlined:Icons.lock_outline),
   suffixIcon:IconButton(
      autofocus:Platform.isLinux && (t==address||t==otp),
      tooltip:'输入$label',icon:const Icon(Icons.keyboard_outlined),
      onPressed:busy?null:()=>keypad(t,label,hidden)))));
 Future<void> settings(BuildContext ctx)async{
   if(demo){await showDialog<void>(context:ctx,builder:(c)=>AlertDialog(title:const Text('离线体验'),
     content:const Text('登录后可设置优先连接地址。Ctrl + 1 至 6 切换入口，L1、R1 切换主页面。'),
     actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('关闭'))]));return;}
   await showDialog<void>(context:ctx,builder:(_)=>ConnectionOptions(profiles,client!));
 }
 Future<void> navigate(int i)async{
   if(!online||busy)return;
   timer?.cancel();
   int? next=i;
   while(mounted&&online&&next!=null&&next!=0){
     final selected=next;
     if(selected==4){await showJobs(context,downloads!);break;}
     if(selected==5){await settings(context);break;}
     next=await Navigator.push<int>(context,MaterialPageRoute(builder:(ctx){
       final content=switch(selected){
         1=>FilesPage(downloads:downloads,client:client,preview:demo),
         2=>GamesPage(downloads:downloads,client:client,profiles:profiles,account:user.text.trim()),
         _=>AppsPage(client:client,preview:demo)
       };
       return Dock(content,selected,(dest){
         if(dest==4){showJobs(ctx,downloads!);return;}
         if(dest==5){settings(ctx);return;}
         if(dest!=selected)Navigator.maybePop(ctx,dest);
       },downloads!);
     }));
   }
   if(mounted&&online)schedule();
 }
 @override
 Widget build(BuildContext context){
   final page=screen();
   return online?Dock(page,0,navigate,downloads!):page;
 }
 Widget screen()=>Actions(actions:{
   GizletButtonIntent:CallbackAction<GizletButtonIntent>(onInvoke:(intent){
     if(online&&(intent.button==GizletButton.l1||intent.button==GizletButton.r1)){
       navigate(intent.button==GizletButton.l1?3:1);return true;
     }
     if(intent.button==GizletButton.b && (online||second||busy)){leave();return true;}
     if(intent.button==GizletButton.start&&!busy&&!online){submit();return true;}
     return null;
   })
 },child:Scaffold(
 appBar:AppBar(automaticallyImplyLeading:false,titleSpacing:12,
 title:Row(children:[
   const Icon(Icons.dns_rounded,size:24),const SizedBox(width:9),
   Expanded(child:Text(demo?'离线预览':'fnOS Manager',maxLines:1,overflow:TextOverflow.ellipsis)),
 ]),actions:[
 if(Platform.isWindows && !second && !busy)IconButton(tooltip:'更新频道',icon:const Icon(Icons.system_update_alt),
   onPressed:()=>showDialog<void>(context:context,builder:(_)=>Updates(profiles))),
 if(online)IconButton(tooltip:'系统升级',icon:const Icon(Icons.system_security_update_good),
   onPressed:busy?null:()async{
     timer?.cancel();
     await showDialog<void>(context:context,builder:(_)=>Maintenance(client));
     if(mounted&&online)schedule();
   }),
 if(online&&!demo)PopupMenuButton<int>(
 tooltip:'刷新间隔',initialValue:interval,onSelected:(i){setState(()=>interval=i);schedule();},
 itemBuilder:(_)=>[for(final i in [0,15,30,60])PopupMenuItem(value:i,child:Text(i==0?'仅手动':'每 $i 秒'))]),
 if(online&&!demo)IconButton(tooltip:'刷新',onPressed:busy?null:refresh,icon:const Icon(Icons.refresh)),
 if(online||second||busy)TextButton(onPressed:leave,child:Text(demo?'退出预览':online?'断开连接':'取消'))]),
 body:Frame(online?dashboard():loginPanel()),
 ));

 Widget loginPanel()=>LayoutBuilder(builder:(context,box){
   final theme=Theme.of(context);
   final split=!second&&box.maxWidth>=550&&box.maxHeight<600;
   final inputs=Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(second)field(otp,'六位验证码',hidden:true)
     else ...[field(address,'HTTPS 地址或设备 ID'),destination(),field(user,'用户名'),field(password,'密码',hidden:true)],
   ]);
   final actions=Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(!second)...[
       CheckboxListTile(controlAffinity:ListTileControlAffinity.leading,contentPadding:EdgeInsets.zero,
         title:const Text('记住设备和用户名'),value:remember,onChanged:busy?null:(v)=>setState((){remember=v==true;if(!remember)savePassword=false;})),
       if(Platform.isWindows)CheckboxListTile(controlAffinity:ListTileControlAffinity.leading,contentPadding:EdgeInsets.zero,
         title:const Text('记住密码'),subtitle:const Text('仅本机当前用户可解密'),value:savePassword,
         onChanged:busy||!remember?null:(v)=>setState(()=>savePassword=v==true)),
       if(hasDevice)TextButton(onPressed:busy?null:removeTrust,child:const Text('清除本机信任标识')),
       if(stored)TextButton(onPressed:busy?null:forget,child:const Text('清除本机登录信息')),
     ],
     if(second)CheckboxListTile(controlAffinity:ListTileControlAffinity.leading,
       contentPadding:EdgeInsets.zero,title:const Text('信任当前设备'),
       subtitle:const Text('仅限私人设备。记住地址、账号和设备标识，飞牛认可时免输验证码。'),
       value:trust,onChanged:busy?null:(v)=>setState((){trust=v==true;if(trust)remember=true;})),
     const SizedBox(height:8),
     FilledButton(onPressed:busy?null:submit,child:Text(second?'验证':'登录')),
     if(!second)TextButton(onPressed:busy?null:preview,child:const Text('离线体验 · 无需账号')),
   ]);
   return Center(child:SingleChildScrollView(padding:const EdgeInsets.symmetric(vertical:12),
     child:ConstrainedBox(constraints:BoxConstraints(maxWidth:split?820:470),
       child:Card(child:Padding(padding:EdgeInsets.all(split?16:24),child:Column(
         mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
           Row(children:[Mark(second?Icons.verified_user_outlined:Icons.storage_rounded),const SizedBox(width:12),
             Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
               Text(second?'两步验证':'连接飞牛 NAS',style:theme.textTheme.titleLarge),
               Text(second?'正在登录 ${address.text}':'支持 FN Connect 短链接和 HTTPS 地址',style:theme.textTheme.bodySmall),
             ])),
           ]),
           if(busy)const LinearProgressIndicator(),
           Notice(warning,error:true),
           Notice(status,error:!busy&&!second&&!status.startsWith('已清除')),
           const SizedBox(height:18),
           if(split)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
             Expanded(flex:6,child:inputs),const SizedBox(width:20),Expanded(flex:5,child:actions)])
           else ...[inputs,actions],
           Text('0.12.0 · 登录成功后更新本机记录，验证码不保存',style:theme.textTheme.bodySmall,textAlign:TextAlign.center),
         ]))))));
 });

 Widget dashboard()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const SizedBox(height:8),
   Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
     for(final g in [...groups.keys,"趋势","诊断"])ChoiceChip(
       autofocus:g=='概览',label:Text(g),selected:group==g,onSelected:(_)=>setState(()=>group=g)),
     Text(!demo?'$status · ${interval==0?'仅手动':'每 $interval 秒'}':status,style:Theme.of(context).textTheme.bodySmall),
   ]),
   SizedBox(height:4,child:busy?const LinearProgressIndicator():null),
   Expanded(child:SingleChildScrollView(key:PageStorageKey(group),padding:const EdgeInsets.symmetric(vertical:8),
     child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Notice(warning,error:true),
       if(failures.isNotEmpty)Notice('暂时不可用 · ${failures.join('、')}',error:true),
       for(final alert in monitor.alerts())Notice(alert,error:true),
       if(group=='趋势')Trends(monitor)
       else if(group=='诊断')Diagnostics(monitor,client,failures)
       else LayoutBuilder(builder:(context,bounds){
         final width=bounds.maxWidth;
         final cols=width>=1000?3:width>=570?2:1;
         return Wrap(spacing:12,runSpacing:12,children:[
           for(final k in groups[group]!)SizedBox(key:ValueKey(k),width:(width-12*(cols-1))/cols,
             child:MetricCard(k,data[k],reading:readings[k]))]);
       }),
       if(groups.containsKey(group))const Notice('网络和磁盘读写为原始采样值。分享前请移除设备信息。'),
     ]))),
 ]);
}

class MetricCard extends StatelessWidget {
  const MetricCard(this.name, this.detail, {super.key,this.reading});
  final Reading? reading;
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
      clipBehavior: Clip.antiAlias,

      child: ListTile(
        trailing:const Icon(Icons.chevron_right),
        onTap:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
          scrollable:true,title:Text(name),
          content:SizedBox(width:480,child:SelectableText(value,style:Theme.of(ctx).textTheme.bodyMedium?.copyWith(height:1.7))),
          actions:[
            if(detail!=null)TextButton(onPressed:(){Navigator.pop(ctx);copy(context);},child:const Text('复制全部')),
            FilledButton(autofocus:true,onPressed:()=>Navigator.pop(ctx),child:const Text('关闭')),
          ])),
        contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:6),
        title:Row(children:[
          Icon(const {'CPU':Icons.memory,'内存':Icons.developer_board,'网络':Icons.lan_outlined,
          '空间容量':Icons.pie_chart_outline,'运行时间':Icons.schedule,'GPU':Icons.monitor,
          '磁盘读写':Icons.swap_vert,'系统版本':Icons.info_outline,'主机':Icons.dns_outlined}[name]??Icons.storage,
          size:19,color:Theme.of(context).colorScheme.primary),
          const SizedBox(width:8),Expanded(child:Text(name,style:Theme.of(context).textTheme.titleMedium)),
          IconButton(
          tooltip: '复制$name',
          onPressed: detail == null ? null : () => copy(context),
          icon: const Icon(Icons.copy_outlined, size: 20),
        )]),
        subtitle: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          SelectableText(reading?.text ?? value.split('\n').first,style:Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight:FontWeight.w500,height:1.5)),const SizedBox(height:6),
          if(reading?.fraction!=null) Padding(padding:const EdgeInsets.symmetric(vertical:6),
            child:LinearProgressIndicator(value:reading!.fraction,minHeight:6)),
        ]),
      ),
    );
  }
}
