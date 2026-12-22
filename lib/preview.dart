import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'transfer.dart';

bool imageFile(String name)=>RegExp(r'\.(jpe?g|png|webp|gif)$',caseSensitive:false).hasMatch(name);
bool canPreview(String name)=>imageFile(name)||RegExp(r'\.(txt|md|markdown|log|json|csv|xml|ini|yaml|yml|srt|lrc|conf)$',caseSensitive:false).hasMatch(name);
Future<Widget> previewContent(NasItem item,Stream<List<int>> chunks)async{
  final img=imageFile(item.name);
  final limit=img?8*1024*1024:512*1024;
  final out=BytesBuilder(copy:false);
  await for(final chunk in chunks){
    if(out.length+chunk.length>limit)throw const FileProblem('超出预览大小限制，请下载查看');
    out.add(chunk);
  }
  final data=out.takeBytes();
  if(!img){
    final value=utf8.decode(data);
    if(value.contains('\x00'))throw const FileProblem('无法预览二进制内容');
    return SingleChildScrollView(padding:const EdgeInsets.all(16),
      child:SelectableText(value.isEmpty?'空文件':value));
  }
  final buffer=await ui.ImmutableBuffer.fromUint8List(data);
  try{
    final desc=await ui.ImageDescriptor.encoded(buffer);
    try{
      if(desc.width*desc.height>24000000)throw const FileProblem('图片分辨率过大，请下载查看');
      return InteractiveViewer(maxScale:6,child:Center(child:Image.memory(data,
        cacheWidth:desc.width>1600?1600:null,errorBuilder:(_,e,s)=>const Text('图片无法解码'))));
    }finally{desc.dispose();}
  }finally{buffer.dispose();}
}
