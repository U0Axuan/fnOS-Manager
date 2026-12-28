import 'package:crypto/crypto.dart' as digest;
import 'file_ops.dart';
import 'center.dart';
import 'transfer.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart' show CryptoUtils;
import 'package:pointycastle/export.dart';

String origin(String input) {
  final text = input.trim();
  final match = RegExp(r'^(?:(?:https://)?fnos\.net/)?([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)/?$',caseSensitive:false).firstMatch(text);
  if (match != null) return 'https://${match[1]!.toLowerCase()}.fnos.net';
  if (!text.toLowerCase().startsWith('https://') || text.contains('\\') || text.contains('@')) {
    throw const FormatException('Invalid address');
  }
  final u = Uri.parse(text);
  if (u.scheme != 'https' || u.host.isEmpty || u.host=='fnos.net' || u.userInfo.isNotEmpty ||
      u.hasQuery || u.hasFragment || (u.path.isNotEmpty && u.path != '/')) {
    throw const FormatException('HTTPS origin required');
  }
  return u.origin;
}

Uri endpoint(String input) {
  return Uri.parse(origin(input)).replace(scheme:'wss',path:'/websocket',query:'type=main');
}

typedef Json = Map<String,dynamic>;
const methods = {
  '主机':'appcgi.sysinfo.getHostName','系统版本':'appcgi.sysinfo.getTrimVersion',
  '运行时间':'appcgi.sysinfo.getUptime','CPU':'appcgi.resmon.cpu',
  '内存':'appcgi.resmon.mem','网络':'appcgi.resmon.net',
  'GPU':'appcgi.resmon.gpu','磁盘读写':'appcgi.resmon.disk',
  '物理磁盘':'stor.listDisk','存储信息':'stor.general','空间容量':'stor.calcSpace'
};
bool accepted(String method,Json r) => r['result']=='succ' ||
  (method=='stor.listDisk' && !r.containsKey('result') && !r.containsKey('errno') && r['disk'] is List);
