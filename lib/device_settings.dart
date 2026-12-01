import 'appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_lock.dart';
import 'sync_service.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:io';
import 'package:mobile_scanner/mobile_scanner.dart';

class DeviceSettings extends StatefulWidget{
  const DeviceSettings({super.key,required this.sync,required this.lock});
  final DeviceSync sync;final AppLock lock;
  @override State<DeviceSettings> createState()=>_DeviceSettingsState();
}
class _DeviceSettingsState extends State<DeviceSettings>{
  final name=TextEditingController(text:'My device'),invite=TextEditingController();
  String? code,error;
  @override void dispose(){name.dispose();invite.dispose();super.dispose();}
  Future<void> run(Future<void> Function() action)async{
    setState(()=>error=null);
    try{await action();}catch(_){if(mounted)setState(()=>error='Operation failed. Check connection, server configuration, code or password.');}
  }
  Future<String?> password(String label)=>showWorkspaceDialog<String>(context:context,builder:(_)=>_PasswordDialog(label:label));
  Future<bool> confirm(String message)async=>await showWorkspaceDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Confirm'),content:Text(message),actions:[
    TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Continue'))
  ]))??false;
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:Listenable.merge([widget.sync,widget.lock]),builder:(context,_){
    final s=widget.sync,l=widget.lock;
    return Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:const Text('Devices & security')),body:ListView(padding:const EdgeInsets.all(20),children:[
      Text('Connected devices',style:Theme.of(context).textTheme.titleLarge),
      ListTile(leading:Icon(s.online?Icons.cloud_done:Icons.cloud_off),title:Text(s.status),subtitle:Text(s.lastSync==null?'No successful sync yet':'Last sync: ${s.lastSync!.toLocal()}')),
      if(!s.configured)const Text('Sync server not configured in this build. Local workspace remains available.'),
      if(s.error!=null)Text(s.error!),
      if(!s.linked)...[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Device name')),
        FilledButton(onPressed:s.busy||!s.configured?null:()=>run(()=>s.connectNew(name.text)),child:const Text('Create sync workspace')),
        const SizedBox(height:16),TextField(controller:invite,decoration:const InputDecoration(labelText:'One-time pairing code')),
        if(Platform.isAndroid)OutlinedButton.icon(onPressed:s.busy||!s.configured?null:()async{final value=await Navigator.of(context).push<String>(MaterialPageRoute(builder:(_)=>const PairScanner()));if(value!=null&&mounted)invite.text=value;},icon:const Icon(Icons.qr_code_scanner),label:const Text('Scan pairing QR')),
        OutlinedButton(onPressed:s.busy||!s.configured?null:()=>run(()=>s.join(invite.text,name.text)),child:const Text('Connect to existing workspace'))
      ]else...[
        Wrap(spacing:8,children:[
          FilledButton(onPressed:s.busy||s.revoked?null:()=>run(s.sync),child:const Text('Sync now')),
          OutlinedButton(onPressed:s.busy||s.revoked?null:()=>run(()async{final value=await s.invite();if(mounted)setState(()=>code=value);}),child:const Text('Add device')),
          TextButton(onPressed:s.busy||s.revoked?null:()=>run(()=>s.rename(name.text)),child:const Text('Rename this device'))
        ]),
        TextField(controller:name,decoration:const InputDecoration(labelText:'New device name')),
        if(code!=null)...[const Text('One-time code • expires in 5 minutes. Contains your workspace encryption key. Share privately; never post a screenshot.'),QrImageView(data:code!,size:180,backgroundColor:Colors.white),SelectableText(code!),TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:code!)),child:const Text('Copy code'))],
        for(final item in s.devices)ListTile(leading:Icon(item['platform']=='android'?Icons.smartphone:Icons.computer),title:Text('${item['name']}${item['id']==s.deviceId?' (this device)':''}'),
          subtitle:Text('${item['platform']} • ${item['online']==true?'Online recently':'Offline'}'),
          trailing:item['id']==s.deviceId?null:IconButton(tooltip:'Remove device',icon:const Icon(Icons.link_off),onPressed:s.busy?null:()=>run(()async{if(await confirm('Revoke access for this device? Its existing offline copy will remain.'))await s.revoke(item['id'] as String); }))),
        TextButton(onPressed:s.busy?null:()=>run(()async{if(await confirm('Disconnect this device? Local ideas will be kept.'))await s.disconnect();}),child:const Text('Disconnect this device'))
      ],
      const Divider(),Text('App lock',style:Theme.of(context).textTheme.titleLarge),
      ListTile(leading:const Icon(Icons.password),title:Text(l.enabled?'Change app password':'Set app password'),subtitle:const Text('At least 8 characters; stored as a salted verifier'),onTap:l.busy?null:()=>run(()async{
        final current=l.enabled?await password('Current password'):null;if(l.enabled&&current==null)return;
        final next=await password('New password');if(next==null)return;
        final repeat=await password('Repeat new password');if(next!=repeat)throw StateError('Passwords do not match');
        await l.setPassword(next,current:current);
      })),
      if(l.enabled)...[
        SwitchListTile(title:const Text('Face / fingerprint / Windows Hello'),subtitle:Text(l.supportsNative?'Uses operating-system authentication':'Not available on this platform'),value:l.biometrics,onChanged:!l.supportsNative||l.busy?null:(v)=>run(()async{final p=await password('Current password');if(p!=null)await l.setBiometrics(v,p);})),
        ListTile(leading:const Icon(Icons.lock),title:const Text('Lock now'),onTap:l.lock),
        ListTile(title:const Text('Disable app lock'),onTap:l.busy?null:()=>run(()async{final p=await password('Current password');if(p!=null)await l.disable(p);}))
      ],
      const Text('Local workspace content is encrypted with a key in OS secure storage. App password is a separate UI lock, not full disk encryption.'),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))
    ]));
  });
}
class _PasswordDialog extends StatefulWidget{
  const _PasswordDialog({required this.label});final String label;
  @override State<_PasswordDialog> createState()=>_PasswordDialogState();
}
class _PasswordDialogState extends State<_PasswordDialog>{
  final input=TextEditingController();
  @override void dispose(){input.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.label),content:TextField(controller:input,obscureText:true,autocorrect:false,enableSuggestions:false,autofocus:true),actions:[
    TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(context,input.text),child:const Text('Confirm'))
  ]);
}

class PairScanner extends StatefulWidget{
 const PairScanner({super.key});
 @override State<PairScanner> createState()=>_PairScannerState();
}
class _PairScannerState extends State<PairScanner>{
 bool done=false;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(flexibleSpace:const GlobalGlassBackdrop(),title:const Text('Scan Tworivo pairing QR')),body:MobileScanner(onDetect:(capture){
 if(done)return;
 for(final b in capture.barcodes){final code=b.rawValue;if(code!=null&&RegExp(r'^[0-9a-f-]{36}\.[0-9a-f-]{72}\.[A-Za-z0-9_=-]{43,44}$',caseSensitive:false).hasMatch(code)){done=true;Navigator.pop(context,code);break;}}
 }));
}
