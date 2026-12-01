import 'dart:convert';
import 'dart:ui';
import 'dart:typed_data';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'workspace.dart';
import 'file_tools.dart';

const _uk={'All ideas':'Усі ідеї','Favorites':'Обране','Projects':'Проєкти','Trash':'Кошик','Appearance':'Вигляд','Devices & security':'Пристрої та безпека','New idea':'Нова ідея','Search ideas':'Пошук ідей','Dark theme':'Темна тема','Share':'Поділитися','Import':'Імпорт','Backup':'Резервна копія','Save':'Зберегти','Cancel':'Скасувати','Title':'Назва','Your idea':'Твоя ідея','Tags':'Теги','Settings':'Налаштування'};
const _pl={'All ideas':'Wszystkie pomysły','Favorites':'Ulubione','Projects':'Projekty','Trash':'Kosz','Appearance':'Wygląd','Devices & security':'Urządzenia i bezpieczeństwo','New idea':'Nowy pomysł','Search ideas':'Szukaj pomysłów','Dark theme':'Ciemny motyw','Share':'Udostępnij','Import':'Importuj','Backup':'Kopia zapasowa','Save':'Zapisz','Cancel':'Anuluj','Title':'Tytuł','Your idea':'Twój pomysł','Tags':'Tagi','Settings':'Ustawienia'};
const _de={'All ideas':'Alle Ideen','Favorites':'Favoriten','Projects':'Projekte','Trash':'Papierkorb','Appearance':'Darstellung','Devices & security':'Geräte und Sicherheit','New idea':'Neue Idee','Search ideas':'Ideen suchen','Dark theme':'Dunkles Design','Share':'Teilen','Import':'Importieren','Backup':'Sicherung','Save':'Speichern','Cancel':'Abbrechen','Title':'Titel','Your idea':'Deine Idee','Tags':'Tags','Settings':'Einstellungen','Kanban':'Kanban','Calendar':'Kalender','Progress':'Fortschritt','Mind Map':'Mindmap','Canvas':'Leinwand','Archive':'Archiv','Quick notes':'Schnellnotizen','System settings':'Systemeinstellungen'};
const _ukExtra={'Kanban':'Канбан','Calendar':'Календар','Progress':'Прогрес','Mind Map':'Карта ідей','Canvas':'Полотно','Archive':'Архів','Quick notes':'Швидкі нотатки','System settings':'Системні налаштування'};
const _plExtra={'Kanban':'Kanban','Calendar':'Kalendarz','Progress':'Postęp','Mind Map':'Mapa myśli','Canvas':'Płótno','Archive':'Archiwum','Quick notes':'Szybkie notatki','System settings':'Ustawienia systemowe'};
String tr(WorkspaceStore s,String key)=>(s.language=='uk'?{..._uk,..._ukExtra}:s.language=='pl'?{..._pl,..._plExtra}:s.language=='de'?_de:const <String,String>{})[key]??key;

