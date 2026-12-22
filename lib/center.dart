import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef RecordMap=Map<String,dynamic>;
typedef Call=Future<dynamic> Function(String path,{RecordMap? body,Map<String,String>? query});
class CenterError implements Exception {
  const CenterError(this.message);
  final String message;
}

class CenterSession{
  CenterSession(this.origin,this._cookie);
  static Future<CenterSession> exchange(Uri origin,String ticket)async{
    final session=CenterSession(origin,null);
    try{
      final req=await session._http.postUrl(origin.resolve('/app/ticket'));
      req.followRedirects=false;
      req.headers.contentType=ContentType.json;
      req.add(utf8.encode(jsonEncode({'ticket':ticket})));
      final res=await req.close().timeout(const Duration(seconds:12));
      if(res.statusCode!=200)throw const CenterError('应用会话未建立');
      session._cookie=res.cookies.firstWhere((cookie)=>cookie.name=='ost').value;
      await res.drain<void>().timeout(const Duration(seconds:10));
      return session;
    }catch(_){session.close();rethrow;}
  }
  final Uri origin;
  String? _cookie;
  final _http=HttpClient()..connectionTimeout=const Duration(seconds:12);
  void close(){_cookie=null;_http.close(force:true);}
  Future<dynamic> call(String path,{RecordMap? body,Map<String,String>? query})async{
    const get={'app/installed','app/list','app/detail','sysconfig','download/status','install/info','update/info'};
    const post={'download/task','install/task','update/task','install/status','update/status','start/check','start/start'};
    final cookie=_cookie;
    if(cookie==null||origin.scheme!='https'||!(body==null?get:post).contains(path)){
      throw const CenterError('应用中心会话不可用，请重新登录');
    }
    final url=origin.replace(path:'/app-center/v1/$path',queryParameters:{'language':'zh-CN',...?query});
    final req=await _http.openUrl(body==null?'GET':'POST',url);
    req.followRedirects=false;
    req.cookies.add(Cookie('ost',cookie));
    req.headers.set('language','zh-CN');
    req.headers.set('Origin',origin.origin);
    req.headers.set('Referer','${origin.origin}/');
    if(body!=null){
      req.headers.contentType=ContentType.json;
      req.add(utf8.encode(jsonEncode({...body,'language':'zh-CN'})));
    }
    final response=await req.close().timeout(const Duration(seconds:30));
    final raw=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:30));
    if(response.statusCode!=200)throw CenterError('应用中心 HTTP ${response.statusCode}，请检查登录状态和权限');
    final data=jsonDecode(raw);
    if(data is! RecordMap||data['code']?.toString()!='0'){
      final code=data is Map?int.tryParse('${data['code']}'):null;
      throw CenterError('应用中心拒绝请求（${code??'未知状态'}），请检查权限或使用飞牛桌面');
    }
    return data['data'];
  }
}

List<RecordMap> rows(dynamic raw){
  final list=raw is Map?raw['list']??raw['apps']??raw['items']:raw;
  if(list is! List)throw const CenterError('未识别应用列表，请使用飞牛桌面');
  return list.whereType<RecordMap>().where((e)=>appId(e).isNotEmpty).toList();
}
String appId(Map r)=>(r['appName']??r['appKey']??r['id']??r['name']??'').toString().trim();
String version(Map r)=>(r['installedVersion']??r['version']??'').toString().trim();
int? volume(Map r)=>int.tryParse('${r['installedVolumeID']??r['installVolumeID']??r['volumeID']}');
bool newer(String next,String old){
  final numeric=RegExp(r'^\d+(\.\d+)*$');
  if(!numeric.hasMatch(next)||!numeric.hasMatch(old))return false;
  final a=next.split('.').map(BigInt.parse).toList(),b=old.split('.').map(BigInt.parse).toList();
  for(int i=0;i<a.length||i<b.length;i++){
    final delta=(i<a.length?a[i]:BigInt.zero)-(i<b.length?b[i]:BigInt.zero);
    if(delta!=BigInt.zero)return delta>BigInt.zero;
  }
  return false;
}

Uri? entry(Uri origin,Map app){
  final service=app['appServiceInfo'];
  final urls=service is Map?service['urls']:null;
  for(final value in [if(urls is List)...urls else urls,app['url'],app['entryUrl']]){
    if(value==null)continue;
    final raw=value is Map?value['url']??value['path']??'/':value;
    if(raw is! String||raw.isEmpty||raw.contains('\\')||raw.startsWith('//'))continue;
    try{
      var uri=origin.resolve(raw);
      if(uri.scheme!='https'||uri.host!=origin.host||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment)continue;
      if(value is Map&&!uri.path.startsWith('/app/')){
        final port=int.tryParse('${value['port']}');
        if(port!=null&&port>0&&port<=65535){
          if(value['protocol']?.toString().toLowerCase()=='http'&&port!=origin.port)continue;
          uri=uri.replace(port:port);
        }
      }
      if(uri.path=='/'&&uri.port==origin.port)continue;
      return uri;
    }on FormatException{continue;}
  }
  return null;
}

