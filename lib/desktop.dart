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
 DesktopController(this.store,this.lock,this.sync,this.quick,{required this.onAction});
 final WorkspaceStore store;final AppLock lock;final DeviceSync sync;final VoidCallback quick;final void Function(String) onAction;
 bool ready=false,trayReady=false,_closing=false,_menuOpen=false,_disposed=false;
 static bool get supported=>Platform.isWindows||Platform.isLinux;
 Future<void> start()async{
  if(!supported||ready||_disposed)return;
  try{
   await windowManager.ensureInitialized();
   await windowManager.setMinimumSize(const Size(360,300));
   windowManager.addListener(this);
   await windowManager.setPreventClose(true);
   ready=true;
   await trayManager.setIcon(Platform.isWindows?'assets/tray.ico':'assets/tray.png');
   await trayManager.setToolTip('Tworivo');
   trayManager.addListener(this);trayReady=true;
   store.addListener(_prefs);
   await refreshMenu();await registerShortcut();
  }catch(_){if(!trayReady&&ready){try{await windowManager.setPreventClose(true);}catch(_){}}}
 }
 Future<void> refreshMenu()async{
  if(!trayReady||_disposed)return;
  final unlocked=!lock.locked&&lock.ready;
  await trayManager.setContextMenu(Menu(items:[
   MenuItem(key:'open',label:'Open Tworivo'),
   MenuItem.separator(),
   if(unlocked)...[
    MenuItem(key:'quick',label:'New idea   (Ctrl+Shift+${store.shortcut})'),
    MenuItem(key:'notes',label:'Quick notes'),
    MenuItem(key:'dashboard',label:'Dashboard'),
    MenuItem(key:'home',label:'All ideas'),
    MenuItem.separator(),
    MenuItem(key:'appearance',label:'Appearance'),
    MenuItem(key:'settings',label:'Settings'),
   ],
   MenuItem(key:'sync',label:sync.busy?'Sync in progress':sync.linked?'Sync now':'Sync not connected'),
   if(lock.enabled)MenuItem(key:'lock',label:unlocked?'Lock workspace':'Unlock workspace'),
   MenuItem(key:'hide',label:'Hide window'),
   MenuItem.separator(),
   MenuItem(key:'quit',label:'Exit Tworivo')
  ]));
 }
 String? _lastShortcut;
 Future<void> registerShortcut()async{
  _lastShortcut=store.shortcut;
  final key={'N':PhysicalKeyboardKey.keyN,'J':PhysicalKeyboardKey.keyJ,'K':PhysicalKeyboardKey.keyK,'B':PhysicalKeyboardKey.keyB}[store.shortcut]??PhysicalKeyboardKey.keyN;
  try{await hotKeyManager.unregisterAll();await hotKeyManager.register(HotKey(key:key,modifiers:[HotKeyModifier.control,HotKeyModifier.shift],scope:HotKeyScope.system),keyDownHandler:(_)async{await show();if(!lock.locked)quick();});}catch(_){}
 }
 void _prefs(){if(ready&&_lastShortcut!=store.shortcut)unawaited(registerShortcut());}
 Future<void> show()async{if(_disposed)return;await windowManager.show();await windowManager.restore();await windowManager.focus();}
 Future<void> hide()async{
  if(!trayReady||_closing)return;_closing=true;
  try{await store.flush();if(store.saveError!=null){await show();return;}lock.lock();await windowManager.hide();}finally{_closing=false;}
 }
 @override void onWindowClose()async{if(_closing)return;if(trayReady&&store.trayEnabled){await hide();}else{await quit();}}
 @override void onTrayIconMouseDown(){unawaited(show());}
 @override void onTrayIconRightMouseDown()async{
  if(_menuOpen||_disposed)return;_menuOpen=true;
  try{await refreshMenu();await trayManager.popUpContextMenu();}catch(_){}finally{_menuOpen=false;}
 }
 @override void onTrayMenuItemClick(MenuItem item)async{
  switch(item.key){
   case 'open':await show();break;
   case 'quick':await show();if(!lock.locked)quick();break;
   case 'dashboard':case 'notes':case 'settings':case 'appearance':case 'home':await show();if(!lock.locked)onAction(item.key!);break;
   case 'sync':if(sync.linked&&!sync.busy)await sync.sync();break;
   case 'lock':if(lock.locked){await show();}else{lock.lock();}break;
   case 'hide':await hide();break;
   case 'quit':await quit();break;
  }
 }
 Future<void> quit()async{
  if(_closing)return;_closing=true;
  try{await store.flush();if(store.saveError!=null){await show();return;}
   if(trayReady){try{await trayManager.destroy();}catch(_){}trayReady=false;}
   await windowManager.setPreventClose(false);await windowManager.destroy();
  }finally{_closing=false;}
 }
 void dispose(){_disposed=true;if(!supported)return;store.removeListener(_prefs);windowManager.removeListener(this);trayManager.removeListener(this);unawaited(hotKeyManager.unregisterAll());}
}
