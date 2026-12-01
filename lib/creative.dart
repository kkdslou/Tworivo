import 'appearance.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'workspace.dart';

Future<void> editDetails(BuildContext context,WorkspaceStore store,Idea idea)async{
  await showWorkspaceDialog<void>(context:context,builder:(_)=>IdeaDetails(store:store,id:idea.id));
}
class IdeaDetails extends StatefulWidget{
 const IdeaDetails({super.key,required this.store,required this.id});
 final WorkspaceStore store;final String id;
 @override State<IdeaDetails> createState()=>_IdeaDetailsState();
}
class _IdeaDetailsState extends State<IdeaDetails>{
 final recorder=AudioRecorder();final player=AudioPlayer();
 String? recordingPath;Timer? limit;bool recording=false,busy=false;
 Idea? get idea=>widget.store.ideas.where((i)=>i.id==widget.id).firstOrNull;
 Future<void> run(Future<void> Function() f)async{
  if(busy)return;setState(()=>busy=true);try{await f();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Operation failed: ${e is FormatException?e.message:'check permissions or file size'}')));}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> append(String name,List<int> bytes,{String kind='file'})async{
  final i=idea;if(i==null)return;
  if(bytes.length>160000)throw const FormatException('Attachment limit: 160 KB');
  final existing=i.attachments;
  if(existing.fold<int>(0,(a,x)=>a+(x['data'] as String).length)+base64Encode(bytes).length>240000)throw const FormatException('Combined attachment limit reached');
  await widget.store.patchIdea(i.id,{'attachments':[...existing,{'name':p.basename(name),'kind':kind,'data':base64Encode(bytes)}]});
 }
 Future<void> pick()async{
  final f=await FilePicker.platform.pickFiles();if(f==null)return;
  final x=f.files.single;if(x.size>160000)throw const FormatException('Attachment limit: 160 KB');
  if(x.path==null)throw const FormatException('File unavailable');await append(x.name,await File(x.path!).readAsBytes());
 }
 Future<void> export(Map<String,dynamic> item)async{
  final name=p.basename(item['name'] as String);
  final bytes=base64Decode(item['data'] as String);
  final target=await FilePicker.platform.saveFile(fileName:name,bytes:bytes);
  if(target!=null&&(Platform.isWindows||Platform.isLinux))await File(target).writeAsBytes(bytes,flush:true);
 }
 Future<void> start()async{
  if(!await recorder.hasPermission())throw const FormatException('Microphone permission denied');
  final dir=await getTemporaryDirectory();recordingPath=p.join(dir.path,'tworivo-${DateTime.now().microsecondsSinceEpoch}.m4a');
  await recorder.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:24000,sampleRate:16000,numChannels:1),path:recordingPath!);
  if(!mounted){await recorder.cancel();return;}
  setState(()=>recording=true);
  limit=Timer(const Duration(seconds:25),(){if(mounted)run(stop);});
 }
 Future<void> stop()async{
  limit?.cancel();final path=await recorder.stop();setState(()=>recording=false);
  if(path!=null){final f=File(path);try{await append('Voice note.m4a',await f.readAsBytes(),kind:'voice');}finally{if(await f.exists())await f.delete();}}
 }
 Future<void> play(Map<String,dynamic> item)async{
  await player.play(BytesSource(base64Decode(item['data'] as String),mimeType:'audio/mp4'));
 }
 @override void dispose(){limit?.cancel();unawaited(recorder.dispose());unawaited(player.dispose());final path=recordingPath;if(path!=null){unawaited(File(path).delete().then<void>((_) {},onError:(_){}));}super.dispose();}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.store,builder:(context,_){
  final i=idea;if(i==null)return const AlertDialog(content:Text('Idea unavailable'));
  return AlertDialog(title:Text(i.title),content:SizedBox(width:540,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:const Icon(Icons.event),title:Text(i.due==null?'Set deadline':i.due!.toString().substring(0,16)),trailing:IconButton(onPressed:()=>widget.store.patchIdea(i.id,{'due':null}),icon:const Icon(Icons.clear)),onTap:()async{
    final now=DateTime.now();final d=await showDatePicker(context:context,builder:dialogBackdrop,initialDate:i.due??now,firstDate:DateTime(2000),lastDate:DateTime(2100));if(d==null||!context.mounted)return;
    final t=await showTimePicker(context:context,builder:dialogBackdrop,initialTime:TimeOfDay.fromDateTime(i.due??now));if(t==null)return;
    await widget.store.patchIdea(i.id,{'due':DateTime(d.year,d.month,d.day,t.hour,t.minute).toUtc().toIso8601String()});
   }),
   const Divider(),const Text('Linked ideas'),
   for(final other in widget.store.activeIdeas.where((x)=>x.id!=i.id))
    CheckboxListTile(dense:true,title:Text(other.title),value:i.links.contains(other.id),onChanged:(v)=>widget.store.patchIdea(i.id,{'links':v==true?{...i.links,other.id}.toList():i.links.where((x)=>x!=other.id).toList()})),
   const Divider(),const Text('Attachments and voice notes • encrypted in workspace'),
   Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:busy||recording?null:()=>run(pick),icon:const Icon(Icons.attach_file),label:const Text('Attach file')),
    OutlinedButton.icon(onPressed:busy?null:()=>run(recording?stop:start),icon:Icon(recording?Icons.stop:Icons.mic),label:Text(recording?'Stop recording':'Record (25 sec)'))]),
   for(final item in i.attachments)ListTile(title:Text(item['name'] as String),leading:IconButton(icon:Icon(item['kind']=='voice'?Icons.play_arrow:Icons.save_alt),onPressed:busy?null:()=>run(()=>item['kind']=='voice'?play(item):export(item))),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>widget.store.patchIdea(i.id,{'attachments':i.attachments.where((x)=>x['data']!=item['data']||x['name']!=item['name']).toList()})))
  ]))),actions:[TextButton(onPressed:recording||busy?null:()=>Navigator.pop(context),child:const Text('Done'))]);
 });
}

