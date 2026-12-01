import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'workspace.dart';

class CipherBox {
  static final _aes=AesGcm.with256bits();
  static Future<String> key() async => base64UrlEncode(await (await _aes.newSecretKey()).extractBytes());
  static Future<Map<String,dynamic>> seal(String text,String key,{required String context}) async {
    final box=await _aes.encrypt(utf8.encode(text),secretKey:SecretKey(base64Url.decode(key)),aad:utf8.encode(context));
    return {'v':1,'nonce':base64Encode(box.nonce),'data':base64Encode(box.cipherText),'mac':base64Encode(box.mac.bytes)};
  }
  static Future<String> open(Map<String,dynamic> value,String key,{required String context}) async {
    if(value['v']!=1)throw const FormatException('Unsupported encrypted format');
    final bytes=await _aes.decrypt(SecretBox(base64Decode(value['data'] as String),nonce:base64Decode(value['nonce'] as String),mac:Mac(base64Decode(value['mac'] as String))),secretKey:SecretKey(base64Url.decode(key)),aad:utf8.encode(context));
    return utf8.decode(bytes);
  }
}

class EncryptedSqliteRepository implements SnapshotRepository {
  EncryptedSqliteRepository._(this.db,this.key);
  final Database db;
  final String key;
  static const _context='tworivo-local-v1';
  static const _keyName='tworivo.local.encryption.v1';
  static Future<EncryptedSqliteRepository> create() async {
    final root=await getApplicationSupportDirectory();
    await root.create(recursive:true);
    final file=p.join(root.path,'workspace.sqlite');
    final secure=const FlutterSecureStorage();
    if(Platform.isWindows||Platform.isLinux){sqfliteFfiInit();}
    final factory=Platform.isWindows||Platform.isLinux?databaseFactoryFfi:mobile.databaseFactory;
    final db=await factory.openDatabase(file,options:OpenDatabaseOptions(version:1,onCreate:(d,_)async{
      await d.execute('CREATE TABLE workspace (id INTEGER PRIMARY KEY CHECK(id=1), envelope TEXT NOT NULL)');
    }));
    try{
      final records=await db.query('workspace',where:'id=1');
      var key=await secure.read(key:_keyName);
      if(key==null){
        if(records.isNotEmpty)throw StateError('Workspace encryption key missing');
        key=await CipherBox.key();
        await secure.write(key:_keyName,value:key);
      }
      final repo=EncryptedSqliteRepository._(db,key);
      final prefs=SharedPreferencesAsync();
      final old=await prefs.getString(PreferencesRepository.key);
      if(records.isEmpty&&old!=null){jsonDecode(old);await repo.write(old);}
      if(old!=null){await repo.read();await prefs.remove(PreferencesRepository.key);}
      return repo;
    }catch(_){await db.close();rethrow;}
  }
  @override Future<String?> read() async {
    final rows=await db.query('workspace',where:'id=1');
    if(rows.isEmpty)return null;
    return CipherBox.open(Map<String,dynamic>.from(jsonDecode(rows.single['envelope'] as String) as Map),key,context:_context);
  }
  @override Future<void> write(String value) async {
    final envelope=jsonEncode(await CipherBox.seal(value,key,context:_context));
    await db.transaction((t)=>t.insert('workspace',{'id':1,'envelope':envelope},conflictAlgorithm:ConflictAlgorithm.replace));
    if((jsonDecode(value) as Map)['autoBackup']!=false){try{await _backup(envelope);}catch(_){/* main workspace already saved */}}
  }
  Future<void> _backup(String envelope) async {
    final dir=Directory(p.join((await getApplicationSupportDirectory()).path,'backups'));await dir.create(recursive:true);
    final date=DateTime.now().toIso8601String().substring(0,10);final file=File(p.join(dir.path,'tworivo-$date.twbackup'));
    if(!await file.exists()){final temp=File('${file.path}.tmp');await temp.writeAsString(envelope,flush:true);await temp.rename(file.path);}
    final files=await dir.list(followLinks:false).where((e)=>e is File&&RegExp(r'tworivo-\d{4}-\d{2}-\d{2}\.twbackup$').hasMatch(e.path)).toList();
    files.sort((a,b)=>b.path.compareTo(a.path));
    for(final old in files.skip(7)){await old.delete();}
  }
}
