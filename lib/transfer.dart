import 'dart:async';
import 'dart:io';

class FileProblem implements Exception {
  const FileProblem(this.message);
  final String message;
}

bool rejected(Map r)=> (r['errno']!=null && r['errno'].toString()!='0') ||
    (r['result']!=null && !const ['succ','success','doing',''].contains(r['result']));

class FolderReply {
  final files=<dynamic>[];
  final links=<dynamic>[];
  Map<String,dynamic>? add(Map<String,dynamic> r){
    final data=r['data'];
    final rows=r['files']??(data is Map?data['files']:null);
    if(rejected(r))return r;
    if(rows is List)files.addAll(rows);
    final download=r['download']??(data is Map?data['download']:null);
    if(download is List)links.addAll(download);
    if(r['result']=='doing')return null;
    if(files.length>100000)throw const FileProblem('目录过大，请在飞牛端分组后重试');
    if((r['result']??'')==''&&!r.containsKey('errno')&&!r.containsKey('errmsg')&&!r.containsKey('uver')&&download==null&&!r.containsKey('url'))return null;
    if(links.isNotEmpty)return {...r,'download':links};
    return {...r,'files':files};
  }
}

class NasItem {
  const NasItem(this.name,this.path,this.folder,this.size);
  final String name,path;
  final bool folder;
  final int? size;
}

bool segment(String name)=>name.isNotEmpty && name!='.' && name!='..' &&
 !RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(name);

List<NasItem> entries(Map reply,String? parent,String? uid){
  final rows=reply['files'];
  if(rejected(reply)||rows is! List||(reply['result']==null&&reply['errno']==null&&reply['errmsg']?.toString().isNotEmpty==true)){
    throw const FileProblem('无法列出目录，请检查文件访问权限');
  }
  final result=<NasItem>[];
  for(final row in rows.whereType<Map>()){
    final name=row['name'];
    if(name is! String||!segment(name))continue;
    final explicit=row['path']?.toString().replaceFirst(RegExp('^/'),'')??'';
    final v=row['v']??row['vid'],user=row['uid']??uid;
    String path='';
    if(parent!=null){
      path='$parent/$name';
    }else if(RegExp(r'^vol\d+/').hasMatch(explicit)&&explicit.split('/').every(segment)){
      path=explicit.endsWith('/$name')?explicit:'$explicit/$name';
    }else if(RegExp(r'^\d+$').hasMatch('$v')&&RegExp(r'^\d+$').hasMatch('$user')){
      path='vol$v/$user/$name';
    }
    final size=int.tryParse('${row['size']}');
    result.add(NasItem(name,path,row['dir']==true||row['dir'].toString()=='1',size!=null&&size>=0?size:null));
  }
  result.sort((a,b)=>a.folder==b.folder?a.name.compareTo(b.name):a.folder?-1:1);
  return result;
}

Uri fileLink(Uri base,Map reply){
  if(rejected(reply))throw const FileProblem('服务器拒绝下载，请检查权限');
  final data=reply['data'] is Map?reply['data'] as Map:reply;
  final list=reply['download']??data['download'];
  final item=list is List&&list.isNotEmpty?list.first:list??data;
  if(item is Map && rejected(item))throw const FileProblem('文件不可下载，请刷新目录');
  final value=item is String?item:item is Map?
    (item['url']??item['uri']??item['downloadUrl']??item['href']??item['link']??item['src']??item['location']):null;
  if(value is! String||value.trim().isEmpty)throw const FileProblem('未取得文件下载链接');
  final uri=base.resolve(value);
  if(uri.scheme!='https'||uri.userInfo.isNotEmpty||uri.origin!=base.origin||uri.hasFragment){
    throw const FileProblem('已拒绝非同源或不安全的下载地址');
  }
  return uri;
}

String localName(String name){
  if(!segment(name))throw const FileProblem('文件名无效');
  var safe=name.replaceAll(RegExp(r'[<>:"|?*\u202a-\u202e\u2066-\u2069]'),'_').replaceAll(RegExp(r'[ .]+$'),'');
  if(safe.isEmpty)throw const FileProblem('文件名无效');
  if(RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9]) *(\.|$)',caseSensitive:false).hasMatch(safe))safe='_$safe';
  return safe;
}

class Transfer {
  HttpClient? _http;
  bool cancelled=false;
  Completer<void>? _gate;
  bool get paused=>_gate!=null;
  void pause(){if(!cancelled)_gate??=Completer<void>();}
  void resume(){_gate?.complete();_gate=null;}
  Future<void> ready()async{
    while(_gate!=null){await _gate!.future;}
    check();
  }
  void cancel(){cancelled=true;resume();_http?.close(force:true);}
  void check(){if(cancelled)throw const FileProblem('已取消下载');}

