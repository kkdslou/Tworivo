import 'dart:convert';
import 'package:uuid/uuid.dart';

Map<String,dynamic> emptySnapshot()=>{'ideas':<dynamic>[], 'collections':<dynamic>[]};

Map<String,dynamic> _index(Map<String,dynamic> snapshot,String key)=>{
  for(final item in (snapshot[key] as List)) (item as Map)['id'] as String: Map<String,dynamic>.from(item)
};
String _canonical(dynamic value) {
  if(value is Map) {
    final keys=value.keys.cast<String>().toList()..sort();
    return '{${keys.map((k)=>'${jsonEncode(k)}:${_canonical(value[k])}').join(',')}}';
  }
  if(value is List) return '[${value.map(_canonical).join(',')}]';
  return jsonEncode(value);
}
bool sameSnapshot(dynamic a,dynamic b)=>_canonical(a)==_canonical(b);

/// Three-way merge: absence in a previously shared base means deletion.
/// A concurrent edit/delete keeps the edited record. Conflicting edits retain both ideas.
Map<String,dynamic> mergeSnapshots(Map<String,dynamic> base,Map<String,dynamic> local,Map<String,dynamic> remote) {
  final output=<String,dynamic>{};
  for(final key in ['collections','ideas']){
    final b=_index(base,key), l=_index(local,key), r=_index(remote,key);
    final result=<Map<String,dynamic>>[];
    final ids={...b.keys,...l.keys,...r.keys}.toList()..sort();
    for(final id in ids){
      final old=b[id], left=l[id], right=r[id];
      dynamic chosen;
      if(sameSnapshot(left,right)){chosen=left;}
      else if(sameSnapshot(left,old)){chosen=right;}
      else if(sameSnapshot(right,old)){chosen=left;}
      else if(left==null || right==null){chosen=left??right;}
      else {
        chosen=right;
        if(key=='ideas'){
          final copy=Map<String,dynamic>.from(left as Map);
          copy['id']=const Uuid().v5('6ba7b811-9dad-11d1-80b4-00c04fd430c8','tworivo:$id:${_canonical(left)}');
          copy['title']='${copy['title']} (conflict copy)';
          result.add(copy);
        }
      }
      if(chosen!=null)result.add(Map<String,dynamic>.from(chosen as Map));
    }
    final unique={for(final item in result)item['id']:item};
    output[key]=unique.values.toList();
  }
  final folders=(output['collections'] as List).map((x)=>x['id']).toSet();
  for(final c in output['collections'] as List){if(c['parentId']!=null&&!folders.contains(c['parentId']))c['parentId']=null;}
  for(final i in output['ideas'] as List){if(i['collectionId']!=null&&!folders.contains(i['collectionId']))i['collectionId']=null;}
  (output['ideas'] as List).sort((a,b)=>(b['updatedAt'] as String).compareTo(a['updatedAt'] as String));
  return output;
}
bool equivalentSnapshots(Map<String,dynamic> a,Map<String,dynamic> b){
  for(final k in ['ideas','collections']){
    if(!sameSnapshot(_index(a,k),_index(b,k)))return false;
  }
  return true;
}
