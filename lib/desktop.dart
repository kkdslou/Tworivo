import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:flutter/services.dart';
import 'app_lock.dart';
import 'workspace.dart';
import 'sync_service.dart';

class DesktopController with WindowListener,TrayListener {
  DesktopController(this.store,this.lock,this.sync,this.quick);
  final WorkspaceStore store;final AppLock lock;final DeviceSync sync;final VoidCallback quick;
  bool ready=false,trayReady=false;
  static bool get supported=>Platform.isWindows||Platform.isLinux;
  Future<void> start()async{
    if(!supported)return;
    try{
      await windowManager.ensureInitialized();
      windowManager.addListener(this);
      await trayManager.setIcon(Platform.isWindows?'assets/tray.ico':'assets/tray.png');
      await trayManager.setToolTip('Tworivo');
      await trayManager.setContextMenu(Menu(items:[MenuItem(key:'open',label:'Open Tworivo'),MenuItem(key:'quick',label:'Quick idea'),MenuItem(key:'sync',label:'Sync now'),MenuItem(key:'lock',label:'Lock'),MenuItem.separator(),MenuItem(key:'quit',label:'Quit')]));
      trayManager.addListener(this);trayReady=true;
      await windowManager.setPreventClose(store.trayEnabled);
      store.addListener(_prefs);
      ready=true;
      await registerShortcut();
    }catch(_){if(!trayReady){try{await windowManager.setPreventClose(false);}catch(_){}}}
  }
  String? _lastShortcut;
  Future<void> registerShortcut()async{
    _lastShortcut=store.shortcut;
    final key={'N':PhysicalKeyboardKey.keyN,'J':PhysicalKeyboardKey.keyJ,'K':PhysicalKeyboardKey.keyK,'B':PhysicalKeyboardKey.keyB}[store.shortcut]??PhysicalKeyboardKey.keyN;
    try{await hotKeyManager.unregisterAll();await hotKeyManager.register(HotKey(key:key,modifiers:[HotKeyModifier.control,HotKeyModifier.shift],scope:HotKeyScope.system),keyDownHandler:(_)async{await show();if(!lock.locked)quick();});}catch(_){}
  }
  bool? _lastTray;
  void _prefs(){if(ready&&_lastShortcut!=store.shortcut)unawaited(registerShortcut());if(trayReady&&_lastTray!=store.trayEnabled){_lastTray=store.trayEnabled;unawaited(windowManager.setPreventClose(store.trayEnabled));}}
  Future<void> show()async{await windowManager.show();await windowManager.focus();}
  @override void onWindowClose()async{
    if(trayReady&&store.trayEnabled){lock.lock();await store.flush();await windowManager.hide();}
    else{await quit();}
  }
  @override void onTrayIconMouseDown(){unawaited(show());}
  @override void onTrayIconRightMouseDown(){unawaited(trayManager.popUpContextMenu());}
  @override void onTrayMenuItemClick(MenuItem item)async{
    switch(item.key){
      case 'open':await show();break;
      case 'quick':await show();if(!lock.locked)quick();break;
      case 'sync':await sync.sync();break;
      case 'lock':lock.lock();break;
      case 'quit':await quit();break;
    }
  }
  Future<void> quit()async{await store.flush();if(store.saveError!=null){await show();return;}await windowManager.setPreventClose(false);await windowManager.destroy();}
  void dispose(){if(!supported)return;store.removeListener(_prefs);windowManager.removeListener(this);trayManager.removeListener(this);unawaited(hotKeyManager.unregisterAll());}
}
