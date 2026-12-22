import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/maintenance.dart';

void main(){
  testWidgets('explicit consent and missing browser fallback',(t)async{
    int calls=0;
    final base=Uri.https('example.invalid','');
    await t.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(
      body:TextButton(onPressed:()=>webChoice(ctx,base,base,'NAS',launch:(u,b)async{calls++;return false;}),
        child:const Text('入口'))))));
    Future<void> tap(String name)async{await t.tap(find.text(name));await t.pumpAndSettle();}
    await tap('入口');await tap('取消');expect(calls,0);
    await tap('入口');await tap('打开浏览器');expect(calls,1);
    expect(find.text('收起二维码'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
}
