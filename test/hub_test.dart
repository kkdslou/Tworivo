import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/workspace.dart';
class MemoryRepository implements SnapshotRepository{
 String? data;
 @override Future<String?> read()async=>data;
 @override Future<void> write(String value)async{data=value;}
}
void main(){
 test('hub preferences persist separately from personal sync',()async{
  final repo=MemoryRepository();
  final store=WorkspaceStore(repo);
  await store.createProjectFromTemplate('Game','## Plan');
  await store.hubPrefs({'widgets':['Pinned'],'spaces':[{'id':'local','name':'Private','notes':[]}],'reminderMinutes':30});
  final next=WorkspaceStore(repo);await next.load();
  expect(next.collections.single.name,'Game');expect(next.ideas.single.body,'## Plan');expect(next.reminderMinutes,30);expect(next.hubSettings['widgets'],['Pinned']);expect(next.snapshot().containsKey('hubSettings'),false);
  store.dispose();next.dispose();
 });
}
