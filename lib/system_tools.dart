import 'appearance.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/window_manager.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'workspace.dart';
import 'vault.dart';
import 'app_lock.dart';

const appVersion='0.11.1';
const releases='https://github.com/kkdslou/Tworivo/releases';
bool newer(String version){
 final m=RegExp(r'^v?(\d+)\.(\d+)\.(\d+)(?:-preview)?$').firstMatch(version);
 if(m==null)return false;
 final current=appVersion.split('.').map(int.parse).toList();
 for(var i=0;i<3;i++){final n=int.parse(m.group(i+1)!);if(n!=current[i])return n>current[i];}return false;
}
class SystemTools extends ChangeNotifier{
 SystemTools(this.store,this.lock);
 final WorkspaceStore store;final AppLock lock;
 Timer? timer;bool checking=false,notificationReady=false,reminderBusy=false;
 String? latest,updateError;
 final notifications=FlutterLocalNotificationsPlugin();
 Future<void> start()async{
  if(Platform.isWindows){
   try{notificationReady=await notifications.initialize(const InitializationSettings(windows:WindowsInitializationSettings(appName:'Tworivo',appUserModelId:'com.tworivo.desktop',guid:'e3801cb4-77da-4dd9-9615-e923c11161ca')))??false;}catch(_){}
  }
  timer=Timer.periodic(const Duration(seconds:30),(_)=>unawaited(checkReminders()));
  if(store.autoCheckUpdates)unawaited(checkUpdates());
  unawaited(checkReminders());
 }
 Future<void> checkUpdates()async{
  if(checking)return;checking=true;updateError=null;notifyListeners();
  try{
   final response=await http.get(Uri.parse('https://api.github.com/repos/kkdslou/Tworivo/releases?per_page=20'),headers:{'Accept':'application/vnd.github+json'}).timeout(const Duration(seconds:12));
   if(response.statusCode!=200)throw StateError('GitHub unavailable');
   final list=jsonDecode(response.body) as List;
   latest=null;
   for(final r in list){if(r['draft']==true)continue;final tag=r['tag_name'] as String;if(newer(tag)&&(r['assets'] as List).any((x)=>x['name']=='Tworivo-Setup.exe')){latest=tag;break;}}
  }catch(_){updateError='Could not check for updates';}finally{checking=false;notifyListeners();}
 }
 Future<void> openUpdates()=>launchUrl(Uri.parse(releases),mode:LaunchMode.externalApplication).then((_) {});
 Future<void> checkReminders()async{
  if(!store.reminderEnabled||lock.locked||reminderBusy)return;
  reminderBusy=true;
  try{
   for(final i in store.activeIdeas.where((x)=>!store.isArchived(x.collectionId)&&x.status!=IdeaStatus.done&&x.due!=null&&!x.due!.isAfter(DateTime.now())).take(10)){
    final key='${i.id}:${i.due!.toUtc().toIso8601String()}';
    if(store.notified.contains(key))continue;
    if(notificationReady){try{await notifications.show(i.id.hashCode&0x7fffffff,'Tworivo reminder','You have a task due.',const NotificationDetails(windows:WindowsNotificationDetails()));}catch(_){}}
    await store.markNotified(key);
    if(lock.locked)break;
    notifyListeners();
   }
  }finally{reminderBusy=false;}
 }
 List<Idea> get overdue=>store.activeIdeas.where((i)=>!store.isArchived(i.collectionId)&&i.status!=IdeaStatus.done&&i.due!=null&&!i.due!.isAfter(DateTime.now())).toList();
 static const runKey=r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
 Future<bool> startupEnabled()async{
  if(!Platform.isWindows)return false;
  final r=await Process.run('reg.exe',['query',runKey,'/v','Tworivo']);
  return r.exitCode==0;
 }
 Future<void> setStartup(bool enabled)async{
  if(!Platform.isWindows)return;
  if(enabled){
   final result=await Process.run('reg.exe',['add',runKey,'/v','Tworivo','/t','REG_SZ','/d','"${Platform.resolvedExecutable}"','/f']);
   if(result.exitCode!=0)throw StateError('Windows rejected startup setting');
  }else if(await startupEnabled()){
   final result=await Process.run('reg.exe',['delete',runKey,'/v','Tworivo','/f']);if(result.exitCode!=0)throw StateError('Windows rejected startup setting');
  }
  notifyListeners();
 }
 Future<void> restoreLocalBackup()async{
  final repo=store.repository;if(repo is! EncryptedSqliteRepository)throw StateError('No encrypted vault');
  final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['twbackup']);
  if(result==null)return;
  final file=result.files.single;if(file.path==null||file.size>16000000)throw const FormatException('Invalid backup file');
  final decoded=await CipherBox.open(Map<String,dynamic>.from(jsonDecode(await File(file.path!).readAsString()) as Map),repo.key,context:'tworivo-local-v1');
  await store.importBackup(Map<String,dynamic>.from(jsonDecode(decoded) as Map));
 }
 Future<void> importFolder()async{
  final path=await FilePicker.platform.getDirectoryPath();if(path==null)return;
  final root=Directory(path);final files=<File>[];
  await for(final entity in root.list(recursive:true,followLinks:false)){
   if(entity is File&&['.md','.txt'].contains(p.extension(entity.path).toLowerCase())){files.add(entity);if(files.length>=100)break;}
  }
  final records=<Idea>[];var total=0;
  for(final file in files){final n=await file.length();if(n>120000||total+n>350000)continue;
   try{final body=await file.readAsString();records.add(Idea(id:'import-${records.length}',title:p.basenameWithoutExtension(file.path),body:body,updatedAt:DateTime.now().toUtc()));total+=n;}catch(_){}}
  await store.importIdeas(records);if(records.isEmpty)throw StateError('No readable Markdown/text files');
 }
 @override void dispose(){timer?.cancel();super.dispose();}
}
class SystemPage extends StatefulWidget{
 const SystemPage({super.key,required this.tools});final SystemTools tools;
 @override State<SystemPage> createState()=>_SystemPageState();
}
class _SystemPageState extends State<SystemPage>{
 bool startup=false;String? error;
 @override void initState(){super.initState();widget.tools.startupEnabled().then((v){if(mounted)setState(()=>startup=v);});}
 Future<void> run(Future<void> Function() fn)async{try{await fn();}catch(_){if(mounted)setState(()=>error='Operation failed. Check file or OS permissions.');}}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:Listenable.merge([widget.tools,widget.tools.store]),builder:(context,_){
  final t=widget.tools,s=t.store;
  return Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:const Text('System settings')),body:ListView(padding:const EdgeInsets.all(20),children:[
   Text('Tworivo $appVersion',style:Theme.of(context).textTheme.headlineSmall),
   SwitchListTile(title:const Text('Check updates automatically at startup'),value:s.autoCheckUpdates,onChanged:(v)=>s.systemPrefs(updates:v)),
   ListTile(title:Text(t.checking?'Checking…':t.latest==null?t.updateError??'Check for updates':'Update available: ${t.latest}'),onTap:t.checking?null:t.checkUpdates,trailing:const Icon(Icons.refresh)),
   TextButton(onPressed:t.openUpdates,child:const Text('Open official downloads')),
   const Text('Preview installers are unsigned. Download and install manually; no silent execution.'),
   const Divider(),
   if(Platform.isWindows)SwitchListTile(title:const Text('Launch with Windows'),value:startup,onChanged:(v)=>run(()async{await t.setStartup(v);if(mounted)setState(()=>startup=v);})),
   if(Platform.isWindows||Platform.isLinux)DropdownButtonFormField<String>(value:['N','J','K','B'].contains(s.shortcut)?s.shortcut:'N',decoration:const InputDecoration(labelText:'Quick capture shortcut'),items:[for(final k in ['N','J','K','B'])DropdownMenuItem(value:k,child:Text('Ctrl + Shift + $k'))],onChanged:(v)=>s.systemPrefs(hotkey:v)),
   SwitchListTile(title:const Text('Automatic encrypted daily backups'),subtitle:const Text('Up to 7 local copies; same OS key required'),value:s.autoBackup,onChanged:(v)=>s.systemPrefs(backup:v)),
   ListTile(title:const Text('Import an encrypted local backup'),subtitle:const Text('Adds recovered ideas; does not overwrite current ones'),onTap:()=>run(t.restoreLocalBackup)),
   SwitchListTile(title:const Text('Task reminders'),subtitle:const Text('While app is running; notifications hide idea titles'),value:s.reminderEnabled,onChanged:(v)=>s.systemPrefs(reminders:v)),
   for(final i in t.overdue)ListTile(leading:const Icon(Icons.event_busy),title:Text(i.title),subtitle:const Text('Due')),
   const Divider(),ListTile(title:const Text('Import Notion / Obsidian Markdown folder'),subtitle:const Text('Up to 100 text files; no proprietary databases'),onTap:()=>run(t.importFolder)),
   if(error!=null)Text(error!)
  ]));
 });
}
class QuickNotes extends StatefulWidget{
 const QuickNotes({super.key,required this.store});final WorkspaceStore store;
 @override State<QuickNotes> createState()=>_QuickNotesState();
}
class _QuickNotesState extends State<QuickNotes>{
 final input=TextEditingController();bool top=false;
 @override void dispose(){input.dispose();if(top)unawaited(windowManager.setAlwaysOnTop(false).catchError((_){}));super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:const Text('Quick notes'),actions:[if(Platform.isWindows||Platform.isLinux)IconButton(tooltip:'Always on top',icon:Icon(top?Icons.push_pin:Icons.push_pin_outlined),onPressed:()async{await windowManager.setAlwaysOnTop(!top);if(mounted)setState(()=>top=!top);})]),body:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
  TextField(controller:input,minLines:3,maxLines:7,decoration:const InputDecoration(labelText:'Capture a thought')),
  FilledButton(onPressed:()async{final text=input.text.trim();if(text.isEmpty)return;await widget.store.saveIdea(title:text.split('\n').first,body:text,tags:['quick-note']);input.clear();},child:const Text('Save quick note')),
  Expanded(child:ListenableBuilder(listenable:widget.store,builder:(context,_)=>ListView(children:[for(final i in widget.store.activeIdeas.where((i)=>i.tags.contains('quick-note')))GlassCard(child:ListTile(title:Text(i.title),subtitle:Text(i.body,maxLines:3,overflow:TextOverflow.ellipsis)))])))
 ])));
}