final _rng=Random.secure();
Uint8List randomBytes(int n)=>Uint8List.fromList(List.generate(n,(_)=>_rng.nextInt(256)));
Uint8List bytes(String text)=>Uint8List.fromList(utf8.encode(text));
Uint8List crypt(bool encrypt,Uint8List key,Uint8List iv,Uint8List data){
  final cipher=PaddedBlockCipher('AES/CBC/PKCS7')
    ..init(encrypt,PaddedBlockCipherParameters<ParametersWithIV<KeyParameter>,Null>(
      ParametersWithIV(KeyParameter(key),iv),null));
  return cipher.process(data);
}
String sign(Uint8List key,String s){
 final h=HMac(SHA256Digest(),64)..init(KeyParameter(key));
 return base64Encode(h.process(bytes(s)))+s;
}
class Client {
 final _http=HttpClient()..connectionTimeout=const Duration(seconds:12);
 WebSocket? _ws;
 final _pending=<String,Completer<Json>>{};
 final _folders=<String,FolderReply>{};
 late Uri _base;
 Uri get base=>_base;
 CenterSession? _center;
 AppCenter get apps{
   final center=_center;
   if(closed||center==null)throw const CenterError('请重新登录');
   return AppCenter(center.call);
 }
 String? _uid,_uploadToken;
 Uint8List? _key;
 String? _challenge;
 late final RSAPublicKey _rsa;
 String get identity=>digest.sha256.convert(utf8.encode('${_rsa.modulus}:${_rsa.exponent}')).toString();
 late final String _si;
 String _did=base64UrlEncode(randomBytes(30));
 String get deviceId=>_did;
 bool requestTrust=false;
 bool trustDeclined=false;
 void useDevice(String id){
   if(_ws!=null||_challenge!=null||!validDeviceId(id))throw StateError('Invalid device');
   _did=id;
 }
 Json verification(String otp)=>{'req':'user.2fa.loginVerify','code':otp,
   'accessToken':_challenge,'stay':0,'isTrustedDevice':requestTrust};
 bool closed=false;
 Future<void> open(String address) async {
   final uri=endpoint(address);
   _base=Uri.parse(origin(address));
   final req=await _http.getUrl(uri.replace(scheme:'https'));
   req.followRedirects=false;
   final nonce=base64Encode(randomBytes(16));
   req.headers..set('Connection','Upgrade')..set('Upgrade','websocket')
    ..set('Sec-WebSocket-Key',nonce)..set('Sec-WebSocket-Version','13');
   final res=await req.close().timeout(const Duration(seconds:15));
   final expected=base64Encode(SHA1Digest().process(bytes('${nonce}258EAFA5-E914-47DA-95CA-C5AB0DC85B11')));
   if(res.statusCode!=101 || res.headers.value('sec-websocket-accept')!=expected || closed){
     throw StateError('Handshake');
   }
   final socket=await res.detachSocket();
   if(closed){socket.destroy();throw StateError('Closed');}
   final ws=WebSocket.fromUpgradedSocket(socket,serverSide:false);
   _ws=ws;
   ws.listen((frame){
     if(frame is! String || frame.length>2097152)return;
     try{final r=jsonDecode(frame);if(r is Json){
       final id=r['reqid'];
       final folder=_folders[id];
       try{
         final done=folder==null?r:folder.add(r);
         if(done!=null)_pending.remove(id)?.complete(done);
       }on FileProblem catch(e){_pending.remove(id)?.completeError(e);}
     }}
     on FormatException {return;}
   },onDone:close,onError:(Object e)=>close());
   final pub=await _call({'req':'util.crypto.getRSAPub'});
   if(pub['result']!='succ'||pub['si']==null)throw StateError('Key unavailable');
   _si=pub['si'].toString();
   _rsa=CryptoUtils.rsaPublicKeyFromPem(pub['pub']);
   if(_rsa.modulus!.bitLength<2048)throw StateError('Invalid public key');
 }
 Future<Json> _call(Json body,{Uint8List? aes,Uint8List? iv}) async{
   if(closed)throw StateError('Closed');
   final id='${DateTime.now().millisecondsSinceEpoch}${randomBytes(6).map((b)=>b.toRadixString(16).padLeft(2,'0')).join()}';
   final raw=jsonEncode({...body,'reqid':id});
   var wire=raw;
   if(aes!=null){
     final random=FortunaRandom()..seed(KeyParameter(randomBytes(32)));
     final rsa=PKCS1Encoding(RSAEngine())..init(true,ParametersWithRandom(PublicKeyParameter<RSAPublicKey>(_rsa),random));
     wire=jsonEncode({'req':'encrypted','rsa':base64Encode(rsa.process(aes)),
       'iv':base64Encode(iv!),'aes':base64Encode(crypt(true,aes,iv,bytes(raw)))});
   }else if(_key!=null){wire=sign(_key!,raw);}
   final reply=Completer<Json>();_pending[id]=reply;
   if(body['req']=='file.ls'||body['req']=='file.download')_folders[id]=FolderReply();
   try{_ws!.add(wire);return await reply.future.timeout(const Duration(seconds:15));}
   finally{_folders.remove(id);_pending.remove(id);}
 }
 Future<bool> login(String username,String password,{String? otp}) async{
   final k=randomBytes(32),iv=randomBytes(16);
   try{
     final r=await _call({'si':_si,'deviceType':'Browser','deviceName':'fnOS Manager','did':_did,
       if(otp==null)...{'req':'user.login','user':username,'password':password,'stay':false}
       else ...verification(otp)
     },aes:k,iv:iv);
     if(r['result']!='succ')throw StateError('Login');
     if(otp==null && r['isBindTwofaSecret']==true && r['accessToken'] is String && r['token']==null){
       _challenge=r['accessToken'];return false;
     }
     if((r['token']==null&&r['ticket']==null)||r['secret']==null)throw StateError('Incomplete');
     trustDeclined=r['isTrustedDevice']==false;
     _uploadToken=r['token'] is String?r['token']:null;
     _uid=r['uid']?.toString();
     _key=crypt(false,k,iv,base64Decode(r['secret']));_challenge=null;
     if(r['ticket'] is String&&r['ticket'].isNotEmpty){
       try{_center=await CenterSession.exchange(_base,r['ticket']);}catch(_){_center=null;}
     }
     if(closed){_center?.close();throw StateError('Closed');}
     if(r['token'] is String)_center??=CenterSession(_base,r['token']);
     return true;
   }finally{k.fillRange(0,k.length,0);}
 }
 Future<Json> diskRead(String disk,bool smart){
   if(_key==null||closed)throw StateError('Disconnected');
   return _call(diskQuery(disk,smart));
 }
 Future<Json?> read(String method) async{
   if(_key==null||!methods.containsValue(method))throw StateError('Unavailable');
   final r=await _call({'req':method,if(method=='stor.listDisk')'noHotSpare':false});
   if(!accepted(method,r))return null;
   return r['data'] is Json?r['data'] as Json:r;
 }
 Future<List<NasItem>> folder(String? path)async{
   if(_key==null||closed)throw const FileProblem('请重新登录');
   final r=await _call({'req':'file.ls',if(path!=null)'path':path});
   return entries(r,path,_uid);
 }
 Future<void> changeFile(FilePlan plan,void Function(int) report)async{
   final key=_key,token=_uploadToken;
   if(key==null||closed)throw const FileProblem('请重新登录');
   if(plan.action==Change.upload&&(token==null||token.isEmpty))throw const FileProblem('当前会话无法上传');
   final r=await _call(plan.request());
   if(rejected(r)||r['result']!='succ')throw const FileProblem('未确认操作结果，请刷新目录核对');
   if(plan.action==Change.upload){
     if(closed)throw const FileProblem('连接已断开');
     await sendLocal(_http,base,plan,r,token!,(path)=>sign(key,path).substring(0,44),report);
     if(!(await folder(plan.path)).any((f)=>f.name==plan.argument&&!f.folder&&f.size==plan.size)){
       throw const FileProblem('未能核实上传结果，请刷新目录核对');
     }
   }
 }
 Future<Uri> downloadLink(NasItem item)async{
   if(_key==null||closed||item.folder||item.path.isEmpty)throw const FileProblem('文件不可用');
   final r=await _call({'req':'file.download','files':[item.path]});
   return fileLink(_base,r);
 }
 void close(){
   if(closed)return;
   closed=true;_uploadToken=null;_center?.close();_center=null;_challenge=null;_key?.fillRange(0,_key!.length,0);_key=null;
   for(final p in _pending.values){p.completeError(StateError('Disconnected'));}
   _pending.clear();_ws?.close();_http.close(force:true);
 }
}

bool validDisk(String disk)=>RegExp(r'^(sd[a-z]+|hd[a-z]+|vd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+)$').hasMatch(disk);
Json diskQuery(String disk,bool smart){
  if(!validDisk(disk))throw const FormatException('Unsupported device');
  return {'req':smart?'stor.diskSmart':'stor.diskHealth','wakeup':false,
    if(smart)'disk':disk else 'disks':[disk]};
}

bool validDeviceId(Object? id)=>id is String&&RegExp(r'^[A-Za-z0-9_-]{40}$').hasMatch(id);