class CreativePage extends StatefulWidget{
 const CreativePage({super.key,required this.store,required this.mode,required this.edit,this.project});
 final WorkspaceStore store;final String mode;final void Function(Idea) edit;final String? project;
 @override State<CreativePage> createState()=>_CreativePageState();
}
class _CreativePageState extends State<CreativePage>{
 final boardKey=GlobalKey();
 String? selected;DateTime month=DateTime(DateTime.now().year,DateTime.now().month);
 List<Idea> get items=>widget.store.filter(collectionId:widget.project);
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.store,builder:(context,_){
  final s=widget.store;
  return Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:Text(widget.mode)),body:Padding(padding:const EdgeInsets.all(16),child:switch(widget.mode){
   'Kanban'=>kanban(s),'Calendar'=>calendar(s),'Progress'=>progress(s),'Mind Map'=>mind(s),'Canvas'=>canvas(s),'Archive'=>archive(s),_=>const SizedBox.shrink()
  }));
 });
 Widget tile(Idea i)=>GlassCard(child:ListTile(title:Text(i.title),subtitle:Text(i.due==null?i.status.name:i.due!.toString().substring(0,16)),onTap:()=>widget.edit(i),trailing:IconButton(icon:const Icon(Icons.more_horiz),onPressed:()=>editDetails(context,widget.store,i))));
 Widget kanban(WorkspaceStore s)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  for(final status in IdeaStatus.values)SizedBox(width:280,child:DragTarget<Idea>(onAcceptWithDetails:(d)async{try{await s.changeStatus(d.data,status);}catch(_){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Complete task dependencies first.')));}},builder:(c,candidates,rejected)=>Container(margin:const EdgeInsets.all(5),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:panelColor(s,Theme.of(context).colorScheme),borderRadius:BorderRadius.circular(s.cornerRadius),border:Border.all(color:candidates.isEmpty?Colors.transparent:Theme.of(context).colorScheme.primary)),child:Column(children:[
   Text('${status.name} · ${items.where((i)=>i.status==status).length}',style:Theme.of(context).textTheme.titleMedium),const Divider(),
   Expanded(child:ListView(children:[for(final i in items.where((i)=>i.status==status))LongPressDraggable<Idea>(data:i,feedback:Material(child:SizedBox(width:250,child:ListTile(title:Text(i.title)))),child:tile(i))]))
  ]))))
 ]));
 Widget calendar(WorkspaceStore s){
  final count=DateUtils.getDaysInMonth(month.year,month.month),offset=DateTime(month.year,month.month,1).weekday-1;
  final scheduled=items.where((i)=>i.due?.year==month.year&&i.due?.month==month.month).toList();
  final compact=MediaQuery.sizeOf(context).width<720||MediaQuery.textScalerOf(context).scale(1)>1.2;
  return Column(children:[
   Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month-1)),icon:const Icon(Icons.chevron_left)),Text('${month.year} / ${month.month}',style:Theme.of(context).textTheme.titleLarge),IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month+1)),icon:const Icon(Icons.chevron_right))]),
   if(compact)Expanded(child:ListView(children:[for(final i in scheduled)tile(i),if(scheduled.isEmpty)const Center(child:Text('No scheduled ideas this month'))]))else Expanded(child:GridView.builder(gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:7,mainAxisExtent:105),itemCount:offset+count,itemBuilder:(c,n){
    if(n<offset)return const SizedBox.shrink();final day=n-offset+1;final due=scheduled.where((i)=>i.due?.day==day).toList();
    return GlassCard(child:InkWell(onTap:()=>showWorkspaceDialog<void>(context:context,builder:(_)=>AlertDialog(title:Text('${month.year}-${month.month}-$day'),content:SizedBox(width:380,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[if(due.isEmpty)const Text('No scheduled ideas'),for(final i in due)tile(i)]))))),child:Padding(padding:const EdgeInsets.all(6),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$day'),Expanded(child:ListView(children:[for(final i in due.take(3))Text(i.title,maxLines:1,overflow:TextOverflow.ellipsis)])),if(due.isNotEmpty)Text('${due.length} scheduled',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10))]))));
   }))
  ]);
 }
 Widget progress(WorkspaceStore s)=>ListView(children:[for(final project in s.collections.where((c)=>c.parentId==null&&!c.archived))Builder(builder:(c){
  final list=s.filter(collectionId:project.id);final done=list.where((i)=>i.status==IdeaStatus.done).length;
  return GlassCard(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(project.name,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:8),LinearProgressIndicator(value:list.isEmpty?0:done/list.length),Text('$done / ${list.length} completed'),TextButton(onPressed:()=>s.archive(project.id,true),child:const Text('Archive project'))])));
 })]);
 Widget archive(WorkspaceStore s)=>ListView(children:[for(final c in s.collections.where((x)=>x.archived))ListTile(leading:const Icon(Icons.archive_outlined),title:Text(c.name),trailing:TextButton(onPressed:()=>s.archive(c.id,false),child:const Text('Restore'))),for(final i in s.archivedIdeas)tile(i)]);
 Widget mind(WorkspaceStore s){
  final list=items.take(100).toList();if(list.isEmpty)return const Center(child:Text('Create ideas to build a mind map.'));
  final positions=<String,Offset>{for(final (n,i) in list.indexed)i.id:Offset((i.extra['mapX'] as num?)?.toDouble()??(40+(n%5)*200).toDouble(),(i.extra['mapY'] as num?)?.toDouble()??(40+(n~/5)*110).toDouble())};
  return InteractiveViewer(constrained:false,minScale:.2,maxScale:3,boundaryMargin:const EdgeInsets.all(300),child:SizedBox(key:boardKey,width:4000,height:4000,child:Stack(children:[
    CustomPaint(size:const Size(4000,4000),painter:LinkPainter(list,positions,Theme.of(context).colorScheme.primary)),
    for(final i in list)Positioned(left:positions[i.id]!.dx,top:positions[i.id]!.dy,child:Draggable<Idea>(data:i,feedback:Material(child:SizedBox(width:170,child:ListTile(title:Text(i.title)))),childWhenDragging:const SizedBox(width:170,height:64),onDragEnd:(d){
      final box=boardKey.currentContext?.findRenderObject() as RenderBox?;if(box==null)return;
      final local=box.globalToLocal(d.offset);s.patchIdea(i.id,{'mapX':local.dx.clamp(0,3800).toDouble(),'mapY':local.dy.clamp(0,3900).toDouble()});
    },child:SizedBox(width:170,child:GlassCard(child:ListTile(title:Text(i.title,maxLines:2,overflow:TextOverflow.ellipsis),onTap:()=>editDetails(context,s,i))))))
  ])));
 }
 Widget canvas(WorkspaceStore s){
  final i=items.where((x)=>x.id==selected).firstOrNull;
  return Column(children:[DropdownButton<String>(isExpanded:true,value:i?.id,hint:const Text('Choose an idea to draw on',overflow:TextOverflow.ellipsis),items:[for(final x in items)DropdownMenuItem(value:x.id,child:Text(x.title,maxLines:1,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>selected=v)),if(i!=null)Expanded(child:DrawingCanvas(key:ValueKey(i.id),store:s,idea:i))else const Expanded(child:Center(child:Text('Choose an idea')))]);
 }
}
class LinkPainter extends CustomPainter{
 LinkPainter(this.items,this.positions,this.color);final List<Idea> items;final Map<String,Offset> positions;final Color color;
 @override void paint(Canvas canvas,Size size){final p=Paint()..color=color.withValues(alpha:.5)..strokeWidth=2;for(final i in items){for(final id in i.links){if(positions[id]!=null)canvas.drawLine(positions[i.id]!+const Offset(85,30),positions[id]!+const Offset(85,30),p);}}}
 @override bool shouldRepaint(covariant LinkPainter old)=>true;
}
class DrawingCanvas extends StatefulWidget{
 const DrawingCanvas({super.key,required this.store,required this.idea});final WorkspaceStore store;final Idea idea;
 @override State<DrawingCanvas> createState()=>_DrawingCanvasState();
}
class _DrawingCanvasState extends State<DrawingCanvas>{
 late List<List<Offset>> strokes;bool drawing=false;
 @override void initState(){super.initState();strokes=(widget.idea.extra['drawing'] as List? ?? []).map((s)=>(s as List).map((p)=>Offset((p[0] as num).toDouble(),(p[1] as num).toDouble())).toList()).toList();}
 Future<void> save()=>widget.store.patchIdea(widget.idea.id,{'drawing':strokes.map((s)=>s.map((p)=>[p.dx.round(),p.dy.round()]).toList()).toList()});
 @override Widget build(BuildContext context)=>Column(children:[Wrap(children:[TextButton(onPressed:(){if(strokes.isNotEmpty){setState(()=>strokes.removeLast());save();}},child:const Text('Undo')),TextButton(onPressed:()=>save(),child:const Text('Save drawing')),const Text('Pan with scrollbars')]),Expanded(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:SingleChildScrollView(child:GestureDetector(onPanStart:(d){drawing=strokes.length<100;if(drawing)setState(()=>strokes.add([d.localPosition]));},onPanUpdate:(d){if(drawing&&strokes.isNotEmpty&&strokes.last.length<300)setState(()=>strokes.last.add(d.localPosition));},onPanEnd:(_){drawing=false;save();},onPanCancel:(){drawing=false;save();},child:CustomPaint(size:const Size(1800,1200),painter:SketchPainter(strokes,Theme.of(context).colorScheme.primary,Theme.of(context).colorScheme.surface))))))]);
}
class SketchPainter extends CustomPainter{
 SketchPainter(this.lines,this.color,this.surface);final List<List<Offset>> lines;final Color color,surface;
 @override void paint(Canvas c,Size s){c.drawRect(Offset.zero&s,Paint()..color=surface);final pen=Paint()..color=color..strokeWidth=3..strokeCap=StrokeCap.round;for(final line in lines){if(line.length==1)c.drawCircle(line.first,1.5,pen);for(var n=1;n<line.length;n++){c.drawLine(line[n-1],line[n],pen);}}}
 @override bool shouldRepaint(covariant SketchPainter old)=>true;
}
