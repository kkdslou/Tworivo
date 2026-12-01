import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:window_manager/window_manager.dart';
import 'appearance.dart';
import 'workspace.dart';
import 'hub.dart';
import 'desktop.dart';
import 'file_tools.dart';

const priorities=['low','normal','high','urgent'];
const recurrences=['none','daily','weekly','monthly'];
const advancedModes=['Advanced tasks','Gantt','Automation','Extensions','Pomodoro','PDF & local AI','Interface','Local profile'];
const projectIcons={'folder':Icons.folder_special_outlined,'game':Icons.sports_esports_outlined,'code':Icons.code,'web':Icons.language,'art':Icons.palette_outlined,'study':Icons.school_outlined,'work':Icons.work_outline};
const navigationGroups=['Dashboard','Focus Mode','Split View','Statistics','Timeline','Theme & Template Store','Workspaces',...advancedModes,'Shared projects'];
List<String> orderedNavigation(WorkspaceStore s){
 final saved=(s.hubSettings['navigationOrder'] as List? ?? []).whereType<String>().where(navigationGroups.contains);
 return {...saved,...navigationGroups}.toList();
}
Future<void> taskOptions(BuildContext context,WorkspaceStore s,Idea original)async{
 await showWorkspaceDialog<void>(context:context,builder:(c)=>_TaskDialog(store:s,id:original.id));
}
class _TaskDialog extends StatefulWidget{
 const _TaskDialog({required this.store,required this.id});
 final WorkspaceStore store;final String id;
 @override State<_TaskDialog> createState()=>_TaskDialogState();
}
class _TaskDialogState extends State<_TaskDialog>{
 WorkspaceStore get s=>widget.store;Idea? get idea=>s.byId(widget.id);
 Future<void> date(bool start)async{
  final i=idea;if(i==null)return;
  final current=(start?i.start:i.due)??DateTime.now();
  final low=DateTime(1900),high=DateTime(2200);
  final d=await showDatePicker(context:context,initialDate:current.isBefore(low)||current.isAfter(high)?DateTime.now():current,firstDate:low,lastDate:high,builder:dialogBackdrop);
  if(d==null)return;
  final value=DateTime(d.year,d.month,d.day,current.hour,current.minute);
  if(start&&i.due!=null&&value.isAfter(i.due!)||!start&&i.start!=null&&value.isBefore(i.start!)){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Start must be before deadline.')));return;}
  await s.patchIdea(i.id,{start?'start':'due':value.toUtc().toIso8601String()});
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:s,builder:(context,_){
  final i=idea;if(i==null)return const AlertDialog(content:Text('Task no longer exists.'));
  final tasks=i.subtasks;final done=tasks.where((t)=>t['done']==true).length;
  return AlertDialog(scrollable:true,insetPadding:const EdgeInsets.all(12),title:Text(i.title,maxLines:2,overflow:TextOverflow.ellipsis),content:SizedBox(width:480,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   DropdownButtonFormField<String>(key:ValueKey(i.priority),initialValue:i.priority,isExpanded:true,decoration:const InputDecoration(labelText:'Priority'),items:[for(final p in priorities)DropdownMenuItem(value:p,child:Text(p))],onChanged:(v)=>s.patchIdea(i.id,{'priority':v})),
   ListTile(title:Text(i.start==null?'Start date':i.start!.toString().substring(0,10)),trailing:IconButton(onPressed:()=>s.patchIdea(i.id,{'start':null}),icon:const Icon(Icons.clear)),onTap:()=>date(true)),
   ListTile(title:Text(i.due==null?'Deadline':i.due!.toString().substring(0,10)),trailing:IconButton(onPressed:()=>s.patchIdea(i.id,{'due':null}),icon:const Icon(Icons.clear)),onTap:()=>date(false)),
   DropdownButtonFormField<String>(key:ValueKey(i.recurrence),initialValue:i.recurrence,isExpanded:true,decoration:const InputDecoration(labelText:'Repeat after completion'),items:[for(final r in recurrences)DropdownMenuItem(value:r,child:Text(r))],onChanged:(v)=>s.patchIdea(i.id,{'recurrence':v})),
   const SizedBox(height:12),Text('Subtasks: $done / ${tasks.length}'),LinearProgressIndicator(value:tasks.isEmpty?0:done/tasks.length),
   for(final (n,t) in tasks.indexed)Row(children:[Expanded(child:CheckboxListTile(contentPadding:EdgeInsets.zero,value:t['done']==true,title:Text(t['title'].toString()),onChanged:(v){final updated=i.subtasks;updated[n]={...t,'done':v==true};s.patchIdea(i.id,{'subtasks':updated});})),IconButton(tooltip:'Remove subtask',onPressed:(){final updated=i.subtasks..removeAt(n);s.patchIdea(i.id,{'subtasks':updated});},icon:const Icon(Icons.close))]),
   TextButton.icon(onPressed:()async{final title=await hubPrompt(context,'New subtask');if(title==null||title.isEmpty||!mounted)return;final latest=idea;if(latest==null||latest.subtasks.length>=100)return;await s.patchIdea(i.id,{'subtasks':[...latest.subtasks,{'id':const Uuid().v4(),'title':title,'done':false}]});},icon:const Icon(Icons.add),label:const Text('Add subtask')),
   const Divider(),Text(s.isBlocked(i)?'Dependencies · blocked':'Dependencies'),
   for(final other in s.visibleIdeas.where((x)=>x.id!=i.id&&(i.dependencies.contains(x.id)||s.canDepend(i.id,x.id))).take(100))CheckboxListTile(contentPadding:EdgeInsets.zero,title:Text(other.title,maxLines:2,overflow:TextOverflow.ellipsis),value:i.dependencies.contains(other.id),onChanged:(v)=>s.setDependencies(i.id,v==true?[...i.dependencies,other.id]:i.dependencies.where((x)=>x!=other.id).toList())),
   for(final id in i.dependencies.where((x)=>s.byId(x)==null))ListTile(title:const Text('Missing dependency'),trailing:IconButton(icon:const Icon(Icons.remove_circle_outline),onPressed:()=>s.setDependencies(i.id,i.dependencies.where((x)=>x!=id).toList())))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Done'))]);
 });
}
class AdvancedPage extends StatefulWidget{
 const AdvancedPage({super.key,required this.store,required this.mode,required this.edit});
 final WorkspaceStore store;final String mode;final void Function(Idea) edit;
 @override State<AdvancedPage> createState()=>_AdvancedPageState();
}
class _AdvancedPageState extends State<AdvancedPage>{
 WorkspaceStore get s=>widget.store;
 String priority='all',query='',model='',aiOutput='',message='';
 bool busy=false,mini=false,working=true,running=false;
 Timer? timer;DateTime? finish;
 int seconds=25*60,workMinutes=25,breakMinutes=5;
 final text=TextEditingController();
 @override void dispose(){timer?.cancel();text.dispose();if(mini&&DesktopController.supported){unawaited(windowManager.setAlwaysOnTop(false).catchError((_){ }));}super.dispose();}
 Future<void> run(Future<void> Function() action)async{
  if(busy)return;setState(()=>busy=true);
  try{await action();}catch(e){if(mounted)setState(()=>message=e is FormatException?e.message:'Operation failed. Check settings, permissions or dependencies.');}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:s,builder:(context,_)=>Scaffold(
  appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:Text(widget.mode)),
  body:SafeArea(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
   if(busy)const LinearProgressIndicator(),
   if(message.isNotEmpty)ListTile(title:Text(message),trailing:IconButton(icon:const Icon(Icons.close),onPressed:()=>setState(()=>message=''))),
   Expanded(child:switch(widget.mode){
    'Advanced tasks'=>tasks(),'Gantt'=>gantt(),'Automation'=>automation(),'Extensions'=>extensions(),'Pomodoro'=>pomodoro(),'PDF & local AI'=>tools(),'Interface'=>interface(),'Local profile'=>profile(),_=>const SizedBox.shrink()
   })
  ])))));
 Widget panel(String title,List<Widget> children)=>GlassCard(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),...children])));
 Widget tasks(){
  final list=s.filter(query:query).where((i)=>priority=='all'||i.priority==priority).toList();
  return ListView(children:[
   TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search tasks'),onChanged:(v)=>setState(()=>query=v)),
   const SizedBox(height:8),
   Wrap(spacing:5,children:[for(final p in ['all',...priorities])ChoiceChip(label:Text(p),selected:priority==p,onSelected:(_)=>setState(()=>priority=p))]),
   for(final i in list)GlassCard(child:ListTile(title:Text(i.title,maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text('${i.priority} · ${i.status.name} · ${i.subtasks.where((t)=>t['done']==true).length}/${i.subtasks.length} subtasks${s.isBlocked(i)?' · blocked':''}'),onTap:()=>taskOptions(context,s,i),trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit'){widget.edit(i);}else{run(()=>s.changeStatus(i,IdeaStatus.values.byName(v)));}},itemBuilder:(_)=>[const PopupMenuItem(value:'edit',child:Text('Edit idea')),for(final status in IdeaStatus.values)PopupMenuItem(value:status.name,child:Text(status.name))]))),
   if(list.isEmpty)const Center(child:Text('No matching tasks'))
  ]);
 }
 Widget gantt(){
  final items=s.visibleIdeas.where((i)=>i.due!=null).toList()..sort((a,b)=>a.due!.compareTo(b.due!));
  if(items.isEmpty)return const Center(child:Text('Set deadlines and start dates in Advanced tasks.'));
  final first=items.map((i)=>i.start??i.due!).reduce((a,b)=>a.isBefore(b)?a:b);
  final last=items.last.due!;
  final span=(last.difference(first).inDays+1).clamp(1,36500).toInt();
  final color=Theme.of(context).colorScheme;
  return ListView(children:[
   Text('${first.toString().substring(0,10)} — ${last.toString().substring(0,10)} · $span days',style:Theme.of(context).textTheme.titleMedium),
   for(final i in items.take(300))GlassCard(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(i.title,maxLines:2,overflow:TextOverflow.ellipsis),Text('${i.priority} · ${i.due!.toString().substring(0,10)}${s.isBlocked(i)?' · blocked':''}'),
    const SizedBox(height:8),
    LayoutBuilder(builder:(c,b){final start=((i.start??i.due!).difference(first).inDays/span).clamp(0.0,1.0).toDouble();final end=((i.due!.difference(first).inDays+1)/span).clamp(start,1.0).toDouble();return SizedBox(height:18,child:Stack(children:[Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(color:color.surfaceContainerHighest,borderRadius:BorderRadius.circular(6)))),Positioned(left:start*b.maxWidth,width:(end-start)*b.maxWidth,top:0,bottom:0,child:DecoratedBox(decoration:BoxDecoration(color:s.isBlocked(i)?color.error:color.primary,borderRadius:BorderRadius.circular(6))))]));}),
    TextButton(onPressed:()=>taskOptions(context,s,i),child:const Text('Schedule'))
   ]))),
   if(items.length>300)const Text('Showing first 300 scheduled tasks.')
  ]);
 }
 Future<void> newRule()async{
  String status='done',action='pin',tag='';
  final result=await showWorkspaceDialog<Map<String,dynamic>>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setLocal)=>AlertDialog(scrollable:true,title:const Text('New rule'),content:Column(mainAxisSize:MainAxisSize.min,children:[
   DropdownButtonFormField<String>(initialValue:status,isExpanded:true,decoration:const InputDecoration(labelText:'When status becomes'),items:[for(final v in IdeaStatus.values)DropdownMenuItem(value:v.name,child:Text(v.name))],onChanged:(v)=>setLocal(()=>status=v!)),
   DropdownButtonFormField<String>(initialValue:action,isExpanded:true,decoration:const InputDecoration(labelText:'Action'),items:[for(final a in ['pin','favorite','tag'])DropdownMenuItem(value:a,child:Text(a))],onChanged:(v)=>setLocal(()=>action=v!)),
   if(action=='tag')TextField(decoration:const InputDecoration(labelText:'Tag'),onChanged:(v)=>setLocal(()=>tag=v.trim()))
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:action=='tag'&&tag.isEmpty?null:()=>Navigator.pop(c,{'id':const Uuid().v4(),'status':status,'action':action,'value':tag,'enabled':true}),child:const Text('Create'))])));
  if(result!=null)await s.hubPrefs({'rules':[...hubEntries(s,'rules'),result]});
 }
 Widget automation()=>ListView(children:[
  const Text('Local rules run on explicit status changes. No scripts or network actions.'),
  FilledButton(onPressed:newRule,child:const Text('Create rule')),
  for(final (n,r) in hubEntries(s,'rules').indexed)GlassCard(child:ListTile(title:Text('${r['status']} → ${r['action']} ${r['value']??''}'),leading:Switch(value:r['enabled']==true,onChanged:(v){final all=hubEntries(s,'rules');all[n]={...r,'enabled':v};s.hubPrefs({'rules':all});}),trailing:IconButton(onPressed:(){final all=hubEntries(s,'rules')..removeAt(n);s.hubPrefs({'rules':all});},icon:const Icon(Icons.delete_outline))))
 ]);
 Future<void> importExtension()async{
  final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);if(picked==null)return;
  final bytes=picked.files.single.bytes;if(bytes==null||bytes.length>32000)throw const FormatException('Extension exceeds 32 KB.');
  final j=Map<String,dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);
  if(j['format']!='tworivo-extension-v1'||j['name'] is! String||j['rules'] is! List)throw const FormatException('Invalid extension manifest.');
  final rules=<Map<String,dynamic>>[];
  for(final r in (j['rules'] as List).take(20)){
   if(r is! Map||!IdeaStatus.values.any((v)=>v.name==r['status'])||!['pin','favorite','tag'].contains(r['action']))throw const FormatException('Unsupported extension rule.');
   final value=r['value']?.toString()??'';if(value.length>80||(r['action']=='tag'&&value.isEmpty))throw const FormatException('Invalid tag.');
   rules.add({'id':const Uuid().v4(),'status':r['status'],'action':r['action'],'value':value,'enabled':false});
  }
  await s.hubPrefs({'extensions':[...hubEntries(s,'extensions'),{'name':j['name'],'rules':rules}],'rules':[...hubEntries(s,'rules'),...rules]});
 }
 Widget extensions()=>ListView(children:[
  const Text('Import declarative extension packs. Rules start disabled and can be reviewed in Automation. Arbitrary executable plug-ins are not supported.'),
  FilledButton(onPressed:()=>run(importExtension),child:const Text('Import JSON extension')),
  OutlinedButton(onPressed:()=>run(()=>FileTools.save('extension-example.json',jsonEncode({'format':'tworivo-extension-v1','name':'Finish & pin','rules':[{'status':'done','action':'pin'}]}))),child:const Text('Export example manifest')),
  for(final e in hubEntries(s,'extensions'))ListTile(leading:const Icon(Icons.extension_outlined),title:Text(e['name'].toString()),subtitle:Text('${(e['rules'] as List).length} rules'))
 ]);
 void tick(){
  if(!mounted||finish==null)return;
  final remaining=finish!.difference(DateTime.now()).inSeconds;
  setState(()=>seconds=remaining.clamp(0,7200).toInt());
  if(remaining<=0){timer?.cancel();setState((){running=false;working=!working;seconds=(working?workMinutes:breakMinutes)*60;});ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(working?'Break complete':'Focus session complete')));}
 }
 void toggleTimer(){if(running){timer?.cancel();setState(()=>running=false);}else{setState((){running=true;finish=DateTime.now().add(Duration(seconds:seconds));});timer=Timer.periodic(const Duration(milliseconds:250),(_)=>tick());}}
 Widget pomodoro()=>ListView(children:[panel(working?'Focus':'Break',[
  Center(child:Text('${(seconds~/60).toString().padLeft(2,'0')}:${(seconds%60).toString().padLeft(2,'0')}',style:Theme.of(context).textTheme.displayLarge)),
  Wrap(alignment:WrapAlignment.center,spacing:8,children:[FilledButton(onPressed:toggleTimer,child:Text(running?'Pause':'Start')),OutlinedButton(onPressed:(){timer?.cancel();setState(()=>seconds=(working?workMinutes:breakMinutes)*60);setState(()=>running=false);},child:const Text('Reset'))]),
  DropdownButtonFormField<int>(initialValue:workMinutes,isExpanded:true,decoration:const InputDecoration(labelText:'Focus minutes'),items:[for(final n in [10,15,25,45,60])DropdownMenuItem(value:n,child:Text('$n'))],onChanged:running?null:(v)=>setState((){workMinutes=v!;if(working)seconds=workMinutes*60;})),
  DropdownButtonFormField<int>(initialValue:breakMinutes,isExpanded:true,decoration:const InputDecoration(labelText:'Break minutes'),items:[for(final n in [5,10,15,20])DropdownMenuItem(value:n,child:Text('$n'))],onChanged:running?null:(v)=>setState((){breakMinutes=v!;if(!working)seconds=breakMinutes*60;})),
  const Text('Timer runs on this screen; take breaks when needed.')
 ])]);
 Future<void> pdfExport()async{
  final items=s.filter(query:query).take(100).toList();if(items.isEmpty)throw const FormatException('No ideas to export.');
  final path=Platform.isWindows?(Platform.environment['WINDIR']??r'C:\Windows')+r'\Fonts\arial.ttf':'/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
  final fontFile=File(path);pw.Font? font;
  if(await fontFile.exists())font=pw.Font.ttf(ByteData.sublistView(await fontFile.readAsBytes()));
  final content=s.exportIdeas(items,markdown:false);if(font==null&&content.runes.any((r)=>r>255))throw const FormatException('Unicode font unavailable on this device.');
  final doc=pw.Document();final lines=<String>[];
  for(final line in content.split('\n')){final runes=line.runes.toList();if(runes.isEmpty)lines.add('');else{for(var offset=0;offset<runes.length;offset+=85){lines.add(String.fromCharCodes(runes.skip(offset).take(85)));}}if(lines.length>2000)throw const FormatException('Export exceeds 2000 lines. Filter the ideas first.');}
  doc.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,maxPages:80,margin:const pw.EdgeInsets.all(38),build:(_)=>[pw.Text('Tworivo',style:pw.TextStyle(font:font,fontSize:24)),pw.SizedBox(height:12),for(final line in lines)pw.Padding(padding:const pw.EdgeInsets.only(bottom:3),child:pw.Text(line,style:pw.TextStyle(font:font,fontSize:10)))]));
  final bytes=await doc.save();
  final out=await FilePicker.platform.saveFile(fileName:'tworivo-ideas.pdf',bytes:bytes,type:FileType.custom,allowedExtensions:['pdf']);
  if(out!=null&&(Platform.isWindows||Platform.isLinux))await File(out).writeAsBytes(bytes,flush:true);
 }
 Future<void> localAI()async{
  if(!Platform.isWindows&&!Platform.isLinux)throw const FormatException('Local AI is available on desktop.');
  if(model.trim().isEmpty||!RegExp(r'^[a-zA-Z0-9_.:/-]{1,100}$').hasMatch(model.trim())||model.toLowerCase().contains('cloud'))throw const FormatException('Choose an installed local model, not a cloud model.');
  final source=text.text.trim();if(source.isEmpty||source.length>12000)throw const FormatException('Enter up to 12,000 characters.');
  final client=http.Client();
  try{final r=await client.post(Uri.parse('http://127.0.0.1:11434/api/generate'),headers:{'Content-Type':'application/json'},body:jsonEncode({'model':model.trim(),'stream':false,'prompt':'Organize these notes into a concise project plan. Do not execute anything. Notes:\n$source','options':{'num_predict':512}})).timeout(const Duration(minutes:2));
   if(r.statusCode!=200)throw const FormatException('Local model not available. Start your installed local model.');
   final output=(jsonDecode(r.body) as Map)['response']?.toString()??'';if(mounted)setState(()=>aiOutput=output);
  }finally{client.close();}
 }
 Future<void> importPdf()async{
  final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf'],withData:true);if(picked==null)return;
  final f=picked.files.single;final b=f.bytes;if(b==null||b.length<5||b.length>160000||ascii.decode(b.take(5).toList(),allowInvalid:true)!='%PDF-')throw const FormatException('Choose a PDF of up to 160 KB.');
  final id=const Uuid().v4();await s.saveIdea(id:id,title:f.name,body:'Imported PDF attachment',tags:['pdf']);
  await s.patchIdea(id,{'attachments':[{'name':f.name,'kind':'file','data':base64Encode(b)}]});
 }
 Widget tools()=>ListView(children:[
  panel('PDF export',[TextField(decoration:const InputDecoration(labelText:'Filter ideas to export'),onChanged:(v)=>setState(()=>query=v)),FilledButton(onPressed:busy?null:()=>run(pdfExport),child:const Text('Export PDF')),OutlinedButton(onPressed:busy?null:()=>run(importPdf),child:const Text('Import PDF as attachment (160 KB max)'))]),
  panel('Local AI connector',[const Text('Optional: use an already installed local Ollama model. Only the text entered below is sent to the loopback service. Do not use cloud models. No model is bundled.'),TextField(decoration:const InputDecoration(labelText:'Installed model name'),onChanged:(v)=>model=v),TextField(controller:text,minLines:3,maxLines:8,decoration:const InputDecoration(labelText:'Notes to organize')),FilledButton(onPressed:busy?null:()=>run(localAI),child:const Text('Organize notes')),if(aiOutput.isNotEmpty)...[SelectableText(aiOutput),TextButton(onPressed:()=>run(()=>s.saveIdea(title:'AI outline',body:aiOutput)),child:const Text('Save as a new idea'))]])
 ]);
 Widget interface()=>ListView(children:[
  panel('Start screen',[DropdownButtonFormField<String>(initialValue:['Dashboard','Advanced tasks','Pomodoro','Focus Mode'].contains(s.hubSettings['startupScreen'])?s.hubSettings['startupScreen'] as String:'All ideas',isExpanded:true,items:[const DropdownMenuItem(value:'All ideas',child:Text('All ideas')),for(final n in ['Dashboard','Advanced tasks','Pomodoro','Focus Mode'])DropdownMenuItem(value:n,child:Text(n))],onChanged:(v)=>s.hubPrefs({'startupScreen':v}))]),
  panel('Reorder navigation',[const Text('Drag rows using their handles.'),SizedBox(height:420,child:ReorderableListView.builder(buildDefaultDragHandles:false,itemCount:orderedNavigation(s).length,itemBuilder:(c,n){final label=orderedNavigation(s)[n];return ListTile(key:ValueKey(label),title:Text(label),trailing:ReorderableDragStartListener(index:n,child:const Icon(Icons.drag_handle)));},onReorder:(a,b){final list=orderedNavigation(s);if(b>a)b--;list.insert(b,list.removeAt(a));s.hubPrefs({'navigationOrder':list});}))]),
  panel('Project icons',[for(final c in s.collections.where((x)=>x.parentId==null&&!x.archived))ListTile(leading:Icon(projectIcons[s.collectionIcon(c.id)]??Icons.folder),title:Text(c.name,maxLines:1,overflow:TextOverflow.ellipsis),trailing:PopupMenuButton<String>(onSelected:(v)=>s.setCollectionIcon(c.id,v),itemBuilder:(_)=>[for(final e in projectIcons.entries)PopupMenuItem(value:e.key,child:Row(children:[Icon(e.value),const SizedBox(width:8),Text(e.key)]))]))]),
  if(DesktopController.supported)panel('Mini window',[SwitchListTile(title:const Text('Always-on-top compact window'),value:mini,onChanged:(v)=>run(()async{await windowManager.setAlwaysOnTop(v);if(v){await windowManager.unmaximize();await windowManager.setSize(const Size(420,560));}if(mounted)setState(()=>mini=v);}))])
 ]);
 Widget profile()=>ListView(children:[
  panel('Local profile',[Text(s.hubSettings['displayName']?.toString()??'No local name'),FilledButton(onPressed:()async{final name=await hubPrompt(context,'Display name');if(name!=null&&name.isNotEmpty)await s.hubPrefs({'displayName':name});},child:const Text('Edit name')),const Text('This profile is stored on this device. No cloud account or public friend search.')]),
  panel('Known collaborators',[FilledButton(onPressed:()async{final name=await hubPrompt(context,'Contact label (local only)');if(name!=null&&name.isNotEmpty)await s.hubPrefs({'contacts':[...hubEntries(s,'contacts'),{'id':const Uuid().v4(),'name':name}]});},child:const Text('Add contact')),for(final (n,c) in hubEntries(s,'contacts').indexed)ListTile(title:Text(c['name'].toString()),trailing:IconButton(onPressed:(){final all=hubEntries(s,'contacts')..removeAt(n);s.hubPrefs({'contacts':all});},icon:const Icon(Icons.close)))])
 ]);
}
