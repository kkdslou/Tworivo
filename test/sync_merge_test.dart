import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/sync_merge.dart';

Map<String,dynamic> snap(List<Map<String,dynamic>> ideas)=>{'ideas':ideas,'collections':[]};
Map<String,dynamic> idea(String id,String title)=>{'id':id,'title':title,'body':'','updatedAt':'2026-01-01T00:00:00Z','favorite':false,'status':'idea','collectionId':null};
void main(){
  const a='d74743a8-8d54-4e61-9480-b17d0ecfdce3', b='d74743a8-8d54-4e61-9480-b17d0ecfdce4';
  test('independent offline additions merge',(){final r=mergeSnapshots(emptySnapshot(),snap([idea(a,'A')]),snap([idea(b,'B')]));expect((r['ideas'] as List).length,2);});
  test('deletion is not resurrected by an unchanged peer',(){final base=snap([idea(a,'A')]);expect((mergeSnapshots(base,emptySnapshot(),base)['ideas'] as List),isEmpty);});
  test('concurrent edits preserve both versions',(){final base=snap([idea(a,'A')]);final r=mergeSnapshots(base,snap([idea(a,'B')]),snap([idea(a,'C')]));expect((r['ideas'] as List).length,2);});
  test('edit wins over concurrent deletion',(){final base=snap([idea(a,'A')]);expect((mergeSnapshots(base,emptySnapshot(),snap([idea(a,'B')]))['ideas'] as List).single['title'],'B');});
}
