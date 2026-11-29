import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'workspace.dart';
import 'file_tools.dart';
import 'appearance.dart';

class IdeaDraft{
  const IdeaDraft(this.title,this.body,this.collectionId,this.status,this.tags,this.image);
  final String title,body;final String? collectionId,image;final IdeaStatus status;final List<String> tags;
}
class IdeaEditor extends StatefulWidget{
  const IdeaEditor({super.key,required this.idea,required this.store,this.initialCollection});
  final Idea? idea;final WorkspaceStore store;final String? initialCollection;
  @override State<IdeaEditor> createState()=>_IdeaEditorState();
}
class _IdeaEditorState extends State<IdeaEditor>{
  late final TextEditingController title,body,tags;
  late String collection;late IdeaStatus status;String? image;bool preview=false;
  @override void initState(){super.initState();final i=widget.idea;title=TextEditingController(text:i?.title);body=TextEditingController(text:i?.body);tags=TextEditingController(text:i?.tags.join(', '));collection=(i!=null?i.collectionId:widget.initialCollection)??'';status=i?.status??IdeaStatus.idea;image=i?.image;}
  @override void dispose(){title.dispose();body.dispose();tags.dispose();super.dispose();}
  void wrap(String left,[String right='']){
    final sel=body.selection;final start=sel.isValid?sel.start:body.text.length,end=sel.isValid?sel.end:body.text.length;
    final text=body.text.replaceRange(start,end,left+body.text.substring(start,end)+right);
    body.value=TextEditingValue(text:text,selection:TextSelection.collapsed(offset:end+left.length+right.length));setState(()=>preview=false);
  }
  @override Widget build(BuildContext context){
    final s=widget.store;
    return AlertDialog(title:Text(widget.idea==null?tr(s,'New idea'):'Edit idea'),content:SizedBox(width:650,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      TextField(controller:title,autofocus:true,onChanged:(_)=>setState((){}),decoration:InputDecoration(labelText:tr(s,'Title'))),
      if(widget.idea==null)DropdownButtonFormField<String>(decoration:const InputDecoration(labelText:'Template'),items:const [DropdownMenuItem(value:'game',child:Text('Game')),DropdownMenuItem(value:'app',child:Text('App')),DropdownMenuItem(value:'website',child:Text('Website'))],onChanged:(v){if(body.text.isNotEmpty)return;body.text=v=='game'?'## Concept\n\n## Gameplay\n\n## Art\n\n## Tasks\n- [ ] ':v=='app'?'## Purpose\n\n## Features\n\n## Platforms\n\n## Tasks\n- [ ] ':'## Purpose\n\n## Pages\n\n## Design\n\n## Tasks\n- [ ] ';}),
      Wrap(spacing:3,children:[
        IconButton(tooltip:'Bold',icon:const Icon(Icons.format_bold),onPressed:()=>wrap('**','**')),
        IconButton(tooltip:'Italic',icon:const Icon(Icons.format_italic),onPressed:()=>wrap('*','*')),
        IconButton(tooltip:'Heading',icon:const Icon(Icons.title),onPressed:()=>wrap('\n## ')),
        IconButton(tooltip:'List',icon:const Icon(Icons.format_list_bulleted),onPressed:()=>wrap('\n- ')),
        IconButton(tooltip:'Checklist',icon:const Icon(Icons.checklist),onPressed:()=>wrap('\n- [ ] ')),
        IconButton(tooltip:'Preview',icon:Icon(preview?Icons.edit:Icons.visibility),onPressed:()=>setState(()=>preview=!preview)),
        IconButton(tooltip:'Attach image (180 KB max)',icon:const Icon(Icons.image),onPressed:()async{try{final value=await FileTools.image();if(value!=null&&mounted)setState(()=>image=value);}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Image exceeds 180 KB or cannot be opened')));}})
      ]),
      if(preview)MarkdownBody(data:body.text,imageBuilder:(uri,title,alt)=>Text(alt??'[External image hidden]'))else TextField(controller:body,minLines:6,maxLines:14,decoration:InputDecoration(labelText:tr(s,'Your idea'))),
      if(image!=null)...[Image.memory(base64Decode(image!),height:120,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Text('Invalid image')),TextButton(onPressed:()=>setState(()=>image=null),child:const Text('Remove image'))],
      TextField(controller:tags,decoration:InputDecoration(labelText:tr(s,'Tags'),hintText:'game, ui, design')),
      DropdownButtonFormField<String>(value:s.collections.any((c)=>c.id==collection)?collection:'',isExpanded:true,decoration:const InputDecoration(labelText:'Project / folder'),items:[const DropdownMenuItem(value:'',child:Text('Inbox')),for(final c in s.collections)DropdownMenuItem(value:c.id,child:Text(s.collectionName(c.id),overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>collection=v??'')),
      DropdownButtonFormField<IdeaStatus>(value:status,decoration:const InputDecoration(labelText:'Status'),items:[for(final v in IdeaStatus.values)DropdownMenuItem(value:v,child:Text(v.name))],onChanged:(v)=>setState(()=>status=v??IdeaStatus.idea)),
      if(widget.idea?.history.isNotEmpty==true)ExpansionTile(title:const Text('Previous versions'),children:[for(final h in widget.idea!.history)ListTile(title:Text(h['title'] as String),subtitle:Text(h['updatedAt'] as String),onTap:()=>setState((){title.text=h['title'] as String;body.text=h['body'] as String;preview=false;}))])
    ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(tr(s,'Cancel'))),FilledButton(onPressed:title.text.trim().isEmpty?null:()=>Navigator.pop(context,IdeaDraft(title.text.trim(),body.text,collection.isEmpty?null:collection,status,tags.text.split(',').map((x)=>x.trim()).where((x)=>x.isNotEmpty).toSet().toList(),image)),child:Text(tr(s,'Save')))]);
  }
}
