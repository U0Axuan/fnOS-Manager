import 'transfer.dart';
import 'saves.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile.dart';

const currentVersion=String.fromEnvironment('FN_VERSION',defaultValue:'0.12.0-local');
const project='U0Axuan/fnOS-Manager';
const zipName='fnOS-Manager-Windows-x64.zip';

String? publishedTag(List releases,bool dev){
  final pattern=dev?RegExp(r'^v\d+\.\d+\.\d+-dev\.\d+$'):RegExp(r'^v\d+\.\d+\.\d+$');
  for(final item in releases.whereType<Map>()){
    final tag=item['tag_name'],assets=item['assets'];
    if(item['draft']!=false||item['prerelease']!=dev||tag is! String||!pattern.hasMatch(tag)||assets is! List)continue;
    final files=assets.whereType<Map>().where((a)=>a['state']=='uploaded').map((a)=>a['name']).toSet();
    if(files.containsAll([zipName,'SHA256SUMS.txt']))return tag;
  }
  return null;
}

Future<String?> fetchChannel(bool dev)async{
  final http=HttpClient()..connectionTimeout=const Duration(seconds:8);
  try{
    final request=await http.getUrl(Uri.https('api.github.com','/repos/$project/releases',{'per_page':'30'}));
    request.followRedirects=false;
    final response=await request.close().timeout(const Duration(seconds:10));
    if(response.statusCode!=200)throw const HttpException('Release lookup failed');
    final raw=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:10));
    return publishedTag(jsonDecode(raw) as List,dev);
  }finally{http.close(force:true);}
}

class Updates extends StatefulWidget{
  const Updates(this.profiles,{super.key});
  final Profiles profiles;
  @override
  State<Updates> createState()=>_UpdatesState();
}
class _UpdatesState extends State<Updates>{
  bool dev=false,loading=false;
  String status='';
  String? tag;
  HttpClient? transfer;
  @override
  void dispose(){transfer?.close(force:true);super.dispose();}
  Future<void> download()async{
    final home=Platform.environment['USERPROFILE'];
    if(home==null||home.isEmpty){setState(()=>status='未找到本机用户目录');return;}
    setState((){loading=true;status='正在下载并校验 SHA-256…';});
    final http=transfer=HttpClient()..connectionTimeout=const Duration(seconds:12);
    try{
      final file=await downloadUpdate(tag!,Directory('$home/Downloads'),http);
      status='校验通过，请退出客户端并解压至新目录。\n${file.path}';
    }catch(_){status='下载或校验失败，未安装更新';}
    finally{http.close(force:true);if(mounted)setState(()=>loading=false);}
  }
  @override
  void initState(){
    super.initState();
    try{dev=widget.profiles.dev;}catch(_){status='无法读取偏好，使用正式版频道';}
  }
  void change(bool next){
    try{
      widget.profiles.dev=next;
      setState((){dev=next;tag=null;status='';});
    }catch(_){setState(()=>status='无法保存频道，请检查本机权限');}
  }
  Future<void> check()async{
    setState((){loading=true;status='查询中…';tag=null;});
    try{
      final result=await fetchChannel(dev);
      if(!mounted)return;
      setState((){
        tag=result;
        status=result==null?'该频道暂无可下载版本':result=='v$currentVersion'?'已是本频道最新版本':'本频道提供 $result';
      });
    }catch(_){if(mounted)setState(()=>status='无法访问 GitHub，请稍后重试');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  @override
  Widget build(BuildContext context){
    final url='https://github.com/$project/releases/tag/$tag';
    return AlertDialog(
      title:const Text('更新频道'),
      scrollable:true,
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('当前版本 $currentVersion'),
        const SizedBox(height:12),
        Wrap(spacing:8,children:[
          ChoiceChip(label:const Text('正式版 Stable'),selected:!dev,onSelected:loading?null:(_)=>change(false)),
          ChoiceChip(label:const Text('开发版 Dev'),selected:dev,onSelected:loading?null:(_)=>change(true)),
        ]),
        const SizedBox(height:12),
        const Text('点击检查时仅向 GitHub 查询公开版本。切换频道不会自动安装或降级。'),
        if(status.isNotEmpty)Text(status),
        if(tag!=null)...[
          if(Platform.isWindows)OutlinedButton(onPressed:loading?null:download,child:const Text('下载并校验 Windows 更新包')),
          SelectableText(url),
          TextButton(onPressed:()async{
            try{
              await Clipboard.setData(ClipboardData(text:url));
              if(mounted)setState(()=>status='已复制，请在浏览器中打开');
            }catch(_){if(mounted)setState(()=>status='请手动复制链接');}
          },child:const Text('复制下载页链接'))
        ]
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context),child:const Text('关闭')),
        FilledButton(onPressed:loading?null:check,child:const Text('检查更新'))
      ]);
  }
}

String checksumOf(String body){
  final bits=body.trim().split(RegExp(r'\s+'));
  if(bits.length!=2||bits.last!=zipName||!RegExp(r'^[a-f0-9]{64}$').hasMatch(bits.first)){
    throw const FormatException();
  }
  return bits.first;
}

Future<File> downloadUpdate(String tag,Directory destination,HttpClient http)async{
  if(!RegExp(r'^v\d+\.\d+\.\d+(-dev\.\d+)?$').hasMatch(tag))throw const FormatException();
  Future<HttpClientResponse> asset(String file)async{
    var url=Uri.https('github.com','/$project/releases/download/$tag/$file');
    for(int i=0;i<5;i++){
      if(url.scheme!='https'||url.userInfo.isNotEmpty||url.port!=443||
         !{'github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'}.contains(url.host)){
        throw const FormatException();
      }
      final req=await http.getUrl(url);
      req.followRedirects=false;
      final res=await req.close().timeout(const Duration(seconds:25));
      if(res.statusCode==200)return res;
      if(!res.isRedirect)throw const FormatException();
      url=url.resolve(res.headers.value('location')!);
      await res.drain<void>().timeout(const Duration(seconds:15));
    }
    throw const FormatException();
  }
  final sums=await asset('SHA256SUMS.txt');
  if(sums.contentLength>1024)throw const FormatException();
  final hash=checksumOf(await sums.transform(utf8.decoder).join().timeout(const Duration(seconds:15)));
  final zip=await asset(zipName);
  final data=zip.timeout(const Duration(seconds:45));
  return Transfer().save(verified(data,hash,limit:512*1024*1024),destination,
    'fnOS-Manager-$tag-Windows-x64.zip',zip.contentLength>=0?zip.contentLength:null,(_,_) {});
}
