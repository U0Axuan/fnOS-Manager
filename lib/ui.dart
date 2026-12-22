import 'package:flutter/material.dart';
import 'keypad.dart';

const brand=Color(0xff2657bc);
const contentWidth=1120.0;
const panelRadius=BorderRadius.all(Radius.circular(16));
const controlShape=RoundedRectangleBorder(borderRadius:BorderRadius.all(Radius.circular(10)));

ThemeData managerTheme(Brightness brightness){
  final dark=brightness==Brightness.dark;
  final colors=ColorScheme.fromSeed(seedColor:brand,brightness:brightness).copyWith(
    primary:dark?const Color(0xffadc7ff):brand,
    surface:dark?const Color(0xff182236):Colors.white,
    onSurface:dark?const Color(0xffedf3ff):const Color(0xff16243b),
    onSurfaceVariant:dark?const Color(0xffbdcae0):const Color(0xff485a73),
    outlineVariant:dark?const Color(0xff374862):const Color(0xffdce4ef));
  final base=ThemeData(useMaterial3:true,colorScheme:colors,
    fontFamilyFallback:const ['Microsoft YaHei UI','Noto Sans CJK SC','WenQuanYi Zen Hei','sans-serif']);
  final text=base.textTheme;
  final buttons=ButtonStyle(
    minimumSize:const WidgetStatePropertyAll(Size(68,44)),
    shape:const WidgetStatePropertyAll(controlShape),
    side:WidgetStateProperty.resolveWith((s)=>s.contains(WidgetState.focused)?
        BorderSide(color:dark?Colors.white:const Color(0xff091d42),width:2):null));
  final border=OutlineInputBorder(borderRadius:controlShape.borderRadius.resolve(TextDirection.ltr),
      borderSide:BorderSide(color:colors.outline));
  return base.copyWith(
    scaffoldBackgroundColor:dark?const Color(0xff0d1626):const Color(0xfff3f6fb),
    focusColor:colors.primary.withValues(alpha:.22),
    textTheme:text.copyWith(
      titleLarge:text.titleLarge?.copyWith(fontSize:21,fontWeight:FontWeight.w700),
      titleMedium:text.titleMedium?.copyWith(fontSize:16,fontWeight:FontWeight.w600),
      bodySmall:text.bodySmall?.copyWith(fontSize:13,color:colors.onSurfaceVariant)),
    appBarTheme:AppBarThemeData(backgroundColor:colors.surface,surfaceTintColor:Colors.transparent,
      foregroundColor:colors.onSurface,centerTitle:false,toolbarHeight:56,elevation:0,scrolledUnderElevation:0,
      titleTextStyle:text.titleLarge?.copyWith(fontSize:19,fontWeight:FontWeight.w700,color:colors.onSurface),
      shape:Border(bottom:BorderSide(color:colors.outlineVariant))),
    cardTheme:CardThemeData(color:colors.surface,elevation:0,margin:EdgeInsets.zero,
      shape:RoundedRectangleBorder(borderRadius:panelRadius,side:BorderSide(color:colors.outlineVariant))),
    dialogTheme:DialogThemeData(backgroundColor:colors.surface,shape:const RoundedRectangleBorder(borderRadius:panelRadius)),
    filledButtonTheme:FilledButtonThemeData(style:buttons),
    outlinedButtonTheme:OutlinedButtonThemeData(style:buttons),
    textButtonTheme:TextButtonThemeData(style:buttons),
    chipTheme:base.chipTheme.copyWith(shape:controlShape,showCheckmark:true,
        backgroundColor:colors.surface,selectedColor:colors.primaryContainer,
        side:BorderSide(color:colors.outlineVariant)),
    inputDecorationTheme:InputDecorationThemeData(
      border:border,enabledBorder:border,filled:true,fillColor:colors.surface,isDense:true,
      contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:14),
      focusedBorder:border.copyWith(borderSide:BorderSide(color:colors.primary,width:2))),
    listTileTheme:ListTileThemeData(shape:controlShape,iconColor:colors.primary,
      contentPadding:const EdgeInsets.symmetric(horizontal:14),subtitleTextStyle:text.bodySmall?.copyWith(color:colors.onSurfaceVariant)),
    snackBarTheme:const SnackBarThemeData(behavior:SnackBarBehavior.floating,shape:controlShape),
    progressIndicatorTheme:const ProgressIndicatorThemeData(borderRadius:BorderRadius.all(Radius.circular(6))),
  );
}

class Frame extends StatelessWidget{
  const Frame(this.child,{super.key});
  final Widget child;
  @override
  Widget build(BuildContext context)=>SafeArea(child:Align(alignment:Alignment.topCenter,
    child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:contentWidth),
      child:Padding(padding:EdgeInsets.symmetric(horizontal:MediaQuery.sizeOf(context).width<760?12:24),child:child))));
}

class Mark extends StatelessWidget{
  const Mark(this.icon,{super.key});
  final IconData icon;
  @override
  Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    return Container(width:38,height:38,alignment:Alignment.center,
      decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(11)),
      child:Icon(icon,color:c.onPrimaryContainer,size:21));
  }
}

class Notice extends StatelessWidget{
  const Notice(this.text,{super.key,this.error=false,this.selectable=false});
  final String text;
  final bool error,selectable;
  @override
  Widget build(BuildContext context){
    if(text.isEmpty)return const SizedBox.shrink();
    final c=Theme.of(context).colorScheme;
    final color=error?c.error:c.onSurfaceVariant;
    return Semantics(liveRegion:true,child:Padding(padding:const EdgeInsets.symmetric(vertical:8),
      child:Row(children:[
        Icon(error?Icons.error_outline:Icons.info_outline,size:18,color:color),
        const SizedBox(width:8),
        Expanded(child:DefaultTextStyle(style:Theme.of(context).textTheme.bodySmall!.copyWith(color:color),
          child:selectable?SelectableText(text):Text(text))),
      ])));
  }
}

class FilterBox extends StatefulWidget{
  const FilterBox(this.hint,this.changed,{super.key});
  final String hint;
  final ValueChanged<String> changed;
  @override
  State<FilterBox> createState()=>_FilterBoxState();
}
class _FilterBoxState extends State<FilterBox>{
  final input=TextEditingController();
  @override
  void dispose(){input.dispose();super.dispose();}
  void update(String v){
    setState((){});
    widget.changed(v.trim().toLowerCase());
  }
  @override
  Widget build(BuildContext context)=>TextField(controller:input,onChanged:update,
    decoration:InputDecoration(hintText:widget.hint,prefixIcon:const Icon(Icons.search),
      suffixIcon:Row(mainAxisSize:MainAxisSize.min,children:[
        if(input.text.isNotEmpty)IconButton(tooltip:'清空搜索',icon:const Icon(Icons.close),onPressed:(){
          input.clear();update('');
        }),
        IconButton(tooltip:'搜索键盘',icon:const Icon(Icons.keyboard_outlined),onPressed:()async{
          final value=await showDialog<String>(context:context,builder:(_)=>Keypad(widget.hint,secret:false,numeric:false,initial:input.text));
          if(!mounted||value==null)return;
          input.text=value;update(value);
        })
      ])));
  }
}
