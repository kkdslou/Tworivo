import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/workspace.dart';

class MemoryRepository implements SnapshotRepository {
  String? value;
  @override Future<String?> read() async => value;
  @override Future<void> write(String data) async { value=data; }
}
void main(){
  test('persist, restore, filter and export a folder idea',() async {
    final repo=MemoryRepository();
    final store=WorkspaceStore(repo);
    await store.addCollection('Project');
    final project=store.collections.single;
    await store.addCollection('Folder',parentId:project.id);
    final folder=store.collections.last;
    await store.saveIdea(title:'Prototype',body:'A creative thought',collectionId:folder.id);
    await store.toggleFavorite(store.ideas.single);
    final restored=WorkspaceStore(repo);
    await restored.load();
    expect(restored.filter(collectionId:project.id,query:'creative',favorites:true).length,1);
    expect(restored.exportIdeas(restored.ideas),contains('Project / Folder'));
    expect(restored.exportIdeas(restored.ideas),contains('## Prototype'));
    await restored.remove(restored.ideas.single.id);
    expect(restored.activeIdeas,isEmpty);
    store.dispose();restored.dispose();
  });
}
