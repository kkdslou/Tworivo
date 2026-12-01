import 'appearance.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  final _secure=const FlutterSecureStorage();
  final _auth=LocalAuthentication();
  static const _key='tworivo.app_lock.v1';
  Map<String,dynamic>? _data;
  bool locked=false, ready=false, busy=false, storageFailed=false;
  bool get enabled=>_data!=null;
  bool get biometrics=>_data?['bio']==true;
  bool get supportsNative=>Platform.isAndroid||Platform.isWindows;
  int _failures=0;
  DateTime? _retryAfter;
  Future<void> start()async{
    WidgetsBinding.instance.addObserver(this);
    try{final raw=await _secure.read(key:_key);if(raw!=null)_data=Map<String,dynamic>.from(jsonDecode(raw) as Map);}
    catch(_){storageFailed=true;}
    locked=enabled||storageFailed;ready=true;notifyListeners();
  }
  Future<List<int>> _derive(String password,List<int> salt)async{
    final k=await Pbkdf2(macAlgorithm:Hmac.sha256(),iterations:600000,bits:256).deriveKey(secretKey:SecretKey(utf8.encode(password)),nonce:salt);
    return k.extractBytes();
  }
  Future<bool> _check(String password)async{
    final d=_data;if(d==null)return false;
    if(_retryAfter?.isAfter(DateTime.now())==true)return false;
    final actual=await _derive(password,base64Decode(d['salt'] as String));
    final expected=base64Decode(d['hash'] as String);
    var diff=actual.length^expected.length;
    for(var i=0;i<actual.length&&i<expected.length;i++){diff|=actual[i]^expected[i];}
    if(diff!=0){_failures++;if(_failures>=5)_retryAfter=DateTime.now().add(const Duration(seconds:30));return false;}
    _failures=0;_retryAfter=null;return true;
  }
  Future<void> setPassword(String password,{String? current})async{
    if(storageFailed||busy)throw StateError('Storage unavailable');
    if(password.length<8)throw FormatException('Use at least 8 characters');
    busy=true;notifyListeners();
    try{
      if(enabled&&(current==null||!await _check(current)))throw StateError('Current password incorrect or retry delayed');
      final random=Random.secure(),salt=List<int>.generate(32,(_)=>random.nextInt(256));
      final data={'salt':base64Encode(salt),'hash':base64Encode(await _derive(password,salt)),'bio':biometrics};
      await _secure.write(key:_key,value:jsonEncode(data));_data=data;
    }finally{busy=false;notifyListeners();}
  }
  Future<void> setBiometrics(bool value,String password)async{
    if(busy||!enabled)throw StateError('Set a password first');
    busy=true;notifyListeners();
    try{
      if(!await _check(password))throw StateError('Incorrect password or retry delayed');
      if(value){
        if(!supportsNative||!await _auth.isDeviceSupported())throw StateError('Native authentication unavailable');
        if(Platform.isAndroid&&(await _auth.getAvailableBiometrics()).isEmpty)throw StateError('Enroll biometrics in Android settings');
        if(!await _native())throw StateError('Authentication cancelled');
      }
      final data={..._data!,'bio':value};
      await _secure.write(key:_key,value:jsonEncode(data));_data=data;
    }finally{busy=false;notifyListeners();}
  }
  Future<bool> _native()=>_auth.authenticate(localizedReason:'Unlock Tworivo',options:AuthenticationOptions(biometricOnly:Platform.isAndroid,stickyAuth:true));
  Future<void> disable(String password)async{
    if(busy)return;
    busy=true;notifyListeners();
    try{if(!await _check(password))throw StateError('Incorrect password or retry delayed');
      await _secure.delete(key:_key);_data=null;locked=false;
    }finally{busy=false;notifyListeners();}
  }
  void lock(){if(enabled){FocusManager.instance.primaryFocus?.unfocus();locked=true;notifyListeners();}}
  Future<bool> unlock(String password)async{
    if(busy||storageFailed)return false;
    busy=true;notifyListeners();
    try{final ok=await _check(password);if(ok)locked=false;return ok;}
    finally{busy=false;notifyListeners();}
  }
  Future<bool> unlockNative()async{
    if(busy||!biometrics||!supportsNative)return false;
    busy=true;notifyListeners();
    try{final ok=await _native();if(ok)locked=false;return ok;}
    catch(_){return false;}finally{busy=false;notifyListeners();}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState s){
    if(s==AppLifecycleState.paused||s==AppLifecycleState.hidden){if(!busy)lock();}
  }
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
}

class LockScreen extends StatefulWidget{
  const LockScreen({super.key,required this.lock});final AppLock lock;
  @override State<LockScreen> createState()=>_LockScreenState();
}
class _LockScreenState extends State<LockScreen>{
  final password=TextEditingController();String? error;
  @override void dispose(){password.dispose();super.dispose();}
  Future<void> attempt()async{
    try{final ok=await widget.lock.unlock(password.text);if(mounted)password.clear();if(mounted&&!ok)setState(()=>error='Incorrect password or retry delayed');}
    catch(_){if(mounted)setState(()=>error='Unlock failed');}
  }
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.lock,builder:(context,_){
    final l=widget.lock;
    return Material(color:Colors.transparent,child:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:360),child:GlassPanel(child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Icon(Icons.lock_outline,size:56),const SizedBox(height:16),Text('Tworivo',style:Theme.of(context).textTheme.headlineLarge),
      const Text('Private workspace'),
      if(!l.ready)const CircularProgressIndicator()
      else if(l.storageFailed)const Text('Secure storage unavailable. Restart after resolving the system keychain issue.')
      else ...[
        TextField(controller:password,obscureText:true,enableSuggestions:false,autocorrect:false,decoration:InputDecoration(labelText:'App password',errorText:error),onSubmitted:(_)=>attempt()),
        const SizedBox(height:12),FilledButton(onPressed:l.busy?null:attempt,child:const Text('Unlock')),
        if(l.biometrics)TextButton.icon(onPressed:l.busy?null:()=>l.unlockNative(),icon:const Icon(Icons.fingerprint),label:const Text('Use device authentication'))
      ]
    ])))))));
  });
}
