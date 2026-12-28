import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'file_ops.dart';
import 'transfer.dart';

const maxSave=128*1024*1024;
const platforms={
  'FC':['nes','fds','unf'],
  'SFC':['sfc','smc'],
  'GB':['gb','gbc','sgb'],
  'GBA':['gba'],
  'NDS':['nds'],
  'N64':['n64','v64','z64'],
  'MD':['md','gen','smd','32x'],
  'PSP':['cso','pbp'],
  '光盘':['chd','iso','cue','bin','m3u','gdi','rvz'],
  '压缩包':['zip','7z','rar'],
  '其他':['rom','pce','ngp','ngc','ws','wsc','a26','a78','z64','xci','nsp','3ds','cia','gcz','wbfs','wad','dol'],
};
String? platformOf(String name){
  final ext=name.split('.').last.toLowerCase();
  if(!name.contains('.'))return null;
  for(final p in platforms.entries){if(p.value.contains(ext))return p.key;}
  return null;
}
bool saveName(String name)=>segment(name)&&RegExp(r'\.(sav[0-9]*|srm|save|state[0-9]*|state\.auto|rtc|dsv|mcr|mcd|ps2|gci|eep|fla|sra|mpk|brm|dat|ss[0-9]+|bak)$',caseSensitive:false).hasMatch(name);
typedef Version=({String original,String digest,DateTime time});
Version? parseBackup(String name){
  final m=RegExp(r'^fnsv1-(\d{13})-([a-f0-9]{64})-(.+)$').firstMatch(name);
  if(m==null||!saveName(m[3]!)||localName(m[3]!)!=m[3])return null;
  return (original:m[3]!,digest:m[2]!,time:DateTime.fromMillisecondsSinceEpoch(int.parse(m[1]!)));
}
String backupName(String name,String digest,DateTime now){
  validName(name);
  final result='fnsv1-${now.millisecondsSinceEpoch}-$digest-$name';
  if(!saveName(name)||parseBackup(result)==null||utf8.encode(result).length>255){
    throw const FileProblem('请选择常用存档格式，文件名不超过 169 字节');
  }
  return result;
}

Future<FilePlan> snapshotSave(File source,Directory temp,String remote,DateTime now)async{
  if(await FileSystemEntity.type(source.path,followLinks:false)!=FileSystemEntityType.file){
    throw const FileProblem('仅支持普通存档文件');
  }
  final stat=await source.stat();
  if(stat.size<=0||stat.size>maxSave)throw const FileProblem('存档需非空且不超过 128 MiB');
  final copy=File('${temp.path}/snapshot');
  await source.openRead(0,stat.size).pipe(copy.openWrite());
  final after=await source.stat();
  if(after.modified!=stat.modified||after.size!=stat.size||await copy.length()!=stat.size){
    throw const FileProblem('存档正在变化，请退出游戏后再试');
  }
  final digest=await sha256.bind(copy.openRead()).first;
  final name=backupName(source.uri.pathSegments.last,digest.toString(),now);
  return FilePlan(Change.upload,remote,name,copy,stat.size,(await copy.stat()).modified.millisecondsSinceEpoch);
}

Stream<List<int>> verified(Stream<List<int>> source,String expected,{int limit=maxSave})async*{
  final digest=Accumulator();
  final sink=sha256.startChunkedConversion(digest);
  int length=0;
  await for(final part in source){
    length+=part.length;
    if(length>limit)throw const FileProblem('存档超过 128 MiB');
    sink.add(part);
    yield part;
  }
  sink.close();
  if(length==0||digest.value!=expected)throw const FileProblem('存档校验失败，已放弃恢复');
}

class Accumulator implements Sink<Digest>{
  String? value;
  @override
  void add(Digest data){value=data.toString();}
  @override
  void close(){}
}

bool sameLatest(Iterable<NasItem> items,String backup,int size){
  final next=parseBackup(backup)!;
  Version? newest;
  int? bytes;
  for(final item in items){
    final v=parseBackup(item.name);
    if(!item.folder&&v!=null&&v.original==next.original&&(newest==null||newest.time.isBefore(v.time))){
      newest=v;bytes=item.size;
    }
  }
  return bytes==size&&newest?.digest==next.digest;
}

Future<List<File>> scanSaves(Directory root)async{
  final files=<File>[];
  int visited=0;
  await for(final entry in root.list(recursive:true,followLinks:false)){
    if(++visited>10000)throw const FileProblem('目录太大，请选择游戏子目录');
    if(entry is! File)continue;
    final name=entry.uri.pathSegments.last;
    if(!saveName(name)||parseBackup(name)!=null)continue;
    files.add(entry);
    if(files.length>100)throw const FileProblem('一次最多检查 100 个存档，请选择子目录');
  }
  return files;
}
