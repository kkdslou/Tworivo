import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'sync_merge.dart';
import 'workspace.dart';
import 'vault.dart';

class SyncException implements Exception{
  SyncException(this.code); final int code;
}
class DeviceSync extends ChangeNotifier with WidgetsBindingObserver {
  DeviceSync(this.store);
  final WorkspaceStore store;
  final _secure=const FlutterSecureStorage();
  final _client=http.Client();
  static const endpoint=String.fromEnvironment('TWORIVO_SYNC_URL', defaultValue:'https://tworivo-sync.eraweb.workers.dev');
  static const _key='tworivo.device.v2';
  String get _workspaceKey=>_session!['key'] as String;
  String get _aad=>'tworivo-sync-v2:'+(_session!['space'] as String);
  Map<String,dynamic>? _session;
  Timer? _timer, _debounce;
  StreamSubscription<List<ConnectivityResult>>? _network;
  void _localChange(){
    if(!linked||busy||revoked)return;
    if(_debounce?.isActive==true)return;
    if(equivalentSnapshots(store.syncBase,store.snapshot()))return;
    _debounce?.cancel();
    _debounce=Timer(const Duration(milliseconds:700),()=>unawaited(sync()));
  }
  bool busy=false, online=false, revoked=false;
  String? error;
  DateTime? lastSync;
  List<dynamic> devices=[];
  bool get configured=>endpoint.startsWith('https://');
  bool get linked=>_session!=null;
  String? get deviceId=>_session?['device'];
  String get status=>!linked?'Not connected':revoked?'Access revoked':busy?'Synchronizing…':online?'Up to date':'Offline / retrying';
  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    try{
      final raw=await _secure.read(key:_key);
      if(raw!=null)_session=Map<String,dynamic>.from(jsonDecode(raw) as Map);
    }catch(_){error='Secure storage unavailable';}
    store.addListener(_localChange);
    _network=Connectivity().onConnectivityChanged.listen((_)=>unawaited(sync()),onError:(_){ });
    _timer=Timer.periodic(const Duration(seconds:10),(_)=>unawaited(sync()));
    unawaited(sync());
    notifyListeners();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed)unawaited(sync());
  }
  Future<Map<String,dynamic>> _request(String space,String action,Map<String,dynamic> body,{String? token})async{
    if(!configured)throw StateError('Server is not configured');
    final url=Uri.parse('${endpoint.replaceFirst(RegExp(r'/$'),'')}/v2/$space/$action');
    final response=await _client.post(url,headers:{'Content-Type':'application/json',if(token!=null)'Authorization':'Bearer $token'},
      body:jsonEncode(body)).timeout(const Duration(seconds:12));
    if(response.statusCode!=200)throw SyncException(response.statusCode);
    return Map<String,dynamic>.from(jsonDecode(response.body) as Map);
  }
  Future<void> _saveSession(Map<String,dynamic> data)async{
    await _secure.write(key:_key,value:jsonEncode(data));_session=data;revoked=false;online=false;
    notifyListeners();
  }
  Future<void> _exclusive(Future<void> Function() action)async{
    if(busy)throw StateError('Another device operation is running');
    busy=true;notifyListeners();
    try{await action();}finally{busy=false;notifyListeners();}
  }
  Future<void> connectNew(String name)async{
    await _exclusive(()async{
      if(linked)throw StateError('Already linked');
      final space=const Uuid().v4();
      final workspaceKey=await CipherBox.key();
      final token='${const Uuid().v4()}${const Uuid().v4()}';
      final device=const Uuid().v4();
      await _request(space,'create',{'device':device,'name':name,'platform':Platform.operatingSystem},token:token);
      await store.applySync(store.snapshot(),emptySnapshot());
      if(store.saveError!=null)throw StateError('Local save failed');
      await _saveSession({'space':space,'device':device,'token':token,'key':workspaceKey});
    });
    await sync();
  }
  Future<void> join(String invitation,String name)async{
    await _exclusive(()async{
      if(linked)throw StateError('Already linked');
      final parts=invitation.trim().split('.');
      if(parts.length!=3||base64Url.decode(parts[2]).length!=32)throw FormatException('Invalid invitation');
      final workspaceKey=parts[2];
      final device=const Uuid().v4();
      final token='${const Uuid().v4()}${const Uuid().v4()}';
      await _request(parts[0],'join',{'invite':parts[1],'device':device,'name':name,'platform':Platform.operatingSystem},token:token);
      await store.applySync(store.snapshot(),emptySnapshot());
      if(store.saveError!=null)throw StateError('Local save failed');
      await _saveSession({'space':parts[0],'device':device,'token':token,'key':workspaceKey});
    });
    await sync();
  }
  Future<Map<String,dynamic>> _auth(String action,[Map<String,dynamic> body=const {}]){
    final s=_session;
    if(s==null)throw StateError('Not connected');
    return _request(s['space'] as String,action,{'device':s['device'],...body},token:s['token'] as String);
  }
  Future<String> invite()async{
    String? code;
    await _exclusive(()async{final r=await _auth('invite');code='${_session!['space']}.${r['invite']}.$_workspaceKey';});
    return code!;
  }
  Future<void> revoke(String id)async{
    await _exclusive(()async{await _auth('revoke',{'target':id});});
    await sync();
  }
  Future<void> rename(String name)async{
    await _exclusive(()async{await _auth('rename',{'name':name});});
    await sync();
  }
  Future<void> disconnect()async{
    await _exclusive(()async{
      // A revoked device can forget its expired credentials; otherwise revoke first.
      if(!revoked)await _auth('revoke',{'target':deviceId});
      await _secure.delete(key:_key);
      _session=null;online=false;revoked=false;devices=[];lastSync=null;error=null;
      await store.applySync(store.snapshot(),emptySnapshot());
    });
  }
  Future<void> sync()async{
    if(!configured||!linked||busy||revoked)return;
    busy=true;notifyListeners();
    try{
      await store.flush();
      if(store.saveError!=null)throw StateError('Local save failed');
      final base=store.syncBase;
      final sent=store.snapshot();
      final state=await _auth('state');
      final remote=state['snapshot']==null?emptySnapshot():Map<String,dynamic>.from(jsonDecode(await CipherBox.open(Map<String,dynamic>.from(state['snapshot'] as Map),_workspaceKey,context:_aad)) as Map);
      var merged=mergeSnapshots(base,sent,remote);
      if(!equivalentSnapshots(merged,remote)){
        final envelope=await CipherBox.seal(jsonEncode(merged),_workspaceKey,context:_aad);
        if(utf8.encode(jsonEncode(envelope)).length>650000)throw StateError('Workspace exceeds beta sync limit');
        await _auth('push',{'revision':state['revision'],'snapshot':envelope});
      }
      // Edits made while the network request was in flight must survive.
      final current=store.snapshot();
      final next=mergeSnapshots(sent,current,merged);
      if(!equivalentSnapshots(next,current)||!equivalentSnapshots(base,merged))await store.applySync(next,merged);
      if(store.saveError!=null)throw StateError('Local save failed');
      devices=state['devices'] as List? ?? [];
      online=true;error=null;lastSync=DateTime.now();
    }on SyncException catch(e){
      if(e.code==401||e.code==403){revoked=true;error='Device access was revoked';}
      else if(e.code==409){error='Concurrent change; retrying';}
      else{error='Server unavailable (${e.code})';}
      online=false;
    }on StateError catch(e){online=false;error=e.message.toString();}catch(_){online=false;error='Connection, encrypted workspace or local storage unavailable';}
    finally{busy=false;notifyListeners();}
  }
  @override void dispose(){_timer?.cancel();_debounce?.cancel();_network?.cancel();store.removeListener(_localChange);WidgetsBinding.instance.removeObserver(this);_client.close();super.dispose();}
}
