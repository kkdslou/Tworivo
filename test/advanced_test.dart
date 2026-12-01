import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/workspace.dart';

class MemoryRepository implements SnapshotRepository {
 String? data;
 @override Future<String?> read()async=>data;
 @override Future<void> write(String value)async{data=value;}
}
void main(){
 test('blocks cycles and unfinished prerequisites',()async{
  final s=WorkspaceStore(MemoryRepository());
  await s.saveIdea(id:'a',title:'First',body:'');
  await s.saveIdea(id:'b',title:'Second',body:'');
  await s.setDependencies('b',['a']);
  expect(s.canDepend('a','b'),false);
  expect(s.isBlocked(s.byId('b')!),true);
  await expectLater(s.changeStatus(s.byId('b')!,IdeaStatus.done),throwsStateError);
  await s.changeStatus(s.byId('a')!,IdeaStatus.done);
  await s.changeStatus(s.byId('b')!,IdeaStatus.done);
  expect(s.byId('b')!.status,IdeaStatus.done);
  s.dispose();
 });
 test('recurrence is idempotent and rules preserve multiple tags',()async{
  final repo=MemoryRepository();final s=WorkspaceStore(repo);
  await s.saveIdea(id:'daily',title:'Daily',body:'',tags:['existing']);
  final due=DateTime.now().add(const Duration(days:1));
  await s.patchIdea('daily',{'due':due.toUtc().toIso8601String(),'recurrence':'daily','subtasks':[{'id':'1','title':'Check','done':true}]});
  await s.hubPrefs({'rules':[{'enabled':true,'status':'done','action':'pin'},{'enabled':true,'status':'done','action':'tag','value':'finished'},{'enabled':true,'status':'done','action':'tag','value':'review'}]});
  await s.changeStatus(s.byId('daily')!,IdeaStatus.done);
  expect(s.byId('daily')!.pinned,true);
  expect(s.byId('daily')!.tags,containsAll(['existing','finished','review']));
  expect(s.activeIdeas.length,2);
  final next=s.activeIdeas.singleWhere((i)=>i.id!='daily');
  expect(next.subtasks.single['done'],false);
  await s.changeStatus(s.byId('daily')!,IdeaStatus.planned);
  await s.changeStatus(s.byId('daily')!,IdeaStatus.done);
  expect(s.activeIdeas.length,2);
  final loaded=WorkspaceStore(repo);await loaded.load();expect(loaded.activeIdeas.length,2);
  loaded.dispose();s.dispose();
 });
}
