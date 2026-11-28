import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'workspace.dart';
import 'sync_service.dart';
import 'app_lock.dart';
import 'device_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = WorkspaceStore(PreferencesRepository());
  try { await store.load(); }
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
      theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff8976ea))),
      darkTheme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xffa99aff),brightness:Brightness.dark)),
      themeMode:store.dark?ThemeMode.dark:ThemeMode.light,
      builder:(context,child)=>ListenableBuilder(listenable:lock,builder:(context,_)=>Stack(fit:StackFit.expand,children:[
        ExcludeSemantics(excluding:lock.locked||!lock.ready,child:ExcludeFocus(excluding:lock.locked||!lock.ready,child:Offstage(offstage:lock.locked||!lock.ready,child:child??const SizedBox.shrink()))),
        if(lock.locked||!lock.ready)LockScreen(lock:lock)
      ])),
      home:WorkspacePage(store:store,sync:sync,lock:lock));
  });
}

class Glass extends StatelessWidget {
  const Glass({super.key,required this.child,this.padding=const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final dark=Theme.of(context).brightness==Brightness.dark;
    return ClipRRect(borderRadius:BorderRadius.circular(24),child:BackdropFilter(
      filter:ImageFilter.blur(sigmaX:16,sigmaY:16),
      child:Container(padding:padding,decoration:BoxDecoration(
        color:dark?Colors.white.withOpacity(.075):Colors.white.withOpacity(.58),
        borderRadius:BorderRadius.circular(24),
        border:Border.all(color:dark?Colors.white.withOpacity(.13):Colors.white.withOpacity(.85))),
        child:child)));
  }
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
  bool favorites=false;
  String query='';
  final selected=<String>{};
  WorkspaceStore get store=>widget.store;
  void navigate(String? id,{bool fav=false})=>setState((){collectionId=id;favorites=fav;selected.clear();});
  Future<void> copy(Iterable<Idea> ideas,{bool markdown=true}) async {
    final content=store.exportIdeas(ideas,markdown:markdown);
    if(content.isEmpty)return;
    await Clipboard.setData(ClipboardData(text:content));
    if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Copied. Paste into any app.')));
  }
  Future<void> share(List<Idea> items) async {
    if(items.isEmpty)return;
    final action=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('Share ${items.length} idea(s)'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Only the selected content will be copied. Nothing is sent automatically.'),
        const SizedBox(height:12),
        SelectableText(store.exportIdeas(items)),
        const SizedBox(height:16),
        for(final label in ['ChatGPT','Claude','Other AI','Plain text'])
          ListTile(leading:const Icon(Icons.copy),title:Text('Copy for $label'),onTap:()=>Navigator.pop(ctx,label))
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel'))]));
    if(action!=null && mounted) await copy(items,markdown:action!='Plain text');
  }
  Future<void> newCollection({String? parent}) async {
    final result=await showDialog<String>(context:context,builder:(ctx)=>_NameDialog(title:parent==null?'New project':'New folder'));
    if(result!=null) await store.addCollection(result,parentId:parent);
  }
  Future<void> edit([Idea? idea]) async {
    final result=await showDialog<_IdeaDraft>(context:context,builder:(ctx)=>_Editor(
      idea:idea,collections:store.collections,initialCollection:collectionId,store:store));
    if(result!=null)await store.saveIdea(id:idea?.id,title:result.title,body:result.body,
      collectionId:result.collectionId,status:result.status,favorite:idea?.favorite??false);
  }
  Future<void> remove(Idea idea) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Delete idea?'),
      content:Text('"${idea.title}" will be permanently deleted in this prototype.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(ok==true && mounted){setState(()=>selected.remove(idea.id));await store.remove(idea.id);}
  }
  Widget navigation(bool mobile) {
    void go(String? id,{bool fav=false}) {navigate(id,fav:fav);if(mobile)Navigator.pop(context);}
    return ListView(padding:const EdgeInsets.all(8),children:[
      const ListTile(leading:Icon(Icons.auto_awesome),title:Text('Tworivo',style:TextStyle(fontWeight:FontWeight.bold,fontSize:24)),subtitle:Text('Your creative space')),
      const SizedBox(height:12),
      ListTile(selected:collectionId==null&&!favorites,leading:const Icon(Icons.lightbulb_outline),title:const Text('All ideas'),onTap:()=>go(null)),
      ListTile(selected:favorites,leading:const Icon(Icons.star_outline),title:const Text('Favorites'),onTap:()=>go(null,fav:true)),
      const Divider(),
      ListTile(title:const Text('Projects'),trailing:IconButton(tooltip:'New project',onPressed:()=>newCollection(),icon:const Icon(Icons.add))),
      for(final project in store.collections.where((c)=>c.parentId==null)) ...[
        ListTile(selected:collectionId==project.id&&!favorites,leading:const Icon(Icons.folder_special_outlined),title:Text(project.name),
          trailing:IconButton(tooltip:'New folder',onPressed:()=>newCollection(parent:project.id),icon:const Icon(Icons.create_new_folder_outlined)),
          onTap:()=>go(project.id)),
        for(final folder in store.collections.where((c)=>c.parentId==project.id))
          ListTile(contentPadding:const EdgeInsets.only(left:30,right:8),selected:collectionId==folder.id&&!favorites,
            leading:const Icon(Icons.folder_outlined),title:Text(folder.name),onTap:()=>go(folder.id))
      ],
      const Divider(),
      SwitchListTile(title:const Text('Dark theme'),value:store.dark,onChanged:store.setTheme),
      ListenableBuilder(listenable:widget.sync,builder:(context,_)=>ListTile(leading:const Icon(Icons.devices),title:const Text('Devices & security'),subtitle:Text(widget.sync.status),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>DeviceSettings(sync:widget.sync,lock:widget.lock))))
    ]);
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable:store,builder:(context,_) {
    final visible=store.filter(collectionId:collectionId,favorites:favorites,query:query);
    final chosen=visible.where((i)=>selected.contains(i.id)).toList();
    final dark=store.dark;
    return LayoutBuilder(builder:(context,limits){
      final mobile=limits.maxWidth<760;
      return Scaffold(backgroundColor:Colors.transparent,drawer:mobile?Drawer(child:navigation(true)):null,
        body:Container(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
          colors:dark?[const Color(0xff13182e),const Color(0xff292044),const Color(0xff151d33)]:[const Color(0xffe9e7ff),const Color(0xfff8edfa),const Color(0xffe2f1ff)])),
          child:SafeArea(child:Padding(padding:EdgeInsets.all(mobile?10:20),child:Row(children:[
            if(!mobile)...[SizedBox(width:260,child:Glass(padding:const EdgeInsets.all(8),child:navigation(false))),const SizedBox(width:16)],
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Glass(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                Row(children:[
                  if(mobile)Builder(builder:(ctx)=>IconButton(onPressed:()=>Scaffold.of(ctx).openDrawer(),icon:const Icon(Icons.menu))),
                  Expanded(child:Text(favorites?'Favorites':collectionId==null?'All ideas':store.collectionName(collectionId),
                    maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.headlineSmall)),
                  FilledButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(mobile?'New':'New idea'))
                ]),
                const SizedBox(height:12),
                TextField(onChanged:(v)=>setState((){query=v;selected.clear();}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search ideas',border:OutlineInputBorder())),
                const SizedBox(height:8),
                Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
                  TextButton(onPressed:visible.isEmpty?null:()=>setState((){if(chosen.length==visible.length){selected.clear();}else{selected.addAll(visible.map((i)=>i.id));}}),child:Text(chosen.length==visible.length&&visible.isNotEmpty?'Clear selection':'Select visible')),
                  OutlinedButton.icon(onPressed:visible.isEmpty?null:()=>share(chosen.isEmpty?visible:chosen),icon:const Icon(Icons.ios_share),label:Text(chosen.isEmpty?'Share visible':'Share ${chosen.length}')),
                  TextButton(onPressed:store.ideas.isEmpty?null:()=>copy(store.ideas),child:const Text('Copy all'))
                ])
              ])),
              if(store.saveError!=null)MaterialBanner(content:Text(store.saveError!),actions:[TextButton(onPressed:store.persist,child:const Text('Retry'))]),
              const SizedBox(height:12),
              Expanded(child:visible.isEmpty?const Center(child:Text('A little space for your next big idea.')):ListView.separated(
                itemCount:visible.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(ctx,index){
                  final idea=visible[index];
                  return Glass(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Row(children:[
                      Checkbox(value:selected.contains(idea.id),onChanged:(v)=>setState((){if(v==true){selected.add(idea.id);}else{selected.remove(idea.id);}})),
                      Expanded(child:InkWell(onTap:()=>edit(idea),child:Text(idea.title,style:Theme.of(context).textTheme.titleLarge))),
                      IconButton(tooltip:'Favorite',onPressed:()=>store.toggleFavorite(idea),icon:Icon(idea.favorite?Icons.star:Icons.star_border)),
                      PopupMenuButton<String>(onSelected:(v){if(v=='edit'){edit(idea);}else if(v=='copy'){copy([idea]);}else if(v=='share'){share([idea]);}else if(v=='delete'){remove(idea);}},itemBuilder:(_)=>[
                        const PopupMenuItem(value:'edit',child:Text('Edit')),const PopupMenuItem(value:'copy',child:Text('Copy')),
                        const PopupMenuItem(value:'share',child:Text('Share')),const PopupMenuItem(value:'delete',child:Text('Delete'))
                      ])
                    ]),
                    Padding(padding:const EdgeInsets.only(left:12),child:Text(idea.body,maxLines:4,overflow:TextOverflow.ellipsis)),
                    const SizedBox(height:8),
                    Padding(padding:const EdgeInsets.only(left:12),child:Text('${store.collectionName(idea.collectionId)}  ·  ${idea.status.name}',style:Theme.of(context).textTheme.bodySmall))
                  ]));
                })),
              Padding(padding:const EdgeInsets.all(6),child:Text('${visible.length} ideas · Local workspace · v0.2.0',style:Theme.of(context).textTheme.bodySmall))
            ]))
          ])))));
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
class _IdeaDraft {
  const _IdeaDraft(this.title,this.body,this.collectionId,this.status);
  final String title,body;final String? collectionId;final IdeaStatus status;
}
class _Editor extends StatefulWidget{
  const _Editor({required this.idea,required this.collections,required this.initialCollection,required this.store});
  final Idea? idea;final List<Collection> collections;final String? initialCollection;final WorkspaceStore store;
  @override State<_Editor> createState()=>_EditorState();
}
class _EditorState extends State<_Editor>{
  late final TextEditingController title,body;
  late String collection;
  late IdeaStatus status;
  @override void initState(){super.initState();title=TextEditingController(text:widget.idea?.title);body=TextEditingController(text:widget.idea?.body);
    collection=(widget.idea!=null?widget.idea!.collectionId:widget.initialCollection)??'';status=widget.idea?.status??IdeaStatus.idea;}
  @override void dispose(){title.dispose();body.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.idea==null?'New idea':'Edit idea'),
    content:SizedBox(width:560,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:title,autofocus:true,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Title')),
      TextField(controller:body,minLines:4,maxLines:10,decoration:const InputDecoration(labelText:'Your idea')),
      const SizedBox(height:12),
      DropdownButtonFormField<String>(value:collection,isExpanded:true,decoration:const InputDecoration(labelText:'Project / folder'),items:[
        const DropdownMenuItem(value:'',child:Text('Inbox')),
        for(final c in widget.collections)DropdownMenuItem(value:c.id,child:Text(widget.store.collectionName(c.id),overflow:TextOverflow.ellipsis))
      ],onChanged:(v)=>setState(()=>collection=v??'')),
      DropdownButtonFormField<IdeaStatus>(value:status,decoration:const InputDecoration(labelText:'Status'),items:[
        for(final s in IdeaStatus.values)DropdownMenuItem(value:s,child:Text(s.name))
      ],onChanged:(v)=>setState(()=>status=v??IdeaStatus.idea))
    ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:title.text.trim().isEmpty?null:()=>Navigator.pop(context,_IdeaDraft(title.text.trim(),body.text,collection.isEmpty?null:collection,status)),child:const Text('Save'))]);
}
