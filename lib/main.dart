import 'dart:convert';
import 'vault.dart';
import 'file_tools.dart';
import 'editor_page.dart';
import 'appearance.dart';
import 'desktop.dart';
import 'creative.dart';
import 'system_tools.dart';
import 'hub.dart';
import 'shared_projects.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'workspace.dart';
import 'sync_service.dart';
import 'app_lock.dart';
import 'device_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  late final WorkspaceStore store;
  try { store=WorkspaceStore(await EncryptedSqliteRepository.create()); await store.load(); }
  catch (_) {
    runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('Workspace could not be loaded. Existing data was not overwritten. Restart the app to retry.')))));
    return;
  }
  final sync=DeviceSync(store);
  final lock=AppLock();
  await lock.start();
  await sync.start();
  runApp(TworivoApp(store:store,sync:sync,lock:lock));
}

class TworivoApp extends StatelessWidget {
  const TworivoApp({super.key,required this.store,required this.sync,required this.lock});
  final WorkspaceStore store;
  final DeviceSync sync;
  final AppLock lock;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable:store,builder:(context,_) {
    return MaterialApp(title:'Tworivo',debugShowCheckedModeBanner:false,
      theme:workspaceTheme(store,Brightness.light),
      darkTheme:workspaceTheme(store,Brightness.dark),
      themeMode:themeModeFor(store),themeAnimationDuration:store.reducedMotion?Duration.zero:const Duration(milliseconds:180),
      builder:(context,child)=>ListenableBuilder(listenable:lock,builder:(context,_){
        final mq=MediaQuery.of(context);
        return MediaQuery(data:mq.copyWith(textScaler:TextScaler.linear((mq.textScaler.scale(1)*store.textScale).clamp(.85,2.5).toDouble()),disableAnimations:mq.disableAnimations||store.reducedMotion),child:AppearanceScope(store:store,child:WorkspaceBackground(store:store,allowImage:!lock.locked&&lock.ready,child:Stack(fit:StackFit.expand,children:[
        ExcludeSemantics(excluding:lock.locked||!lock.ready,child:ExcludeFocus(excluding:lock.locked||!lock.ready,child:Offstage(offstage:lock.locked||!lock.ready,child:child??const SizedBox.shrink()))),
        if(lock.locked||!lock.ready)LockScreen(lock:lock)
      ]))));}),
      home:WorkspacePage(store:store,sync:sync,lock:lock));
  });
}

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key,required this.store,required this.sync,required this.lock});
  final WorkspaceStore store;
  final DeviceSync sync;
  final AppLock lock;
  @override
  State<WorkspacePage> createState()=>_WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  String? collectionId;
  bool favorites=false, inTrash=false;
  DesktopController? desktop;
  late final SystemTools system;
  void openTool(Widget page,bool mobile){if(mobile)Navigator.pop(context);Navigator.of(context).push(MaterialPageRoute(builder:(_)=>page));}
  static const hubs={'Dashboard':Icons.dashboard_outlined,'Focus Mode':Icons.center_focus_strong,'Split View':Icons.vertical_split_outlined,'Statistics':Icons.bar_chart,'Timeline':Icons.timeline,'Theme & Template Store':Icons.storefront_outlined,'Workspaces':Icons.workspaces};
  void openHub(String mode,[bool mobile=false])=>openTool(HubPage(store:store,mode:mode,edit:(i)=>edit(i)),mobile);
  Future<void> palette()async{
    if(widget.lock.locked||ModalRoute.of(context)?.isCurrent!=true)return;
    String query='';
    final commands=['New idea','Appearance','System settings','Shared projects',...hubs.keys,'Kanban','Calendar','Mind Map','Canvas','Progress','Archive','Quick notes'];
    final result=await showWorkspaceDialog<String>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setLocal)=>AlertDialog(title:const Text('Command palette'),content:SizedBox(width:420,height:360,child:Column(children:[TextField(autofocus:true,decoration:const InputDecoration(hintText:'Search commands',prefixIcon:Icon(Icons.search)),onChanged:(v)=>setLocal(()=>query=v)),Expanded(child:ListView(children:[for(final cmd in commands.where((x)=>x.toLowerCase().contains(query.toLowerCase())))ListTile(title:Text(cmd),onTap:()=>Navigator.pop(c,cmd))]))])))));
    if(!mounted||result==null||widget.lock.locked)return;
    if(result=='New idea'){await edit();}else if(result=='Appearance'){openTool(AppearancePage(store:store),false);}else if(result=='System settings'){openTool(SystemPage(tools:system),false);}else if(result=='Shared projects'){openTool(SharedProjectsPage(store:store),false);}else if(result=='Quick notes'){openTool(QuickNotes(store:store),false);}else if(hubs.containsKey(result)){openHub(result);}else{openTool(CreativePage(store:store,mode:result,edit:(i)=>edit(i),project:collectionId),false);}
  }
  @override void initState(){super.initState();system=SystemTools(store,widget.lock);system.start();desktop=DesktopController(store,widget.lock,widget.sync,(){if(mounted&&!widget.lock.locked&&ModalRoute.of(context)?.isCurrent==true)edit();});desktop!.start();}
  @override void dispose(){desktop?.dispose();system.dispose();super.dispose();}
  String query='';
  final selected=<String>{};
  WorkspaceStore get store=>widget.store;
  void navigate(String? id,{bool fav=false})=>setState((){collectionId=id;favorites=fav;inTrash=false;selected.clear();});
  Future<void> copy(Iterable<Idea> ideas,{bool markdown=true}) async {
    final content=store.exportIdeas(ideas,markdown:markdown);
    if(content.isEmpty)return;
    await Clipboard.setData(ClipboardData(text:content));
    if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Copied. Paste into any app.')));
  }
  Future<void> action(Future<void> Function() fn)async{try{await fn();}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Operation failed. Check file, permissions or connection.')));}}
  Future<void> share(List<Idea> items) async {
    if(items.isEmpty)return;
    final action=await showWorkspaceDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('Share ${items.length} idea(s)'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Only the selected content will be copied. Nothing is sent automatically.'),
        const SizedBox(height:12),
        SelectableText(store.exportIdeas(items)),
        const SizedBox(height:16),
        for(final label in ['ChatGPT','Claude','Gemini','Other AI','Plain text','Export TXT','Export MD','Export JSON','System share'])
          ListTile(leading:const Icon(Icons.copy),title:Text(label.startsWith('Export')||label=='System share'?label:label=='Plain text'?'Copy plain text':'Copy for $label'),onTap:()=>Navigator.pop(ctx,label))
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel'))]));
    if(action==null||!mounted||widget.lock.locked)return;
    if(action.startsWith('Export ')){await this.action(()=>FileTools.export(store,items,action.split(' ').last.toLowerCase()));}
    else if(action=='System share'){await this.action(()=>FileTools.nativeShare(store.exportIdeas(items),context));}
    else if(['ChatGPT','Claude','Gemini'].contains(action)){await this.action(()=>FileTools.ai(action,store.exportIdeas(items)));if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Copied. Paste into your AI chat.')));}
    else {await copy(items,markdown:action!='Plain text');}
  }
  Future<void> newCollection({String? parent}) async {
    final result=await showWorkspaceDialog<String>(context:context,builder:(ctx)=>_NameDialog(title:parent==null?'New project':'New folder'));
    if(result!=null) await store.addCollection(result,parentId:parent);
  }
  Future<void> edit([Idea? idea]) async {
    final result=await showWorkspaceDialog<IdeaDraft>(context:context,builder:(ctx)=>IdeaEditor(idea:idea,initialCollection:collectionId,store:store));
    if(result!=null && !widget.lock.locked)await store.saveIdea(id:idea?.id,title:result.title,body:result.body,
      collectionId:result.collectionId,status:result.status,favorite:idea?.favorite??false,tags:result.tags,image:result.image,clearImage:result.image==null);
  }
  Future<void> remove(Idea idea) async {
    final ok=await showWorkspaceDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete idea?'),
      content:Text('"${idea.title}" will be moved to the trash.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Move to trash'))]));
    if(ok==true && mounted){setState(()=>selected.remove(idea.id));await store.remove(idea.id);}
  }
  Widget navigation(bool mobile) {
    void go(String? id,{bool fav=false}) {navigate(id,fav:fav);if(mobile)Navigator.pop(context);}
    return ListView(padding:const EdgeInsets.all(8),children:[
      const ListTile(leading:Icon(Icons.auto_awesome),title:Text('Tworivo',style:TextStyle(fontWeight:FontWeight.bold,fontSize:24)),subtitle:Text('Your creative space')),
      const SizedBox(height:12),
      ListTile(selected:collectionId==null&&!favorites&&!inTrash,leading:const Icon(Icons.lightbulb_outline),title:Text(tr(store,'All ideas')),onTap:()=>go(null)),
      ListTile(selected:favorites,leading:const Icon(Icons.star_outline),title:Text(tr(store,'Favorites')),onTap:()=>go(null,fav:true)),
      ListTile(selected:inTrash,leading:const Icon(Icons.delete_outline),title:Text(tr(store,'Trash')),onTap:(){setState((){inTrash=true;favorites=false;collectionId=null;selected.clear();});if(mobile)Navigator.pop(context);}),
      const Divider(),
      ListTile(title:Text(tr(store,'Projects')),trailing:IconButton(tooltip:'New project',onPressed:()=>newCollection(),icon:const Icon(Icons.add))),
      for(final project in store.collections.where((c)=>c.parentId==null&&!c.archived)) ...[
        ListTile(selected:collectionId==project.id&&!favorites,leading:const Icon(Icons.folder_special_outlined),title:Text(project.name),
          trailing:IconButton(tooltip:'New folder',onPressed:()=>newCollection(parent:project.id),icon:const Icon(Icons.create_new_folder_outlined)),
          onTap:()=>go(project.id)),
        for(final folder in store.collections.where((c)=>c.parentId==project.id&&!c.archived))
          ListTile(contentPadding:const EdgeInsets.only(left:30,right:8),selected:collectionId==folder.id&&!favorites,
            leading:const Icon(Icons.folder_outlined),title:Text(folder.name),onTap:()=>go(folder.id))
      ],
      const Divider(),
      ListTile(leading:const Icon(Icons.search),title:const Text('Command palette'),subtitle:const Text('Ctrl + K'),onTap:(){if(mobile)Navigator.pop(context);palette();}),
      for(final entry in hubs.entries)ListTile(leading:Icon(entry.value),title:Text(entry.key),onTap:()=>openHub(entry.key,mobile)),
      ListTile(leading:const Icon(Icons.group_outlined),title:const Text('Shared projects'),onTap:()=>openTool(SharedProjectsPage(store:store),mobile)),
      const Divider(),
      for(final entry in {'Kanban':Icons.view_kanban_outlined,'Calendar':Icons.calendar_month,'Progress':Icons.insights,'Mind Map':Icons.hub_outlined,'Canvas':Icons.draw_outlined,'Archive':Icons.archive_outlined}.entries)
        ListTile(leading:Icon(entry.value),title:Text(tr(store,entry.key)),onTap:()=>openTool(CreativePage(store:store,mode:entry.key,edit:(i)=>edit(i),project:entry.key=='Archive'||entry.key=='Progress'?null:collectionId),mobile)),
      ListTile(leading:const Icon(Icons.sticky_note_2_outlined),title:Text(tr(store,'Quick notes')),onTap:()=>openTool(QuickNotes(store:store),mobile)),
      ListTile(leading:const Icon(Icons.settings_outlined),title:Text(tr(store,'System settings')),onTap:()=>openTool(SystemPage(tools:system),mobile)),
      const Divider(),
      ListTile(leading:const Icon(Icons.palette_outlined),title:Text(tr(store,'Appearance')),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>AppearancePage(store:store)))),
      ListTile(leading:const Icon(Icons.file_download_outlined),title:Text(tr(store,'Import')),onTap:()=>action(()=>FileTools.import(store))),
      ListTile(leading:const Icon(Icons.backup_outlined),title:Text(tr(store,'Backup')),subtitle:const Text('Plaintext JSON — keep private'),onTap:()=>action(()=>FileTools.backup(store))),
      if(DesktopController.supported)SwitchListTile(title:const Text('Close to tray'),value:store.trayEnabled,onChanged:(v)=>store.preferences(tray:v)),
      ListenableBuilder(listenable:widget.sync,builder:(context,_)=>ListTile(leading:const Icon(Icons.devices),title:Text(tr(store,'Devices & security')),subtitle:Text(widget.sync.status),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>DeviceSettings(sync:widget.sync,lock:widget.lock)))))
    ]);
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable:store,builder:(context,_) {
    final visible=inTrash?store.trash.where((i)=>i.title.toLowerCase().contains(query.toLowerCase())).toList():store.filter(collectionId:collectionId,favorites:favorites,query:query);
    final chosen=visible.where((i)=>selected.contains(i.id)).toList();
    return LayoutBuilder(builder:(context,limits){
      final mobile=limits.maxWidth<store.sidebarWidth+500;
      return CallbackShortcuts(bindings:{const SingleActivator(LogicalKeyboardKey.keyK,control:true):()=>palette()},child:Focus(autofocus:true,child:Scaffold(backgroundColor:Colors.transparent,drawer:mobile?Drawer(child:navigation(true)):null,
        body:SafeArea(child:Padding(padding:EdgeInsets.all(mobile?10:20),child:Row(children:[
            if(!mobile)...[SizedBox(width:store.sidebarWidth,child:GlassPanel(padding:const EdgeInsets.all(8),child:navigation(false))),const SizedBox(width:16)],
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                Row(children:[
                  if(mobile)Builder(builder:(ctx)=>IconButton(onPressed:()=>Scaffold.of(ctx).openDrawer(),icon:const Icon(Icons.menu))),
                  Expanded(child:Text(inTrash?tr(store,'Trash'):favorites?tr(store,'Favorites'):collectionId==null?tr(store,'All ideas'):store.collectionName(collectionId),
                    maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.headlineSmall)),
                  if(!inTrash)FilledButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(mobile?'New':tr(store,'New idea')))
                ]),
                const SizedBox(height:12),
                TextField(onChanged:(v)=>setState((){query=v;selected.clear();}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr(store,'Search ideas'),border:null)),
                const SizedBox(height:8),
                if(!inTrash)Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
                  TextButton(onPressed:visible.isEmpty?null:()=>setState((){if(chosen.length==visible.length){selected.clear();}else{selected.addAll(visible.map((i)=>i.id));}}),child:Text(chosen.length==visible.length&&visible.isNotEmpty?'Clear selection':'Select visible')),
                  OutlinedButton.icon(onPressed:visible.isEmpty?null:()=>share(chosen.isEmpty?visible:chosen),icon:const Icon(Icons.ios_share),label:Text(chosen.isEmpty?'Share visible':'Share ${chosen.length}')),
                  TextButton(onPressed:store.visibleIdeas.isEmpty?null:()=>copy(store.visibleIdeas),child:const Text('Copy all'))
                ])
              ])),
              if(store.saveError!=null)MaterialBanner(content:Text(store.saveError!),actions:[TextButton(onPressed:store.persist,child:const Text('Retry'))]),
              const SizedBox(height:12),
              Expanded(child:visible.isEmpty?const Center(child:Text('A little space for your next big idea.')):ListView.separated(
                itemCount:visible.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(ctx,index){
                  final idea=visible[index];
                  if(inTrash)return GlassPanel(child:ListTile(title:Text(idea.title),subtitle:const Text('Deleted idea'),trailing:Wrap(children:[IconButton(tooltip:'Restore',onPressed:()=>store.restore(idea.id),icon:const Icon(Icons.restore_from_trash)),IconButton(tooltip:'Delete permanently',icon:const Icon(Icons.delete_forever),onPressed:()async{final ok=await showWorkspaceDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Delete permanently?'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Delete'))]));if(ok==true)await store.purge(idea.id);})])));
                  return GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Row(children:[
                      Checkbox(value:selected.contains(idea.id),onChanged:(v)=>setState((){if(v==true){selected.add(idea.id);}else{selected.remove(idea.id);}})),
                      Expanded(child:InkWell(onTap:()=>edit(idea),child:Text(idea.title,style:Theme.of(context).textTheme.titleLarge))),
                      IconButton(tooltip:'Pin',onPressed:()=>store.togglePin(idea),icon:Icon(idea.pinned?Icons.push_pin:Icons.push_pin_outlined)),
                      IconButton(tooltip:'Favorite',onPressed:()=>store.toggleFavorite(idea),icon:Icon(idea.favorite?Icons.star:Icons.star_border)),
                      PopupMenuButton<String>(onSelected:(v){if(v=='fields'){customFields(context,store,idea);}else if(v=='details'){editDetails(context,store,idea);}else if(v=='edit'){edit(idea);}else if(v=='copy'){copy([idea]);}else if(v=='share'){share([idea]);}else if(v=='delete'){remove(idea);}},itemBuilder:(_)=>[
                        const PopupMenuItem(value:'fields',child:Text('Custom fields')),const PopupMenuItem(value:'details',child:Text('Deadline, links & attachments')),const PopupMenuItem(value:'edit',child:Text('Edit')),const PopupMenuItem(value:'copy',child:Text('Copy')),
                        const PopupMenuItem(value:'share',child:Text('Share')),const PopupMenuItem(value:'delete',child:Text('Delete'))
                      ])
                    ]),
                    Padding(padding:const EdgeInsets.only(left:12),child:Text(idea.body,maxLines:4,overflow:TextOverflow.ellipsis)),
                    if(idea.due!=null||idea.attachments.isNotEmpty||idea.links.isNotEmpty)Text('${idea.due==null?'':idea.due!.toString().substring(0,16)} · ${idea.attachments.length} files · ${idea.links.length} links',style:Theme.of(context).textTheme.bodySmall),
                    if(idea.extra['fields'] is Map)Wrap(spacing:6,children:[for(final e in (idea.extra['fields'] as Map).entries)Chip(label:Text('${e.key}: ${e.value}'))]),
                    if(idea.tags.isNotEmpty)Wrap(spacing:6,children:[for(final t in idea.tags)Chip(label:Text(t))]),
                    if(idea.image!=null)Image.memory(base64Decode(idea.image!),height:100,errorBuilder:(_,__,___)=>const SizedBox.shrink()),
                    const SizedBox(height:8),
                    Padding(padding:const EdgeInsets.only(left:12),child:Text('${store.collectionName(idea.collectionId)}  ·  ${idea.status.name}',style:Theme.of(context).textTheme.bodySmall))
                  ]));
                })),
              Padding(padding:const EdgeInsets.all(6),child:Text('${visible.length} ideas · Local workspace · v0.16.0',style:Theme.of(context).textTheme.bodySmall))
            ]))
          ]))))));
    });
  });
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title});final String title;
  @override State<_NameDialog> createState()=>_NameDialogState();
}
class _NameDialogState extends State<_NameDialog>{
  final controller=TextEditingController();
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.title),
    content:TextField(controller:controller,autofocus:true,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Name')),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:controller.text.trim().isEmpty?null:()=>Navigator.pop(context,controller.text.trim()),child:const Text('Create'))]);
}