class AppCenter{
  AppCenter(this.call,{this.delay=const Duration(seconds:2)});
  final Call call;
  final Duration delay;
  bool disposed=false,working=false;
  void check(){
    if(disposed)throw const CenterError('已退出，已提交的任务可能继续运行');
  }
  Future<List<RecordMap>> installed()async=>rows(await call('app/installed'));
  Future<List<RecordMap>> catalog()async{
    final all=<String,RecordMap>{};
    for(int page=1;page<=30;page++){
      check();
      final data=await call('app/list',query:{'limit':'200','page':'$page'});
      final before=all.length;
      for(final r in rows(data)){all[appId(r)]=r;}
      final total=data is Map?int.tryParse('${data['total']}'):null;
      if(total==null||all.length>=total||all.length==before)break;
    }
    return all.values.toList();
  }
  Future<RecordMap> poll(String stage,String id,void Function(String) report)async{
    for(int i=0;i<300;i++){
      check();
      final data=stage=='download'?await call('download/status',query:{'downloadTaskId':id}):
        await call('$stage/status',body:{'taskId':id});
      if(data is! RecordMap)throw const CenterError('任务状态未知，请在飞牛桌面核对');
      final status=data['status'].toString();
      if(status=='2')return data;
      if(status!='1'&&status!='0')throw const CenterError('任务失败或状态未知，请在飞牛桌面查看详情');
      report(stage=='download'?'NAS 正在下载安装包…':stage=='install'?'正在安装…':'正在升级…');
      await Future<void>.delayed(delay);
    }
    throw const CenterError('等待超时，任务可能仍在运行，请勿重复提交');
  }
  static void validate(Map info){
    final wizard=info['wizardInfo'];
    final deps=info['installDepApps'];
    if(info['hasWizard']==true||wizard is Map&&wizard['hasWizard']==true||
       info['needLicense']==true||info['needConfirm']==true||info['needAuth']==true||
       info['packageRisk']!=null||info['canInstall']==false||info['canUpgrade']==false||
       deps is List&&deps.any((e)=>e is! Map||e['status']!='running')){
      throw const CenterError('需要处理向导、依赖、权限或兼容性，请前往飞牛应用中心');
    }
  }
  Future<bool> apply(RecordMap target,RecordMap? old,int vol,
      Future<bool> Function(Map info) confirm,void Function(String) report) async{
    if(working)throw const CenterError('已有任务正在执行');
    working=true;
    try{
      check();
      final id=appId(target),v='${target['version']??''}',source='${target['sourceID']??''}';
      final stage=old==null?'install':'update';
      if(id.isEmpty||v.isEmpty||source.isEmpty||vol<=0||
        old!=null&&(appId(old)!=id||!newer(v,version(old))||volume(old)!=null&&volume(old)!=vol)){
        throw const CenterError('请核对来源、目标版本和原安装卷');
      }
      report('核对应用详情…');
      final detail=await call('app/detail',query:{'appName':id,'version':v});
      if(detail is! Map||appId(detail)!=id||detail['version']!=v||
          detail['sourceID']!=null&&detail['sourceID'].toString()!=source){
        throw const CenterError('商店信息已变化，请刷新');
      }
      validate(detail);
      check();
      report('准备下载…');
      final ticket=await call('download/task',body:{'packageSourceType':'cloud','appName':id,'version':v,'sourceID':source,'volumeID':vol});
      final taskId=ticket is Map?ticket['downloadTaskId']:null;
      if(taskId is! String||taskId.isEmpty)throw const CenterError('下载任务号缺失，请核对 NAS 状态');
      final result=await poll('download',taskId,report);
      validate(result);
      if(result['appName']!=null&&result['appName']!=id||result['version']!=null&&result['version']!=v){
        throw const CenterError('下载的软件包与目标不符，已停止');
      }
      check();
      final info=await call('$stage/info',query:{'appName':id,'version':v,'packageType':'cloud',if(old!=null)'updateVersion':v});
      if(info is! Map||info.isEmpty)throw const CenterError('无法验证安装信息，请使用飞牛桌面');
      validate(info);
      if(info['appName']!=null&&info['appName']!=id||
          info['updateVersion']!=null&&info['updateVersion']!=v||
          old!=null&&volume(info)!=null&&volume(info)!>0&&volume(info)!=vol){
        throw const CenterError('安装信息与所选应用或原卷不匹配，请使用飞牛桌面');
      }
      final type=info['installType']??old?['installType']??(detail['appDetail'] is Map?detail['appDetail']['installType']:null);
      if(type!='volume'&&type!='root')throw const CenterError('未知安装类型，请使用飞牛桌面');
      check();
      if(!await confirm({...info,'installType':type}))return false;
      check();
      final live=(await installed()).where((e)=>appId(e)==id).toList();
      if(old==null?live.isNotEmpty:live.length!=1||version(live.first)!=version(old)||
          volume(live.first)!=null&&volume(live.first)!=vol){
        throw const CenterError('已安装版本发生变化，请刷新');
      }
      check();
      final task=await call('$stage/task',body:{
        'appName':id,if(old==null)'version':v else 'updateVersion':v,
        'packageType':'cloud','customParameters':[],
        'systemParameters':{'agreedToProtocol':true,'installVolumeID':type=='root'?0:vol,
          'dataVolumeId':vol,'immediateStart':old==null||old['status']=='running','apiScope':{}}
      });
      final tid=task is Map?task['taskId']:null;
      if(tid is! String||tid.isEmpty)throw const CenterError('任务号未知，请在飞牛桌面查看，勿重复提交');
      await poll(stage,tid,report);
      if(!(await installed()).any((e)=>appId(e)==id&&version(e)==v)){
        throw const CenterError('任务已结束，尚未核实新版本，请稍后刷新');
      }
      return true;
    }finally{working=false;}
  }
}
