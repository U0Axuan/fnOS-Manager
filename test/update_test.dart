import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/updates.dart';
import 'package:fnos_manager/profile.dart';

void main(){
 test('strict checksum manifest',(){
   final hash='a'*64;
   expect(checksumOf('$hash  $zipName'),hash);
   expect(()=>checksumOf('$hash  wrong.zip'),throwsFormatException);
 });
 test('default stable and persistent opt-in independent of profile',(){
   final dir=Directory.systemTemp.createTempSync();
   addTearDown(()=>dir.deleteSync(recursive:true));
   expect(Profiles(dir).dev,isFalse);
   Profiles(dir).dev=true;
   Profiles(dir).clear();
   expect(Profiles(dir).dev,isTrue);
   Profiles(dir).dev=false;
   expect(Profiles(dir).dev,isFalse);
 });
 test('exclude drafts, incomplete and wrong-channel packages',(){
   Map item(String tag,bool dev)=>{'tag_name':tag,'draft':false,'prerelease':dev,
     'assets':[for(final name in [zipName,'SHA256SUMS.txt']){'state':'uploaded','name':name}]};
   final releases=[item('v1.0.1-dev.7',true),item('v1.0.0',false)];
   expect(publishedTag(releases,false),'v1.0.0');
   expect(publishedTag(releases,true),'v1.0.1-dev.7');
   releases.last['draft']=true;
   expect(publishedTag(releases,false),isNull);
   releases.first['assets']=[];
   expect(publishedTag(releases,true),isNull);
 });
}
