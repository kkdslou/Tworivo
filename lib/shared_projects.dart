import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'appearance.dart';
import 'hub.dart';
import 'workspace.dart';
import 'vault.dart';
import 'sync_service.dart';

class SharedProjectsPage extends StatefulWidget{
 const SharedProjectsPage({super.key,required this.store});final WorkspaceStore store;
 @override State<SharedProjectsPage> createState()=>_SharedProjectsPageState();
}
class _SharedProjectsPageState extends State<SharedProjectsPage>{
 final secure=const FlutterSecureStorage();static const storageKey='tworivo.projects.v1';
 List<Map<String,dynamic>> sessions=[];Map<String,dynamic>? active;
 final body=TextEditingController();List<dynamic> members=[];
 int revision=0;bool busy=false,loaded=false;String? error,invite;
 String? get role=>members.whereType<Map>().where((x)=>x['id']==active?['device']).firstOrNull?['role'] as String?;
 bool get editable=>loaded&&(role=='owner'||role=='editor');
 @override void initState(){super.initState();run(()async{final raw=await secure.read(key:storageKey);if(raw!=null)sessions=(jsonDecode(raw) as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();});}
 @override void dispose(){body.dispose();super.dispose();}
 Future<void> run(Future<void> Function() fn)async{if(busy)return;setState((){busy=true;error=null;});try{await fn();}catch(e){if(mounted)setState(()=>error=e is FormatException?e.message:'Request failed. Check connection, permissions or revision.');}finally{if(mounted)setState(()=>busy=false);}}
 Future<Map<String,dynamic>> request(Map<String,dynamic> s,String action,[Map<String,dynamic> data=const {}])async{
  if(!DeviceSync.endpoint.startsWith('https://'))throw StateError('Server unavailable');
  final r=await http.post(Uri.parse('${DeviceSync.endpoint}/v3/project/${s['space']}/$action'),headers:{'Content-Type':'application/json','Authorization':'Bearer ${s['token']}'},body:jsonEncode({'device':s['device'],...data})).timeout(const Duration(seconds:15));
  if(r.statusCode!=200)throw FormatException('Server returned ${r.statusCode}; changes not uploaded.');
  return Map<String,dynamic>.from(jsonDecode(r.body) as Map);
 }
 String aad(Map<String,dynamic> s)=>'tworivo-project-v1:${s['space']}';
 String token()=>const Uuid().v4()+const Uuid().v4();
 Future<void> remember(Map<String,dynamic> session)async{
  final next=[...sessions,session];await secure.write(key:storageKey,value:jsonEncode(next));sessions=next;
 }
 Future<void> create()async{
  final name=await hubPrompt(context,'Shared project name');if(name==null||name.isEmpty||!mounted)return;
  // Do not automatically share personal records. Create an empty, separate document.
  final s={'space':const Uuid().v4(),'device':const Uuid().v4(),'token':token(),'key':await CipherBox.key(),'name':name};
  await request(s,'create',{'name':'Owner','platform':'desktop'});await remember(s);await select(s);
 }
 Future<void> join()async{
  final code=await hubPrompt(context,'Paste private invitation');if(code==null||code.isEmpty||!mounted)return;
  final p=code.split('.');if(p.length!=3||!RegExp(r'^[0-9a-f-]{36}$').hasMatch(p[0])||base64Url.decode(p[2]).length!=32)throw const FormatException('Invalid invitation');
  final name=await hubPrompt(context,'Your display name');if(name==null||name.isEmpty)return;
  final s={'space':p[0],'device':const Uuid().v4(),'token':token(),'key':p[2],'name':'Shared project'};
  await request(s,'join',{'name':name,'platform':'desktop','invite':p[1]});await remember(s);await select(s);
 }
 Future<void> select(Map<String,dynamic> s)async{active=s;loaded=false;members=[];body.clear();invite=null;await refresh();}
 Future<void> refresh()async{
  final s=active;if(s==null)return;
  final r=await request(s,'state');final envelope=r['snapshot'];
  final text=envelope==null?'':await CipherBox.open(Map<String,dynamic>.from(envelope as Map),s['key'] as String,context:aad(s));
  if(!mounted)return;
  revision=r['revision'] as int;members=r['devices'] as List? ?? [];body.text=text;loaded=true;
 }
 Future<void> save()async{
  final s=active;if(s==null||!editable)return;
  final encrypted=await CipherBox.seal(body.text,s['key'] as String,context:aad(s));
  if(jsonEncode(encrypted).length>650000)throw const FormatException('Document too large');
  final r=await request(s,'push',{'revision':revision,'snapshot':encrypted});revision=r['revision'] as int;
 }
 Future<void> invitation(String access)async{
  final s=active;if(s==null||role!='owner')return;
  final r=await request(s,'invite',{'role':access});invite='${s['space']}.${r['invite']}.${s['key']}';
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:const Text('Shared projects')),body:Padding(padding:const EdgeInsets.all(16),child:ListView(children:[
  const Text('Invite known collaborators to a separate encrypted document. Personal ideas remain private. Changes use explicit Save and Refresh; no offline collaboration yet.'),
  Wrap(spacing:8,children:[FilledButton(onPressed:busy?null:()=>run(create),child:const Text('Create shared project')),OutlinedButton(onPressed:busy?null:()=>run(join),child:const Text('Join with code'))]),
  for(final s in sessions)ListTile(selected:active==s,title:Text(s['name'] as String),onTap:busy?null:()=>run(()=>select(s))),
  if(error!=null)Text(error!),
  if(busy)const LinearProgressIndicator(),
  if(active!=null)...[
   GlassPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text('Access: ${role??'unavailable'} · revision $revision'),
    TextField(controller:body,readOnly:!editable||busy,minLines:8,maxLines:18,decoration:const InputDecoration(labelText:'Shared project document')),
    Wrap(spacing:8,children:[FilledButton(onPressed:busy||!editable?null:()=>run(save),child:const Text('Save to project')),OutlinedButton(onPressed:busy?null:()async{final ok=await showWorkspaceDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Refresh from server?'),content:const Text('Unsaved text in this editor will be replaced.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Refresh'))]));if(ok==true)await run(refresh);},child:const Text('Refresh'))]),
    if(role=='owner')Wrap(spacing:8,children:[OutlinedButton(onPressed:busy?null:()=>run(()=>invitation('editor')),child:const Text('Invite editor')),OutlinedButton(onPressed:busy?null:()=>run(()=>invitation('viewer')),child:const Text('Invite viewer'))]),
    if(invite!=null)...[const Text('Private one-time invitation, expires in 5 minutes. Contains encryption key. Do not publish.'),SelectableText(invite!),TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:invite!)),child:const Text('Copy invitation'))],
    for(final m in members.whereType<Map>())ListTile(title:Text(m['name'].toString()),subtitle:Text(m['role'].toString()),trailing:role=='owner'&&m['role']!='owner'?IconButton(tooltip:'Revoke access',onPressed:busy?null:()=>run(()async{await request(active!,'revoke',{'target':m['id']});await refresh();}),icon:const Icon(Icons.person_remove)):null),
    const Text('Revocation blocks future requests but cannot erase data already downloaded by another member.')
   ]))
  ]
 ])));
}
