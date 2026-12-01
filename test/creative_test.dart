import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/workspace.dart';
import 'package:tworivo/sync_merge.dart';
class MemoryRepository implements SnapshotRepository{
 String? data;
 @override Future<String?> read()async=>data;
 @override Future<void> write(String value)async{data=value;}
}
void main(){
 test('deadline, links and attachments persist; archive hides from search',()async{
  final repo=MemoryRepository();final s=WorkspaceStore(repo);
  await s.addCollection('Project');final id=s.collections.single.id;
  await s.saveIdea(title:'Plan',body:'Test idea',collectionId:id,tags:['game']);
  final idea=s.ideas.single;
  await s.patchIdea(idea.id,{'due':'2026-12-05T12:00:00Z','links':[],'attachments':[{'name':'file.txt','kind':'file','data':'dGVzdA=='}]});
  await s.changeStatus(s.ideas.single,IdeaStatus.inProgress);
  expect(s.filter(query:'tag:game status:inprogress').single.attachments.single['name'],'file.txt');
  await s.archive(id,true);expect(s.filter(),isEmpty);
  final restored=WorkspaceStore(repo);await restored.load();
  expect(restored.archivedIdeas.single.due,isNotNull);await restored.archive(id,false);expect(restored.filter().length,1);
  s.dispose();restored.dispose();
 });
 test('new idea metadata survives sync merge',(){
  final now='2026-12-01T12:00:00Z';
  final item={'id':'test','title':'Plan','body':'','updatedAt':now,'extra':{'due':now,'links':['a']}};
  final merged=mergeSnapshots(emptySnapshot(),{'ideas':[item],'collections':[]},emptySnapshot());
  expect(merged['ideas'][0]['extra']['due'],now);
 });
}
