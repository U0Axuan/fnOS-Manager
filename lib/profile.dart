import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'client.dart';

final class _Blob extends Struct {
  @Uint32()
  external int length;
  external Pointer<Uint8> data;
}

typedef _Crypt = Int32 Function(Pointer<_Blob>, Pointer<Void>, Pointer<Void>,
    Pointer<Void>, Pointer<Void>, Uint32, Pointer<_Blob>);
typedef _Call = int Function(Pointer<_Blob>, Pointer<Void>, Pointer<Void>,
    Pointer<Void>, Pointer<Void>, int, Pointer<_Blob>);

// Protect the complete record so editing the endpoint invalidates the password.
Uint8List _crypt(List<int> bytes, bool encrypt) {
  final call = DynamicLibrary.open('crypt32.dll').lookupFunction<_Crypt, _Call>(
      encrypt ? 'CryptProtectData' : 'CryptUnprotectData');
  final release = DynamicLibrary.open('kernel32.dll').lookupFunction<
      Pointer<Void> Function(Pointer<Void>),
      Pointer<Void> Function(Pointer<Void>)>('LocalFree');
  final input = calloc<_Blob>(), output = calloc<_Blob>();
  final buffer = calloc<Uint8>(bytes.length);
  try {
    buffer.asTypedList(bytes.length).setAll(0, bytes);
    input.ref.length = bytes.length;
    input.ref.data = buffer;
    if (call(input, nullptr, nullptr, nullptr, nullptr, 1, output) == 0) {
      throw StateError('DPAPI failed');
    }
    return Uint8List.fromList(output.ref.data.asTypedList(output.ref.length));
  } finally {
    buffer.asTypedList(bytes.length).fillRange(0, bytes.length, 0);
    calloc.free(buffer);
    if (output.ref.data != nullptr) {
      output.ref.data.asTypedList(output.ref.length).fillRange(0, output.ref.length, 0);
      release(output.ref.data.cast<Void>());
    }
    calloc.free(input);
    calloc.free(output);
  }
}

class Profiles {
  Profiles([this.root]);
  final Directory? root;
  File get file {
    final env = Platform.environment;
    final base = root?.path ?? (Platform.isWindows ? env['LOCALAPPDATA'] :
        env['XDG_CONFIG_HOME'] ?? env['HOME']);
    if (base == null || base.isEmpty) throw StateError('No profile directory');
    return File('$base/.fnos-manager/profile.v1');
  }

  Map<String,String>? load() {
    final f = file;
    if (!f.existsSync()) return null;
    if (f.lengthSync() > 65536) throw const FormatException();
    final bytes = f.readAsBytesSync();
    final map = jsonDecode(utf8.decode(Platform.isWindows ? _crypt(bytes,false) : bytes)) as Map;
    return {'address': origin(map['address'] as String), 'user': map['user'] as String,
      if(map['lan'] is String&&map['key'] is String)...{'lan':map['lan'] as String,'key':map['key'] as String},
      if(map['auto']==true)'auto':'yes',
      if(validDeviceId(map['did']) && (Platform.isWindows || (f.statSync().mode & 63)==0))'did':map['did'] as String,
      'password': Platform.isWindows ? (map['password'] as String? ?? '') : ''};
  }

  String? trustedId(String address,String user){
    final saved=load();
    if(saved==null||saved['address']!=origin(address)||saved['user']!=user)return null;
    return saved['did'];
  }

  void save(String address, String user, String password,{String? did,String? lan,String? key,bool auto=false}) {
    if(did!=null&&!validDeviceId(did))throw const FormatException();
    final bytes = utf8.encode(jsonEncode({'address':origin(address),'user':user,
      if(did!=null)'did':did,
      if(lan!=null&&key!=null)...{'lan':origin(lan),'key':key},
      if(auto&&Platform.isWindows&&password.isNotEmpty)'auto':true,
      if (Platform.isWindows && password.isNotEmpty) 'password':password}));
    final payload = Platform.isWindows ? _crypt(bytes,true) : bytes;
    final f = file;
    f.parent.createSync(recursive:true);
    final staging=f.parent.createTempSync('.profile-');
    try{
      final tmp=File('${staging.path}/record')..createSync(exclusive:true);
      if(!Platform.isWindows){
        final chmod=DynamicLibrary.process().lookupFunction<Int32 Function(Pointer<Utf8>,Uint32),int Function(Pointer<Utf8>,int)>('chmod');
        final path=tmp.path.toNativeUtf8();
        try{
          if(chmod(path,384)!=0||(tmp.statSync().mode&63)!=0)throw const FileSystemException('Private storage unavailable');
        }finally{malloc.free(path);}
      }
      tmp.writeAsBytesSync(payload,flush:true);
      tmp.renameSync(f.path);
    }finally{staging.deleteSync(recursive:true);}
  }

  File get _channel=>File('${file.parent.path}/channel');
  bool get dev=>_channel.existsSync()&&_channel.readAsStringSync()=='dev';
  set dev(bool enabled){
    _channel.parent.createSync(recursive:true);
    _channel.writeAsStringSync(enabled?'dev':'stable',flush:true);
  }

  void clear() {
    for (final f in [file,File('${file.path}.tmp')]) {
      if (f.existsSync()) f.deleteSync();
    }
  }
}
