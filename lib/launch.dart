import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef _Shell=IntPtr Function(IntPtr,Pointer<Utf16>,Pointer<Utf16>,Pointer<Utf16>,Pointer<Utf16>,Int32);
typedef _Open=int Function(int,Pointer<Utf16>,Pointer<Utf16>,Pointer<Utf16>,Pointer<Utf16>,int);

Future<bool> launchWeb(Uri uri,Uri nas)async{
  if(uri.scheme!='https'||uri.host!=nas.host||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment)return false;
  try{
    if(Platform.isWindows){
      final shell=DynamicLibrary.open('shell32.dll').lookupFunction<_Shell,_Open>('ShellExecuteW');
      final url=uri.toString().toNativeUtf16(),action='open'.toNativeUtf16();
      try{return shell(0,action,url,nullptr,nullptr,1)>32;}
      finally{malloc.free(url);malloc.free(action);}
    }
    return (await Process.run('xdg-open',[uri.toString()]).timeout(const Duration(seconds:8))).exitCode==0;
  }catch(_){return false;}
}
