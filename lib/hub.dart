import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:http/http.dart' as http;
import 'appearance.dart';
import 'workspace.dart';
import 'file_tools.dart';

const widgetNames=['Overview','Upcoming','Pinned','Recent','Project progress','Status breakdown'];
const starterTemplates=[{'name':'Game development','body':'## Concept\n\n## Gameplay\n\n## Art\n\n## Milestones\n- [ ] Prototype\n- [ ] Test'},{'name':'Software project','body':'## Goal\n\n## Features\n\n## Requirements\n\n## Tasks\n- [ ] Plan\n- [ ] Build\n- [ ] Test'},{'name':'Website','body':'## Audience\n\n## Pages\n\n## Design\n\n## Launch checklist\n- [ ] Content\n- [ ] Test'}];
const starterThemes=[{'name':'Midnight blue','appearance':{'themeChoice':'dark','background':'ocean','accent':0xff62a9ff,'panelStyle':'glass'}},{'name':'Paper','appearance':{'themeChoice':'light','background':'mono','accent':0xff886c51,'panelStyle':'solid','cornerRadius':8}},{'name':'Violet','appearance':{'themeChoice':'dark','background':'aurora','accent':0xffa88bff,'panelStyle':'glass'}}];
List<Map<String,dynamic>> hubEntries(WorkspaceStore s,String key)=>(s.hubSettings[key] as List? ?? []).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();
Future<String?> hubPrompt(BuildContext context,String title,{String initial='',int lines=1})async{
 final controller=TextEditingController(text:initial);
 try{return await showWorkspaceDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text(title),content:SizedBox(width:460,child:TextField(controller:controller,minLines:lines,maxLines:lines==1?1:12,autofocus:true)),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,controller.text.trim()),child:const Text('Save'))]));}finally{controller.dispose();}
}
class HubPage extends StatefulWidget{
 const HubPage({super.key,required this.store,required this.mode,required this.edit});
 final WorkspaceStore store;final String mode;final void Function(Idea) edit;
 @override State<HubPage> createState()=>_HubPageState();
}
class _HubPageState extends State<HubPage>{
 WorkspaceStore get s=>widget.store;
 String? left,right,activeSpace,focusId;
 List<Map<String,dynamic>> onlineThemes=[],onlineTemplates=[];bool catalogLoading=false;String? catalogError;
 List<String> get widgets=>(s.hubSettings['widgets'] as List? ?? []).whereType<String>().where(widgetNames.contains).toList();
 Future<void> run(Future<void> Function() fn)async{try{await fn();}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to complete operation. Check file or network.')));}}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:s,builder:(context,_){
  return Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:Text(widget.mode)),body:Padding(padding:const EdgeInsets.all(16),child:switch(widget.mode){
   'Dashboard'=>dashboard(),'Statistics'=>statistics(),'Timeline'=>timeline(),'Split View'=>split(),'Focus Mode'=>focus(),'Theme & Template Store'=>market(),'Workspaces'=>spaces(),_=>const SizedBox.shrink()
  }));
 });
 Widget card(String title,Widget child)=>GlassCard(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:10),child])));
 Widget ideaTile(Idea i)=>ListTile(title:Text(i.title),subtitle:Text(i.status.name),onTap:()=>widget.edit(i));
 Widget dashboard()=>ListView(children:[
  card('Dashboard widgets',Wrap(spacing:8,runSpacing:6,children:[for(final name in widgetNames)FilterChip(label:Text(name),selected:widgets.contains(name),onSelected:(v)=>s.hubPrefs({'widgets':v?[...widgets,name]:widgets.where((x)=>x!=name).toList()}))])),
  for(final (index,name) in widgets.indexed)card(name,Column(children:[
   Row(mainAxisAlignment:MainAxisAlignment.end,children:[IconButton(tooltip:'Move up',onPressed:index==0?null:(){final list=widgets;list.insert(index-1,list.removeAt(index));s.hubPrefs({'widgets':list});},icon:const Icon(Icons.arrow_upward)),IconButton(tooltip:'Move down',onPressed:index==widgets.length-1?null:(){final list=widgets;list.insert(index+1,list.removeAt(index));s.hubPrefs({'widgets':list});},icon:const Icon(Icons.arrow_downward))]),
   if(name=='Overview')Text('${s.visibleIdeas.length} ideas · ${s.collections.where((c)=>c.parentId==null&&!c.archived).length} projects')
   else if(name=='Upcoming')...s.visibleIdeas.where((i)=>i.due!=null&&i.status!=IdeaStatus.done).take(8).map(ideaTile)
   else if(name=='Pinned')...s.visibleIdeas.where((i)=>i.pinned).take(8).map(ideaTile)
   else if(name=='Recent')...s.filter().take(8).map(ideaTile)
   else if(name=='Project progress')...projectRows()
   else ...statusRows()
  ]))
 ]);
 List<Widget> statusRows()=>[for(final st in IdeaStatus.values)Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${st.name}: ${s.visibleIdeas.where((i)=>i.status==st).length}'),LinearProgressIndicator(value:s.visibleIdeas.isEmpty?0:s.visibleIdeas.where((i)=>i.status==st).length/s.visibleIdeas.length)]))];
 List<Widget> projectRows()=>[for(final c in s.collections.where((c)=>c.parentId==null&&!c.archived))Builder(builder:(context){final items=s.filter(collectionId:c.id);final done=items.where((i)=>i.status==IdeaStatus.done).length;return ListTile(title:Text(c.name),subtitle:LinearProgressIndicator(value:items.isEmpty?0:done/items.length),trailing:Text('$done/${items.length}'));})];
 Widget statistics()=>ListView(children:[card('Current workspace status',Column(children:statusRows())),card('Project completion',Column(children:projectRows())),const Padding(padding:EdgeInsets.all(12),child:Text('Statistics describe current idea status, not time tracking.'))]);
 Widget timeline(){final list=s.visibleIdeas.toList()..sort((a,b)=>b.updatedAt.compareTo(a.updatedAt));return ListView(children:[for(final i in list)GlassCard(child:ListTile(title:Text(i.title),subtitle:Text('Last edit: ${i.updatedAt.toLocal().toString().substring(0,16)} · ${i.history.length} prior versions'),onTap:()=>widget.edit(i))),if(list.isEmpty)const Center(child:Text('No ideas yet'))]);}
 Widget splitPane(bool first){final id=first?left:right;final valid=s.collections.any((x)=>x.id==id&&!s.isArchived(x.id))?id:null;return Expanded(child:GlassPanel(child:Column(children:[DropdownButtonFormField<String>(key:ValueKey('${first?1:2}:$valid'),initialValue:valid??'',isExpanded:true,items:[const DropdownMenuItem(value:'',child:Text('All ideas')),for(final c in s.collections.where((x)=>!s.isArchived(x.id)))DropdownMenuItem(value:c.id,child:Text(c.name,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState((){if(first){left=v==''?null:v;}else{right=v==''?null:v;}})),Expanded(child:ListView(children:s.filter(collectionId:valid).map(ideaTile).toList()))])));}
 Widget split()=>LayoutBuilder(builder:(c,b)=>b.maxWidth<700?Column(children:[splitPane(true),const SizedBox(height:8),splitPane(false)]):Row(children:[splitPane(true),const SizedBox(width:10),splitPane(false)]));
 Widget focus(){final i=s.visibleIdeas.where((x)=>x.id==focusId).firstOrNull;return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:GlassPanel(child:ListView(children:[if(i==null)...[Text('Focus on one idea',style:Theme.of(context).textTheme.headlineSmall),for(final x in s.filter().where((x)=>x.status!=IdeaStatus.done))ListTile(title:Text(x.title),onTap:()=>setState(()=>focusId=x.id))]else...[TextButton(onPressed:()=>setState(()=>focusId=null),child:const Text('Choose another idea')),Text(i.title,style:Theme.of(context).textTheme.headlineLarge),const SizedBox(height:20),SelectableText(i.body),FilledButton(onPressed:()=>widget.edit(i),child:const Text('Edit'))]]))));}
 Future<void> importItem()async{final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);if(result==null)return;final bytes=result.files.single.bytes;if(bytes==null||bytes.length>64000)throw const FormatException('File too large');final data=Map<String,dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map);if(data['name'] is! String)throw const FormatException('Missing name');if(data['format']=='tworivo-template-v1'&&data['body'] is String){await s.hubPrefs({'templates':[...hubEntries(s,'templates'),{'name':data['name'],'body':data['body']}]});}else if(data['format']=='tworivo-theme-v1'&&data['appearance'] is Map){await s.hubPrefs({'themes':[...hubEntries(s,'themes'),{'name':data['name'],'appearance':data['appearance']}]});}else{throw const FormatException('Invalid item');}}
 Future<void> createTemplate()async{final name=await hubPrompt(context,'Template name');if(name==null||name.isEmpty||!mounted)return;final body=await hubPrompt(context,'Template content',lines:7);if(body==null)return;await s.hubPrefs({'templates':[...hubEntries(s,'templates'),{'name':name,'body':body}]});}
 Future<void> saveTheme()async{final name=await hubPrompt(context,'Theme name');if(name==null||name.isEmpty)return;await s.hubPrefs({'themes':[...hubEntries(s,'themes'),{'name':name,'appearance':s.appearanceSettings}]});}
 Future<void> useTemplate(Map<String,dynamic> item)async{final name=await hubPrompt(context,'New project name',initial:item['name'] as String);if(name==null||name.isEmpty)return;await s.createProjectFromTemplate(name,item['body'] as String);}
 Future<void> exportItem(Map<String,dynamic> item,bool theme)=>FileTools.save(theme?'tworivo-theme.json':'tworivo-template.json',jsonEncode({'format':theme?'tworivo-theme-v1':'tworivo-template-v1',...item}));
 Future<void> refreshCatalog()async{
  if(catalogLoading)return;setState(()=>catalogLoading=true);
  try{
   final r=await http.get(Uri.parse('https://raw.githubusercontent.com/kkdslou/Tworivo/main/site/catalog.json')).timeout(const Duration(seconds:12));
   if(r.statusCode!=200||r.bodyBytes.length>128000)throw const FormatException('Catalog unavailable');
   final j=jsonDecode(r.body) as Map;if(j['format']!='tworivo-catalog-v1')throw const FormatException('Invalid catalog');
   final themes=(j['themes'] as List).whereType<Map>().where((x)=>x['name'] is String&&x['appearance'] is Map).take(50).map((x)=>{'name':x['name'],'appearance':x['appearance']}).toList();
   final templates=(j['templates'] as List).whereType<Map>().where((x)=>x['name'] is String&&x['body'] is String).take(50).map((x)=>{'name':x['name'],'body':x['body']}).toList();
   if(mounted)setState((){onlineThemes=themes;onlineTemplates=templates;catalogError=null;});
  }catch(_){if(mounted)setState(()=>catalogError='Catalog could not be loaded. Local items remain available.');}finally{if(mounted)setState(()=>catalogLoading=false);}
 }
 Widget market()=>ListView(children:[
  const Text('Free starter catalog, curated community items and local user creations. Share JSON files with known collaborators.'),
  OutlinedButton.icon(onPressed:catalogLoading?null:refreshCatalog,icon:const Icon(Icons.cloud_download_outlined),label:Text(catalogLoading?'Loading catalog…':'Load official community catalog')),
  if(catalogError!=null)Text(catalogError!),
  Wrap(spacing:8,runSpacing:8,children:[FilledButton(onPressed:()=>run(createTemplate),child:const Text('Create template')),OutlinedButton(onPressed:()=>run(saveTheme),child:const Text('Save current theme')),OutlinedButton(onPressed:()=>run(importItem),child:const Text('Import shared item'))]),
  card('Themes',Column(children:[for(final item in [...starterThemes,...onlineThemes,...hubEntries(s,'themes')])ListTile(leading:const Icon(Icons.palette_outlined),title:Text(item['name'] as String),onTap:()=>s.customize(Map<String,dynamic>.from(item['appearance'] as Map)),trailing:IconButton(tooltip:'Export theme',onPressed:()=>run(()=>exportItem(item,true)),icon:const Icon(Icons.download)))])),
  card('Project templates',Column(children:[for(final item in [...starterTemplates,...onlineTemplates,...hubEntries(s,'templates')])ListTile(leading:const Icon(Icons.dashboard_customize),title:Text(item['name'] as String),onTap:()=>run(()=>useTemplate(item)),trailing:IconButton(tooltip:'Export template',onPressed:()=>run(()=>exportItem(item,false)),icon:const Icon(Icons.download)))]))
 ]);
 Future<void> addSpace()async{final name=await hubPrompt(context,'Workspace name');if(name==null||name.isEmpty)return;final id=const Uuid().v4();await s.hubPrefs({'spaces':[...hubEntries(s,'spaces'),{'id':id,'name':name,'notes':<dynamic>[]}]});if(mounted)setState(()=>activeSpace=id);}
 Future<void> spaceNote(Map<String,dynamic> space,[Map<String,dynamic>? old])async{final text=await hubPrompt(context,'Workspace note',initial:old?['body'] as String? ?? '',lines:7);if(text==null||text.isEmpty)return;final all=hubEntries(s,'spaces');final index=all.indexWhere((x)=>x['id']==space['id']);if(index<0)return;final notes=(all[index]['notes'] as List).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();notes.removeWhere((x)=>x['id']==old?['id']);notes.add({'id':old?['id']??const Uuid().v4(),'body':text});all[index]['notes']=notes;await s.hubPrefs({'spaces':all});}
 Widget spaces(){final all=hubEntries(s,'spaces');final selected=all.where((x)=>x['id']==activeSpace).firstOrNull;return ListView(children:[const Text('Separate local note spaces; personal device sync does not include their contents.'),FilledButton(onPressed:()=>run(addSpace),child:const Text('New workspace')),for(final space in all)ListTile(selected:space['id']==activeSpace,title:Text(space['name'] as String),onTap:()=>setState(()=>activeSpace=space['id'] as String)),if(selected!=null)card(selected['name'] as String,Column(children:[FilledButton(onPressed:()=>run(()=>spaceNote(selected)),child:const Text('New note')),for(final note in (selected['notes'] as List).whereType<Map>())ListTile(title:Text(note['body'] as String,maxLines:3,overflow:TextOverflow.ellipsis),onTap:()=>run(()=>spaceNote(selected,Map<String,dynamic>.from(note))))]))]);}
}
Future<void> customFields(BuildContext context,WorkspaceStore store,Idea idea)async{
 final fields=Map<String,dynamic>.from(idea.extra['fields'] as Map? ?? {});
 final key=await hubPrompt(context,'Field name');if(key==null||key.isEmpty||!context.mounted)return;
 final value=await hubPrompt(context,'Field value',initial:fields[key]?.toString()??'');if(value==null)return;
 if(value.isEmpty){fields.remove(key);}else{fields[key]=value;}
 await store.patchIdea(idea.id,{'fields':fields});
}
