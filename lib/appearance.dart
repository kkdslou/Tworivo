import 'dart:convert';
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
class WorkspaceBackground extends StatelessWidget{
  const WorkspaceBackground({super.key,required this.store,required this.child});
  final WorkspaceStore store;final Widget child;
  @override Widget build(BuildContext context){
    final colors=store.background=='ocean'?[const Color(0xff102b44),const Color(0xff176874),const Color(0xff1a3049)]:store.background=='mono'?(store.dark?[const Color(0xff171717),const Color(0xff303030)]:[const Color(0xffeeeeee),Colors.white]):store.dark?[const Color(0xff13182e),const Color(0xff292044),const Color(0xff151d33)]:[const Color(0xffe9e7ff),const Color(0xfff8edfa),const Color(0xffe2f1ff)];
    return Stack(fit:StackFit.expand,children:[
      DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:colors))),
      if(store.customBackground!=null)Image.memory(base64Decode(store.customBackground!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink()),
      if(store.customBackground!=null)ColoredBox(color:store.dark?Colors.black54:Colors.white54),
      child
    ]);
  }
}
class AppearancePage extends StatelessWidget{
  const AppearancePage({super.key,required this.store});final WorkspaceStore store;
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:store,builder:(context,_)=>Scaffold(appBar:AppBar(title:Text(tr(store,'Appearance'))),body:ListView(padding:const EdgeInsets.all(20),children:[
    SwitchListTile(title:Text(tr(store,'Dark theme')),value:store.dark,onChanged:store.setTheme),
    const Text('Accent color'),Wrap(spacing:12,children:[for(final c in [0xff8976ea,0xff3c9fe0,0xff16a085,0xffe59648,0xffd15d99,0xff888888])ChoiceChip(label:Icon(Icons.circle,color:Color(c)),selected:store.accent==c,onSelected:(_)=>store.preferences(accentValue:c))]),
    const SizedBox(height:16),const Text('Glass blur'),Slider(value:store.blur,min:0,max:30,divisions:15,onChanged:(v)=>store.preferences(blurValue:v)),
    const Text('Glass opacity'),Slider(value:store.opacity,min:.05,max:.8,onChanged:(v)=>store.preferences(opacityValue:v)),
    DropdownButtonFormField<String>(value:store.background,decoration:const InputDecoration(labelText:'Background'),items:[for(final v in ['aurora','ocean','mono'])DropdownMenuItem(value:v,child:Text(v))],onChanged:(v)=>store.preferences(backdrop:v,clearImage:true)),
    ListTile(title:const Text('Custom background'),subtitle:const Text('Local image, up to 1 MB'),onTap:()async{try{final image=await FileTools.image(limit:1000000);if(image!=null)await store.preferences(image:image);}catch(_){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Image could not be loaded or exceeds 1 MB')));}}),
    TextButton(onPressed:()=>store.preferences(clearImage:true),child:const Text('Remove custom image')),
    DropdownButtonFormField<String>(value:['en','uk','pl','de'].contains(store.language)?store.language:'en',decoration:const InputDecoration(labelText:'Language / Мова / Język'),items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'uk',child:Text('Українська')),DropdownMenuItem(value:'pl',child:Text('Polski')),DropdownMenuItem(value:'de',child:Text('Deutsch'))],onChanged:(v)=>store.preferences(locale:v)),
    const Text('Main workspace translations; advanced settings are currently in English.')
  ])));
}