  Future<File> fetch(Uri uri,NasItem item,Directory dir,void Function(int,int?) progress)async{
    return save(read(uri,item),dir,item.name,item.size,progress);
  }

  Stream<List<int>> read(Uri uri,NasItem item,{int offset=0,String? tag,void Function(String)? onTag})async*{
    int retries=0;
    if(offset>0&&(tag==null||item.size==null||offset>=item.size!))throw const FileProblem('无法续传');
    int? total=item.size;
    while(true){
      await ready();
      final http=_http=HttpClient()..autoUncompress=false..connectionTimeout=const Duration(seconds:15);
      try{
        final req=await http.getUrl(uri);
        req.followRedirects=false;
        req.headers.set('Accept-Encoding','identity');
        if(offset>0){
          req.headers.set('Range','bytes=$offset-');
          req.headers.set('If-Range',tag!);
        }
        final res=await req.close().timeout(const Duration(seconds:25));
        final etag=res.headers.value('etag');
        if(offset==0){
          if(res.statusCode!=200)throw FileProblem('下载失败（HTTP ${res.statusCode}），请刷新后重试');
          if(etag!=null&&etag.startsWith('"')&&etag.endsWith('"'))tag=etag;
          if(tag!=null)onTag?.call(tag);
          if(res.contentLength>=0)total??=res.contentLength;
        }else if(res.statusCode!=206||etag!=tag||
          res.headers.value('content-range')!='bytes $offset-${total!-1}/$total'){
          throw const FileProblem('文件已改变或服务器不支持续传，请重新下载');
        }
        final type=res.headers.contentType?.mimeType;
        if(res.headers.value('content-disposition')==null&&
           ((type=='text/html'&&!RegExp(r'\.html?$',caseSensitive:false).hasMatch(item.name))||
            (type=='application/json'&&!item.name.toLowerCase().endsWith('.json')))){
          throw const FileProblem('服务器返回了提示页面，请重新登录');
        }
        if(res.contentLength>=0&&total!=null&&res.contentLength!=total-offset){
          throw const FileProblem('文件大小已改变，请刷新目录');
        }
        await for(final chunk in res.timeout(const Duration(seconds:30))){
          await ready();
          offset+=chunk.length;
          if(total!=null&&offset>total)throw const FileProblem('内容超出预期大小');
          yield chunk;
        }
        if(total==null||offset==total)return;
        throw const HttpException('Incomplete');
      }catch(e){
        check();
        if((e is! SocketException&&e is! HttpException&&e is! TimeoutException)||
            total==null||offset<=0||offset>=total||tag==null||retries++>=2)rethrow;
      }finally{http.close(force:true);}
    }
  }

  Future<File> save(Stream<List<int>> stream,Directory dir,String name,int? size,void Function(int,int?) progress,{File? checkpoint,int start=0})async{
    check();
    final safe=localName(name);
    await dir.create(recursive:true);
    final temp=checkpoint==null?await dir.createTemp('.fnos-'):null;
    final partial=checkpoint??File('${temp!.path}/data.part');
    if(checkpoint!=null){
      if(start==0){await partial.create(exclusive:true);}
      else if(await FileSystemEntity.type(partial.path,followLinks:false)!=FileSystemEntityType.file||
        await partial.length()!=start){throw const FileProblem('临时文件已改变');}
    }
    try{
      final handle=await partial.open(mode:start==0?FileMode.write:FileMode.append);
      int count=start;
      final clock=Stopwatch()..start();
      try{
        await for(final chunk in stream){
          await ready();
          count+=chunk.length;
          if(size!=null&&count>size)throw const FileProblem('下载内容超过预期大小');
          await handle.writeFrom(chunk);
          if(clock.elapsedMilliseconds>=150){progress(count,size);clock.reset();}
        }
        await handle.flush();
      }finally{await handle.close();}
      check();
      if(size!=null&&count!=size)throw const FileProblem('文件未下载完整，请重试');
      final dot=safe.lastIndexOf('.');
      for(var i=0;i<1000;i++){
        check();
        final dest=File('${dir.path}/${i==0?safe:safe.replaceRange(dot>0?dot:safe.length,dot>0?dot:safe.length,' ($i)')}');
        try{await dest.create(exclusive:true);}on PathExistsException{continue;}
        try{
          check();
          final result=await partial.rename(dest.path);
          progress(count,size);
          return result;
        }catch(_){if(await partial.exists())await dest.delete();rethrow;}
      }
      throw const FileProblem('同名文件过多，请更换目录');
    }finally{if(temp!=null&&await temp.exists())await temp.delete(recursive:true);}
  }
}