class AppearanceScope extends InheritedWidget {
 const AppearanceScope({super.key,required this.store,required super.child});
 final WorkspaceStore store;
 static WorkspaceStore? of(BuildContext c)=>c.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.store;
 @override bool updateShouldNotify(AppearanceScope old)=>true;
}
ThemeMode themeModeFor(WorkspaceStore s)=>switch(s.themeChoice){'system'=>ThemeMode.system,'light'=>ThemeMode.light,'dark'=>ThemeMode.dark,_=>s.dark?ThemeMode.dark:ThemeMode.light};
Color panelColor(WorkspaceStore s,ColorScheme colors,{bool overlay=false}){
 final base=colors.surface;if(s.panelStyle=='solid')return base;
 final a=overlay?(s.opacity+.78).clamp(.86,1.0).toDouble():s.panelStyle=='minimal' ? 0.42 : (s.opacity+.48).clamp(.56,.96).toDouble();
 return base.withValues(alpha:a);
}
Color panelBorder(WorkspaceStore s,ColorScheme colors)=>s.showBorders?colors.outline.withValues(alpha:s.borderOpacity):Colors.transparent;
ThemeData workspaceTheme(WorkspaceStore s,Brightness brightness){
 final colors=ColorScheme.fromSeed(seedColor:Color(s.accent),brightness:brightness);
 final panel=panelColor(s,colors),overlay=panelColor(s,colors,overlay:true);
 final border=BorderSide(color:panelBorder(s,colors));
 final radius=BorderRadius.circular(s.cornerRadius);
 final shape=RoundedRectangleBorder(borderRadius:radius,side:border);
 final buttonRadius=BorderRadius.circular(s.cornerRadius.clamp(0,20).toDouble());
 final buttonShape=RoundedRectangleBorder(borderRadius:buttonRadius);
 final inputBorder=OutlineInputBorder(borderRadius:buttonRadius,borderSide:border);
 final base=ThemeData(useMaterial3:true,colorScheme:colors,visualDensity:s.compact?VisualDensity.compact:VisualDensity.standard,fontFamily:s.fontChoice=='mono'?(Platform.isWindows?'Consolas':'monospace'):s.fontChoice=='serif'?(Platform.isWindows?'Georgia':'serif'):null);
 return base.copyWith(
  scaffoldBackgroundColor:Colors.transparent,canvasColor:panel,
  appBarTheme:AppBarTheme(backgroundColor:panel,foregroundColor:colors.onSurface,surfaceTintColor:Colors.transparent,elevation:0,scrolledUnderElevation:0,shape:shape),
  cardTheme:CardThemeData(clipBehavior:Clip.antiAlias,color:panel,surfaceTintColor:Colors.transparent,elevation:0,shape:shape,margin:EdgeInsets.all(s.compact?3:5)),
  dialogTheme:DialogThemeData(backgroundColor:overlay,surfaceTintColor:Colors.transparent,shape:shape,elevation:0),
  drawerTheme:DrawerThemeData(clipBehavior:Clip.antiAlias,backgroundColor:overlay,surfaceTintColor:Colors.transparent,shape:shape),
  popupMenuTheme:PopupMenuThemeData(color:overlay,surfaceTintColor:Colors.transparent,shape:shape,elevation:3),
  dropdownMenuTheme:DropdownMenuThemeData(menuStyle:MenuStyle(backgroundColor:WidgetStatePropertyAll(overlay),shape:WidgetStatePropertyAll(shape))),
  menuTheme:MenuThemeData(style:MenuStyle(backgroundColor:WidgetStatePropertyAll(overlay),shape:WidgetStatePropertyAll(shape))),
  bottomSheetTheme:BottomSheetThemeData(backgroundColor:overlay,modalBackgroundColor:overlay,surfaceTintColor:Colors.transparent,shape:shape),
  datePickerTheme:DatePickerThemeData(backgroundColor:overlay,surfaceTintColor:Colors.transparent,shape:shape),
  timePickerTheme:TimePickerThemeData(backgroundColor:overlay,shape:shape),
  navigationBarTheme:NavigationBarThemeData(backgroundColor:panel,surfaceTintColor:Colors.transparent,indicatorColor:colors.primaryContainer),
  listTileTheme:ListTileThemeData(shape:shape,selectedTileColor:colors.primaryContainer.withValues(alpha:.7),selectedColor:colors.onPrimaryContainer,dense:s.compact),
  dividerTheme:DividerThemeData(color:panelBorder(s,colors)),
  chipTheme:base.chipTheme.copyWith(backgroundColor:panel,selectedColor:colors.primaryContainer,shape:shape,side:border),
  inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:panel,border:inputBorder,enabledBorder:inputBorder,focusedBorder:inputBorder.copyWith(borderSide:BorderSide(color:colors.primary,width:1.5)),contentPadding:EdgeInsets.symmetric(horizontal:12,vertical:s.compact?9:14)),
  filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(shape:buttonShape)),
  outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(shape:buttonShape)),
  textButtonTheme:TextButtonThemeData(style:TextButton.styleFrom(shape:buttonShape)),
  elevatedButtonTheme:ElevatedButtonThemeData(style:ElevatedButton.styleFrom(shape:buttonShape)),
  iconButtonTheme:IconButtonThemeData(style:IconButton.styleFrom(shape:buttonShape)),
  snackBarTheme:SnackBarThemeData(backgroundColor:colors.inverseSurface,contentTextStyle:TextStyle(color:colors.onInverseSurface),shape:shape,behavior:SnackBarBehavior.floating),
  tooltipTheme:TooltipThemeData(decoration:BoxDecoration(color:colors.inverseSurface,borderRadius:BorderRadius.circular(8)),textStyle:TextStyle(color:colors.onInverseSurface))
 );
}
class WorkspaceBackground extends StatefulWidget{
 const WorkspaceBackground({super.key,required this.store,required this.child,this.allowImage=true});
 final WorkspaceStore store;final Widget child;final bool allowImage;
 @override State<WorkspaceBackground> createState()=>_WorkspaceBackgroundState();
}
class _WorkspaceBackgroundState extends State<WorkspaceBackground>{
 String? cached;Uint8List? bytes;
 @override Widget build(BuildContext context){
  final s=widget.store,dark=Theme.of(context).brightness==Brightness.dark;
  final colors=switch(s.background){
   'custom'=>[Color(s.backgroundStart),Color(s.backgroundEnd)],
   'ocean'=>dark?[const Color(0xff102b44),const Color(0xff176874)]:[const Color(0xffcdebf8),const Color(0xffb5dfeb)],
   'forest'=>dark?[const Color(0xff102d24),const Color(0xff244b35)]:[const Color(0xffdceee0),const Color(0xffb8d6bb)],
   'sunset'=>dark?[const Color(0xff331d31),const Color(0xff633b3c)]:[const Color(0xffffe4db),const Color(0xffffd5af)],
   'mono'=>dark?[const Color(0xff171717),const Color(0xff303030)]:[const Color(0xffeeeeee),Colors.white],
   _=>dark?[const Color(0xff13182e),const Color(0xff292044),const Color(0xff151d33)]:[const Color(0xffe9e7ff),const Color(0xfff8edfa),const Color(0xffe2f1ff)]
  };
  if(cached!=s.customBackground){cached=s.customBackground;try{bytes=cached==null?null:base64Decode(cached!);}catch(_){bytes=null;}}
  final image=widget.allowImage?bytes:null;
  final fit=switch(s.wallpaperFit){'contain'=>BoxFit.contain,'fill'=>BoxFit.fill,_=>BoxFit.cover};
  return Stack(fit:StackFit.expand,children:[
   RepaintBoundary(child:Stack(fit:StackFit.expand,children:[
    DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:colors))),
    if(image!=null)ClipRect(child:ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:s.wallpaperBlur,sigmaY:s.wallpaperBlur),child:Image.memory(image,fit:fit,cacheWidth:1920,gaplessPlayback:true,errorBuilder:(_,__,___)=>const SizedBox.shrink()))),
    if(image!=null||s.background=='custom')ColoredBox(color:(dark?Colors.black:Colors.white).withValues(alpha:s.wallpaperDim))
   ])),widget.child
  ]);
 }
}
// Own a local Material so InkWell and ListTile cannot paint their ink on
// an ancestor Scaffold outside this panel's clipping boundary.
class GlassPanel extends StatelessWidget{
 const GlassPanel({super.key,required this.child,this.padding=const EdgeInsets.all(16)});
 final Widget child;final EdgeInsets padding;
 @override Widget build(BuildContext context){
  final s=AppearanceScope.of(context);if(s==null)return Card(clipBehavior:Clip.antiAlias,child:Padding(padding:padding,child:ClipRect(child:child)));
  final colors=Theme.of(context).colorScheme,r=BorderRadius.circular(s.cornerRadius);
  final shape=RoundedRectangleBorder(borderRadius:r);
  final content=DecoratedBox(
   position:DecorationPosition.foreground,
   decoration:BoxDecoration(borderRadius:r,border:Border.all(color:panelBorder(s,colors))),
   child:Material(color:panelColor(s,colors),shape:shape,clipBehavior:Clip.antiAlias,
    child:Padding(padding:padding,child:ClipRect(clipBehavior:Clip.hardEdge,child:child))));
  return ClipRRect(borderRadius:r,clipBehavior:Clip.antiAlias,child:s.panelStyle=='glass'&&s.blur>0?BackdropFilter(filter:ImageFilter.blur(sigmaX:s.blur,sigmaY:s.blur),child:content):content);
 }
}

