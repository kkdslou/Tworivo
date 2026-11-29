import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'workspace.dart';

class FileTools {
  static Future<void> save(String name,String data)async{
    final bytes=Uint8List.fromList(utf8.encode(data));
    final path=await FilePicker.platform.saveFile(fileName:name,bytes:bytes,type:FileType.custom,allowedExtensions:[name.split('.').last]);
    if(path!=null&&(Platform.isWindows||Platform.isLinux))await File(path).writeAsBytes(bytes,flush:true);
  }
  static Future<String?> image({int limit=180000})async{
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp'],withData:true);
    if(result==null)return null;
    final bytes=result.files.single.bytes;
    if(bytes==null||bytes.length>limit)throw const FormatException('Image too large for this beta');
    return base64Encode(bytes);
  }
  static Future<void> export(WorkspaceStore store,List<Idea> items,String kind)async{
    if(kind=='json'){
      final ids=items.map((i)=>i.id).toSet();
      final selected=store.ideas.where((i)=>ids.contains(i.id)).toList();
      final folders=selected.map((i)=>i.collectionId).whereType<String>().toSet();
      folders.addAll(store.collections.where((c)=>folders.contains(c.id)).map((c)=>c.parentId).whereType<String>().toList());
      final data={'format':'tworivo-ideas-v1','ideas':selected.map((i)=>{...i.toJson(),'history':[]}).toList(),'collections':store.collections.where((c)=>folders.contains(c.id)).map((c)=>c.toJson()).toList()};
      await save('tworivo-ideas.json',const JsonEncoder.withIndent('  ').convert(data));
    }else{await save('tworivo-ideas.$kind',store.exportIdeas(items,markdown:kind=='md'));}
  }
  static Future<void> backup(WorkspaceStore store)=>save('tworivo-backup.json',const JsonEncoder.withIndent('  ').convert({'format':'tworivo-ideas-v1',...store.snapshot()}));
  static Future<void> import(WorkspaceStore store)async{
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json','txt','md'],withData:true);
    if(result==null)return;
    final file=result.files.single;
    if(file.size>4*1024*1024||file.bytes==null)throw const FormatException('File exceeds 4 MB');
    final text=utf8.decode(file.bytes!);
    if(file.extension?.toLowerCase()=='json'){
      final j=Map<String,dynamic>.from(jsonDecode(text) as Map);
      if(j['format']!='tworivo-ideas-v1')throw const FormatException('Invalid backup');
      await store.importBackup(j);
    }else{await store.saveIdea(title:file.name,body:text);}
  }
  static Future<void> ai(String name,String content)async{
    await Clipboard.setData(ClipboardData(text:content));
    final urls={'ChatGPT':'https://chatgpt.com/','Claude':'https://claude.ai/','Gemini':'https://gemini.google.com/'};
    if(urls.containsKey(name))await launchUrl(Uri.parse(urls[name]!),mode:LaunchMode.externalApplication);
  }
  static Future<void> nativeShare(String text,BuildContext context)async{
    final box=context.findRenderObject() as RenderBox?;
    await Share.share(text,sharePositionOrigin:box==null?null:box.localToGlobal(Offset.zero)&box.size);
  }
}
