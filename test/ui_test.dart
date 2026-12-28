import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/ui.dart';
import 'package:fnos_manager/main.dart';
import 'package:fnos_manager/profile.dart';

void main(){
  final captures=Platform.environment['FN_CAPTURE']=='1'&&Platform.isWindows;
  setUpAll(()async{
    if(captures){
      final icons=FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      final font=File(r'C:\Windows\Fonts\msyh.ttc');
      if(font.existsSync()){
        final loader=FontLoader('Microsoft YaHei UI')..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await loader.load();
      }
    }
  });
  for(final size in const [Size(640,480),Size(720,720),Size(1024,768)]){
    for(final dark in [false,true]){
      testWidgets('login, files and apps ${size.width} dark=$dark',(t)async{
        final dir=Directory.systemTemp.createTempSync();
        addTearDown(()=>dir.deleteSync(recursive:true));
        t.view.devicePixelRatio=1; t.view.physicalSize=size;
        addTearDown((){t.view.resetPhysicalSize();t.view.resetDevicePixelRatio();});
        final key=GlobalKey();
        final theme=managerTheme(dark?Brightness.dark:Brightness.light);
        await t.pumpWidget(RepaintBoundary(key:key,child:MaterialApp(
          theme:theme.copyWith(listTileTheme:theme.listTileTheme.copyWith(subtitleTextStyle:theme.listTileTheme.subtitleTextStyle?.copyWith(fontFamily:'Microsoft YaHei UI')),appBarTheme:theme.appBarTheme.copyWith(titleTextStyle:theme.appBarTheme.titleTextStyle?.copyWith(fontFamily:'Microsoft YaHei UI')),textTheme:theme.textTheme.apply(fontFamily:'Microsoft YaHei UI')),
          debugShowCheckedModeBanner:false,home:Home(profileStore:Profiles(dir)))));
        await t.pumpAndSettle();
        Future<void> snapshot(String page)async{
          expect(t.takeException(),isNull);
          if(!captures||size.width==720)return;
          await t.runAsync(()async{
            final box=key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image=await box.toImage();
            final png=await image.toByteData(format:ui.ImageByteFormat.png);
            final folder=Directory('build/ui')..createSync(recursive:true);
            File('${folder.path}/${size.width.toInt()}-${dark?"dark":"light"}-$page.png').writeAsBytesSync(png!.buffer.asUint8List());
            image.dispose();
          });
        }
        Future<void> tap(String name)async{
          final f=find.text(name);
          await t.ensureVisible(f);await t.pumpAndSettle();
          await t.tap(f);await t.pumpAndSettle();
        }
        await snapshot('login');
        await tap('离线体验 · 无需账号');
        await snapshot('dashboard');
        await t.tap(find.byTooltip('游戏资源'));await t.pumpAndSettle();
        await tap('游戏库');
        await snapshot('games');
        Actions.invoke(t.element(find.text('游戏')),const GizletButtonIntent(GizletButton.x));
        await t.pumpAndSettle();
        expect(find.text('备份存档'),findsOneWidget);
        await snapshot('saves');
        await tap('恢复');
        await tap('取消');
        Actions.invoke(t.element(find.text('存档')),const GizletButtonIntent(GizletButton.b));
        await t.pumpAndSettle();
        expect(find.text('游戏库'),findsOneWidget);
        await t.pageBack();await t.pumpAndSettle();
        await tap('趋势');
        expect(find.text('接收'),findsOneWidget);
        await snapshot('trends');
        await tap('诊断');
        await snapshot('diagnostics');
        await tap('查看健康');
        expect(find.textContaining('模拟正常'),findsOneWidget);
        await tap('关闭');
        await tap('概览');
        await tap('CPU');
        expect(find.text('复制全部'),findsOneWidget);
        await snapshot('detail');
        await tap('关闭');
        await t.tap(find.byTooltip('系统升级'));await t.pumpAndSettle();
        await tap('升级入口');
        await tap('二维码');
        await tap('取消');
        await tap('关闭');
        await tap('任务');
        await tap('关闭');
        Actions.invoke(t.element(find.text('概览')),const GizletButtonIntent(GizletButton.r1));
        await t.pumpAndSettle();
        await snapshot('files');
        await tap('示例目录');
        await snapshot('folder');
        await t.tap(find.byTooltip('预览'));await t.pumpAndSettle();
        expect(find.textContaining('offline example'),findsOneWidget);
        await t.pageBack();await t.pumpAndSettle();
        await t.tap(find.byTooltip('上一级'));await t.pumpAndSettle();
        await t.enterText(find.byType(TextField),'zzzz');
        await t.pumpAndSettle();
        expect(find.text('没有匹配的文件，请更换关键词'),findsOneWidget);
        await t.tap(find.byTooltip('清空搜索'));
        await t.pumpAndSettle();
        expect(find.text('示例目录'),findsOneWidget);
        await t.pageBack();await t.pumpAndSettle();
        await tap('应用');
        await tap('详情');
        await tap('关闭');
        await tap('打开');
        await tap('取消');
        await tap('应用商店');
        await snapshot('apps');
        await t.pageBack();await t.pumpAndSettle();
        await tap('退出预览');
        expect(find.text('连接飞牛 NAS'),findsOneWidget);
      });
    }
  }
}
