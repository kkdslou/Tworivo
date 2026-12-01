import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/appearance.dart';
import 'package:tworivo/workspace.dart';
class MemoryRepository implements SnapshotRepository{
 String? data;
 @override Future<String?> read()async=>data;
 @override Future<void> write(String value)async{data=value;}
}
void main(){
 test('appearance persists and reset preserves ideas',()async{
  final repo=MemoryRepository();final s=WorkspaceStore(repo);
  await s.saveIdea(title:'Keep',body:'Me');
  await s.customize({'themeChoice':'light','cornerRadius':99,'accent':0xff123456,'wallpaperBlur':14,'sidebarWidth':300,'panelStyle':'solid'});
  final next=WorkspaceStore(repo);await next.load();
  expect(next.cornerRadius,32);expect(next.accent,0xff123456);expect(next.wallpaperBlur,14);expect(next.sidebarWidth,300);expect(themeModeFor(next),ThemeMode.light);
  expect(workspaceTheme(next,Brightness.light).scaffoldBackgroundColor,Colors.transparent);
  await next.resetAppearance();expect(next.ideas.single.title,'Keep');expect(next.panelStyle,'glass');
  s.dispose();next.dispose();
 });
 testWidgets('global appearance applies across routes and dialogs',(tester)async{
  final store=WorkspaceStore(MemoryRepository());
  await store.customize({'themeChoice':'light','cornerRadius':6,'panelStyle':'solid','accent':0xff16a085});
  Widget second(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Second menu')),
    body:TextButton(
      onPressed:()=>showWorkspaceDialog<void>(context:context,builder:(_)=>const AlertDialog(title:Text('Themed dialog'))),
      child:const Text('Open dialog')
    )
  );
  Widget first(BuildContext context)=>Scaffold(body:TextButton(
    onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:second)),
    child:const Text('Open menu')
  ));
  await tester.pumpWidget(MaterialApp(
    theme:workspaceTheme(store,Brightness.light),
    builder:(context,child)=>AppearanceScope(store:store,child:WorkspaceBackground(store:store,child:child!)),
    home:Builder(builder:first)
  ));
  await tester.tap(find.text('Open menu'));await tester.pumpAndSettle();
  expect(Theme.of(tester.element(find.text('Second menu'))).scaffoldBackgroundColor,Colors.transparent);
  await tester.tap(find.text('Open dialog'));await tester.pumpAndSettle();
  final shape=Theme.of(tester.element(find.text('Themed dialog'))).dialogTheme.shape as RoundedRectangleBorder;
  expect(shape.borderRadius,BorderRadius.circular(6));
  await tester.pumpWidget(const SizedBox.shrink());store.dispose();
 });
}
