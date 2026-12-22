import 'dart:io';
import 'dart:convert';
import 'transfer.dart';

const recycle='fnOS Manager 回收站';
String parentOf(String path)=>path.substring(0,path.lastIndexOf('/'));
bool validRemote(String path)=>RegExp(r'^vol[0-9]+/[^/]+/').hasMatch(path)&&path.split('/').every(segment);
void validName(String value){
  if(!segment(value)||value!=value.trim()||utf8.encode(value).length>255||
    RegExp(r'[\u202a-\u202e\u2066-\u2069]').hasMatch(value)){
    throw const FileProblem('名称无效，请检查分隔符、空格或长度');
  }
}

enum Change{mkdir,rename,copy,move,upload}
class FilePlan{
  final Change action;
  final String path,argument;
  final File? local;
  final int? size,modified;
  const FilePlan(this.action,this.path,[this.argument='',this.local,this.size,this.modified]);
  Map<String,dynamic> request(){
    if(!validRemote(path))throw const FileProblem('请在个人目录下操作');
    switch(action){
      case Change.mkdir:
      case Change.upload:
        validName(argument);
        if(action==Change.upload&&(size==null||size!<0||local==null||modified==null)){
          throw const FileProblem('本地文件信息不完整');
        }
        return {'req':action==Change.mkdir?'file.mkdir':'file.checkUpload',
          'path':'/$path/$argument',if(action==Change.upload)...{'size':size,'overwrite':0}};
      case Change.rename:
        validName(argument);
        return {'req':'file.rename','path':'/$path','newName':argument};
      case Change.copy:
      case Change.move:
        if(!validRemote(argument)||argument==parentOf(path)||argument==path||argument.startsWith('$path/')){
          throw const FileProblem('请选择其他目录，不能操作到自身或子目录');
        }
        return {'req':action==Change.copy?'file.cp':'file.mv','files':['/$path'],'pathTo':'/$argument','overwrite':2};
    }
  }
}

Future<void> sendLocal(HttpClient http,Uri base,FilePlan plan,Map check,String token,
    String Function(String) signature,void Function(int) report)async{
  final file=plan.local!;
  final name=check['uploadName']??plan.argument;
  if(name is! String||!segment(name)||!(name==plan.argument||name.startsWith('${plan.argument}.~#'))||
      ['skip','completed','from'].any((k)=>check[k]!=null&&check[k].toString()!='0')){
    throw const FileProblem('同名冲突或存在未完成的上传，请核对后再试');
  }
  final stat=await file.stat();
  if(stat.type!=FileSystemEntityType.file||stat.size!=plan.size||stat.modified.millisecondsSinceEpoch!=plan.modified||
      await FileSystemEntity.isLink(file.path))throw const FileProblem('文件已改变，请重新选择');
  final path='/${plan.path}/$name'.split('/').map(Uri.encodeComponent).join('/');
  final boundary='fnos${DateTime.now().microsecondsSinceEpoch}';
  final prefix=utf8.encode('--$boundary\r\nContent-Disposition: form-data; name="trim-upload-file"; filename="${plan.argument.replaceAll('"','%22')}"\r\nContent-Type: application/octet-stream\r\n\r\n');
  final end=utf8.encode('\r\n--$boundary--\r\n');
  final req=await http.postUrl(base.resolve('/upload'));
  req.followRedirects=false;
  req.headers..set('Content-Type','multipart/form-data; boundary=$boundary')
    ..set('Trim-Path',path)..set('Trim-Token',token)..set('Trim-Sign',signature(path))
    ..set('Trim-Overwrite','0')..set('Trim-From','0')..set('Trim-Mtim',plan.modified!~/1000);
  req.contentLength=prefix.length+stat.size+end.length;
  try{
    req.add(prefix);
    int n=0;final timer=Stopwatch()..start();
    await req.addStream(file.openRead().map((chunk){n+=chunk.length;if(n==stat.size||timer.elapsedMilliseconds>150){report(n);timer.reset();}return chunk;})).timeout(const Duration(minutes:30));
    req.add(end);
    final res=await req.close().timeout(const Duration(seconds:45));
    if(res.statusCode!=200||res.headers.contentType?.mimeType=='text/html')throw const FileProblem('上传未确认，请刷新目录核对');
    final text=await res.transform(utf8.decoder).join().timeout(const Duration(seconds:15));
    if(text.trim().isNotEmpty){
      final data=jsonDecode(text);
      if(data is! Map||rejected(data))throw const FileProblem('上传未确认，请刷新核对');
    }
  }catch(_){req.abort();rethrow;}
}