// Keep each scrolling row's ink attached to the row itself, not to a
// stationary Material behind the viewport. This prevents ghost borders
// and pressed/selected backgrounds outside a scrolled sidebar.
class BoundedMenuRow extends StatelessWidget{
 const BoundedMenuRow({super.key,required this.child});
 final Widget child;
 @override Widget build(BuildContext context){
  final s=AppearanceScope.of(context);
  final radius=(s?.cornerRadius??16).clamp(0.0,24.0).toDouble();
  return Padding(padding:EdgeInsets.symmetric(vertical:s?.compact==true?2:3),
   child:Material(type:MaterialType.transparency,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(radius)),clipBehavior:Clip.antiAlias,
    child:ListTileTheme(data:ListTileTheme.of(context).copyWith(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(radius),side:BorderSide(color:s==null?Colors.transparent:panelBorder(s,Theme.of(context).colorScheme))),minLeadingWidth:24,horizontalTitleGap:10,contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:3)),child:child)));
 }
}
Widget dialogBackdrop(BuildContext context,Widget? child){
 final s=AppearanceScope.of(context);if(s==null||s.panelStyle!='glass'||s.blur==0)return child??const SizedBox.shrink();
 return ClipRect(child:BackdropFilter(filter:ImageFilter.blur(sigmaX:s.blur,sigmaY:s.blur),child:child??const SizedBox.shrink()));
}
Future<T?> showWorkspaceDialog<T>({required BuildContext context,required WidgetBuilder builder,bool barrierDismissible=true})=>showDialog<T>(context:context,barrierDismissible:barrierDismissible,builder:(c)=>dialogBackdrop(c,builder(c)));
class GlassCard extends StatelessWidget{
 const GlassCard({super.key,required this.child});final Widget child;
 @override Widget build(BuildContext context){
  final s=AppearanceScope.of(context);
  if(s==null)return Card(child:child);
  return Padding(padding:EdgeInsets.all(s.compact?3:5),child:ClipRRect(borderRadius:BorderRadius.circular(s.cornerRadius),child:s.panelStyle=='glass'&&s.blur>0?BackdropFilter(filter:ImageFilter.blur(sigmaX:s.blur,sigmaY:s.blur),child:Card(clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,child:child)):Card(clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,child:child)));
 }
}
class GlobalGlassBackdrop extends StatelessWidget{
 const GlobalGlassBackdrop({super.key});
 @override Widget build(BuildContext context){
  final s=AppearanceScope.of(context);
  if(s==null||s.panelStyle!='glass'||s.blur==0)return const SizedBox.expand();
  return ClipRect(child:BackdropFilter(filter:ImageFilter.blur(sigmaX:s.blur,sigmaY:s.blur),child:const SizedBox.expand()));
 }
}
class AppearancePage extends StatefulWidget{
 const AppearancePage({super.key,required this.store});final WorkspaceStore store;
 @override State<AppearancePage> createState()=>_AppearancePageState();
}
class _AppearancePageState extends State<AppearancePage>{
 WorkspaceStore get s=>widget.store;
 Future<void> run(Future<void> Function() fn)async{try{await fn();}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not read or save appearance file.')));}}
 Future<void> pickColor(String key,int current)async{
  final selected=await showWorkspaceDialog<int>(context:context,builder:(_)=>HexColorDialog(value:current));if(selected!=null)await s.customize({key:selected});
 }
 Future<void> preset(String id)async{
  final settings=switch(id){
   'Aurora'=>{'themeChoice':'dark','background':'aurora','accent':0xff8976ea,'panelStyle':'glass','blur':16.0,'opacity':.12,'cornerRadius':24.0},
   'Arctic'=>{'themeChoice':'light','background':'ocean','accent':0xff3976c8,'panelStyle':'glass','blur':12.0,'opacity':.27,'cornerRadius':20.0},
   'Forest'=>{'themeChoice':'dark','background':'forest','accent':0xff5bbf8d,'panelStyle':'glass','blur':12.0,'opacity':.18,'cornerRadius':16.0},
   'Sunset'=>{'themeChoice':'dark','background':'sunset','accent':0xffffa369,'panelStyle':'glass','blur':18.0,'opacity':.18,'cornerRadius':28.0},
   _=>{'themeChoice':'dark','background':'mono','accent':0xff9b9b9b,'panelStyle':'solid','blur':0.0,'opacity':.6,'cornerRadius':8.0}
  };
  await s.preferences(clearImage:true);await s.customize(settings);
 }
 Widget slider(String label,String key,double value,double min,double max,{String suffix='',int divisions=20})=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Text('$label · ${suffix=='%'?(value*100).round():value.round()}$suffix'),
  Slider(value:value,min:min,max:max,divisions:divisions,onChanged:(v)=>s.previewAppearance({key:v}),onChangeEnd:(_)=>s.persist())
 ]);
 Widget choice(String label,String key,String value,List<String> options)=>Padding(padding:const EdgeInsets.symmetric(vertical:6),child:DropdownButtonFormField<String>(key:ValueKey('$key:$value'),initialValue:options.contains(value)?value:options.first,isExpanded:true,decoration:InputDecoration(labelText:label),items:[for(final x in options)DropdownMenuItem(value:x,child:Text(x))],onChanged:(v){if(v!=null)s.customize({key:v});}));
 Widget section(String title,List<Widget> items)=>Padding(padding:const EdgeInsets.only(bottom:16),child:GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),...items])));
 Future<void> exportTheme()=>FileTools.save('tworivo-theme.json',const JsonEncoder.withIndent('  ').convert({'format':'tworivo-theme-v1','appearance':s.appearanceSettings}));
 Future<void> importTheme()async{
  final f=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);if(f==null)return;
  final bytes=f.files.single.bytes;if(bytes==null||bytes.length>32000)throw const FormatException('Invalid theme size');
  final data=jsonDecode(utf8.decode(bytes));if(data is! Map||data['format']!='tworivo-theme-v1'||data['appearance'] is! Map)throw const FormatException('Invalid theme');
  await s.customize(Map<String,dynamic>.from(data['appearance'] as Map));
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:s,builder:(context,_){
  final theme=s.themeChoice=='legacy'?(s.dark?'dark':'light'):s.themeChoice;
  return Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:Text(tr(s,'Appearance'))),body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:ListView(padding:const EdgeInsets.all(18),children:[
   section('Live preview · all menus',[Text('Your workspace, your style',style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:10),Wrap(spacing:8,runSpacing:8,children:[FilledButton(onPressed:()=>showWorkspaceDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('Dialog preview'),content:const Text('The same theme is used throughout Tworivo.'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Close'))])),child:const Text('Preview dialog')),const Chip(label:Text('Idea')),Icon(Icons.star,color:Theme.of(context).colorScheme.primary)]),const SizedBox(height:8),const TextField(readOnly:true,decoration:InputDecoration(labelText:'Input preview',prefixIcon:Icon(Icons.search)))]),
   section('Presets',[Wrap(spacing:8,runSpacing:8,children:[for(final x in ['Aurora','Arctic','Forest','Sunset','Graphite'])OutlinedButton(onPressed:()=>preset(x),child:Text(x))]),choice('Theme mode','themeChoice',theme,['dark','light','system'])]),
   section('Colors & surfaces',[
    Wrap(spacing:10,runSpacing:8,children:[for(final c in [0xff8976ea,0xff3c9fe0,0xff16a085,0xffe59648,0xffd15d99,0xffe85b68,0xff888888,0xffd9b65d])ChoiceChip(label:Icon(Icons.circle,color:Color(c)),selected:s.accent==c,onSelected:(_)=>s.customize({'accent':c}))]),
    ListTile(leading:Icon(Icons.palette,color:Color(s.accent)),title:const Text('Custom accent (HEX / RGB)'),onTap:()=>pickColor('accent',s.accent)),
    choice('Surface style','panelStyle',s.panelStyle,['glass','solid','minimal']),
    slider('Panel blur','blur',s.blur,0,30,suffix:' px',divisions:30),slider('Panel tint opacity','opacity',s.opacity,.05,.8,suffix:'%'),slider('Corner radius','cornerRadius',s.cornerRadius,0,32,suffix:' px',divisions:32),
    SwitchListTile(title:const Text('Panel borders'),value:s.showBorders,onChanged:(v)=>s.customize({'showBorders':v})),if(s.showBorders)slider('Border opacity','borderOpacity',s.borderOpacity,0,.7,suffix:'%')
   ]),
   section('Background',[
    choice('Background palette','background',s.background,['aurora','ocean','forest','sunset','mono','custom']),
    if(s.background=='custom')...[ListTile(leading:Icon(Icons.circle,color:Color(s.backgroundStart)),title:const Text('Gradient start'),onTap:()=>pickColor('backgroundStart',s.backgroundStart)),ListTile(leading:Icon(Icons.circle,color:Color(s.backgroundEnd)),title:const Text('Gradient end'),onTap:()=>pickColor('backgroundEnd',s.backgroundEnd))],
    ListTile(leading:const Icon(Icons.image_outlined),title:const Text('Choose custom wallpaper'),subtitle:const Text('Local image, up to 1 MB'),onTap:()=>run(()async{final img=await FileTools.image(limit:1000000);if(img!=null)await s.preferences(image:img);})),
    if(s.customBackground!=null)...[TextButton(onPressed:()=>s.preferences(clearImage:true),child:const Text('Remove custom wallpaper')),choice('Image fit','wallpaperFit',s.wallpaperFit,['cover','contain','fill']),slider('Wallpaper blur','wallpaperBlur',s.wallpaperBlur,0,30,suffix:' px',divisions:30)],
    slider('Background shading','wallpaperDim',s.wallpaperDim,.35,.9,suffix:'%')
   ]),
   section('Layout & typography',[
    choice('Font family','fontChoice',s.fontChoice,['system','mono','serif']),slider('Text scale','textScale',s.textScale,.85,1.25,suffix:'%',divisions:8),slider('Sidebar width','sidebarWidth',s.sidebarWidth,220,340,suffix:' px',divisions:12),
    SwitchListTile(title:const Text('Compact spacing'),value:s.compact,onChanged:(v)=>s.customize({'compact':v})),SwitchListTile(title:const Text('Reduce motion'),value:s.reducedMotion,onChanged:(v)=>s.customize({'reducedMotion':v})),
    DropdownButtonFormField<String>(initialValue:['en','uk','pl','de'].contains(s.language)?s.language:'en',decoration:const InputDecoration(labelText:'Language / Мова / Język'),items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'uk',child:Text('Українська')),DropdownMenuItem(value:'pl',child:Text('Polski')),DropdownMenuItem(value:'de',child:Text('Deutsch'))],onChanged:(v)=>s.preferences(locale:v))
   ]),
   section('Theme files',[const Text('Only visual settings are exported. Wallpaper images, notes and credentials are excluded.'),ListTile(leading:const Icon(Icons.upload_file),title:const Text('Import theme JSON'),onTap:()=>run(importTheme)),ListTile(leading:const Icon(Icons.download),title:const Text('Export theme JSON'),onTap:()=>run(exportTheme)),ListTile(leading:const Icon(Icons.restart_alt),title:const Text('Reset appearance'),onTap:()async{final ok=await showWorkspaceDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Reset visual settings?'),content:const Text('Ideas and device connections will not be changed.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Reset'))]));if(ok==true)await s.resetAppearance();})])
  ]))));
 });
}
class HexColorDialog extends StatefulWidget{
 const HexColorDialog({super.key,required this.value});final int value;
 @override State<HexColorDialog> createState()=>_HexColorDialogState();
}
class _HexColorDialogState extends State<HexColorDialog>{
 late int r,g,b;late final TextEditingController hex;String? error;
 @override void initState(){super.initState();r=(widget.value>>16)&255;g=(widget.value>>8)&255;b=widget.value&255;hex=TextEditingController(text:code);}
 String get code=>'#${((r<<16)|(g<<8)|b).toRadixString(16).padLeft(6,'0').toUpperCase()}';
 int get value=>0xff000000|(r<<16)|(g<<8)|b;
 void update(int n,int channel){setState((){if(channel==0)r=n;else if(channel==1)g=n;else b=n;hex.text=code;error=null;});}
 @override void dispose(){hex.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Custom color'),content:SizedBox(width:360,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
  Container(height:70,decoration:BoxDecoration(color:Color(value),borderRadius:BorderRadius.circular(12))),const SizedBox(height:12),
  TextField(controller:hex,decoration:InputDecoration(labelText:'HEX #RRGGBB',errorText:error),onChanged:(text){final raw=text.replaceFirst('#','');final n=raw.length==6?int.tryParse(raw,radix:16):null;setState((){if(n==null){error='Enter six hexadecimal digits';return;}r=(n>>16)&255;g=(n>>8)&255;b=n&255;error=null;});}),
  for(final (index,channel) in [r,g,b].indexed)Row(children:[Text(['R','G','B'][index]),Expanded(child:Slider(value:channel.toDouble(),min:0,max:255,divisions:255,onChanged:(v)=>update(v.round(),index))),SizedBox(width:35,child:Text('$channel'))])
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),FilledButton(onPressed:error==null?()=>Navigator.pop(context,value):null,child:const Text('Apply'))]);
}

class SafeWorkspaceImage extends StatefulWidget{
 const SafeWorkspaceImage({super.key,required this.data,required this.height,this.cacheHeight=400});
 final String data;final double height;final int cacheHeight;
 @override State<SafeWorkspaceImage> createState()=>_SafeWorkspaceImageState();
}
class _SafeWorkspaceImageState extends State<SafeWorkspaceImage>{
 String? cached;Uint8List? bytes;
 @override Widget build(BuildContext context){
  if(cached!=widget.data){cached=widget.data;try{bytes=base64Decode(widget.data);}catch(_){bytes=null;}}
  if(bytes==null)return const SizedBox.shrink();
  return Image.memory(bytes!,height:widget.height,cacheHeight:widget.cacheHeight,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const SizedBox.shrink());
 }
}
