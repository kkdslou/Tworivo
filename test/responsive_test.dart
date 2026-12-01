import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/main.dart';
import 'package:tworivo/workspace.dart';
import 'package:tworivo/app_lock.dart';
import 'package:tworivo/sync_service.dart';
import 'package:tworivo/creative.dart';
import 'package:tworivo/appearance.dart';
class MemoryRepository implements SnapshotRepository{
 String? data;
 @override Future<String?> read()async=>data;
 @override Future<void> write(String value)async{data=value;}
}
void main(){
 testWidgets('workspace narrow and short dimensions remain scrollable',(tester)async{
  final store=WorkspaceStore(MemoryRepository());
  await store.systemPrefs(updates:false,reminders:false);
  await store.customize({'textScale':1.25,'sidebarWidth':340,'panelStyle':'solid'});
  await store.saveIdea(title:List.filled(30,'Long project name').join(' '),body:'Test content',tags:['A long tag that should not overflow the card']);
  final lock=AppLock()..ready=true;
  final sync=DeviceSync(store);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  for(final size in [const Size(360,300),const Size(460,480),const Size(1024,340)]){
   tester.view.physicalSize=size;
   await tester.pumpWidget(TworivoApp(store:store,sync:sync,lock:lock));
   await tester.pump();await tester.pump(const Duration(milliseconds:250));
   expect(tester.takeException(),isNull,reason:'layout at $size');
   expect(find.byType(CustomScrollView),findsWidgets);
  }
  await tester.pumpWidget(const SizedBox.shrink());await tester.pump();
  sync.dispose();lock.dispose();store.dispose();
 });
 testWidgets('calendar uses an agenda in a narrow view',(tester)async{
  final store=WorkspaceStore(MemoryRepository());
  tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(360,400);
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme:workspaceTheme(store,Brightness.dark),home:CreativePage(store:store,mode:'Calendar',edit:(_){})));
  await tester.pumpAndSettle();
  expect(find.text('No scheduled ideas this month'),findsOneWidget);expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox.shrink());store.dispose();
 });
}
