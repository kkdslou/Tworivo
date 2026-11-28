import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

enum IdeaStatus { idea, planned, inProgress, done }

class Collection {
  const Collection(this.id, this.name, {this.parentId});
  final String id, name;
  final String? parentId;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'parentId': parentId};
  factory Collection.fromJson(Map<String, dynamic> j) =>
      Collection(j['id'] as String, j['name'] as String, parentId: j['parentId'] as String?);
}

class Idea {
  const Idea({required this.id, required this.title, required this.body,
    required this.updatedAt, this.collectionId, this.favorite = false,
    this.status = IdeaStatus.idea});
  final String id, title, body;
  final String? collectionId;
  final DateTime updatedAt;
  final bool favorite;
  final IdeaStatus status;
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'body': body,
    'collectionId': collectionId, 'favorite': favorite, 'status': status.name,
    'updatedAt': updatedAt.toUtc().toIso8601String()};
  factory Idea.fromJson(Map<String, dynamic> j) => Idea(
    id: j['id'] as String, title: j['title'] as String, body: j['body'] as String,
    collectionId: j['collectionId'] as String?, favorite: j['favorite'] as bool,
    status: IdeaStatus.values.byName(j['status'] as String),
    updatedAt: DateTime.parse(j['updatedAt'] as String));
}

abstract class SnapshotRepository {
  Future<String?> read();
  Future<void> write(String value);
}

class PreferencesRepository implements SnapshotRepository {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  static const key = 'tworivo.workspace.v1';
  @override
  Future<String?> read() => _prefs.getString(key);
  @override
  Future<void> write(String value) => _prefs.setString(key, value);
}

class WorkspaceStore extends ChangeNotifier {
  WorkspaceStore(this.repository);
  final SnapshotRepository repository;
  final _uuid = const Uuid();
  final List<Idea> _ideas = [];
  final List<Collection> _collections = [];
  Future<void> _pending = Future.value();
  String? saveError;
  Map<String, dynamic> syncBase = {'ideas': <dynamic>[], 'collections': <dynamic>[]};
  Map<String, dynamic> snapshot() => {
    'ideas': _ideas.map((e)=>e.toJson()).toList(),
    'collections': _collections.map((e)=>e.toJson()).toList(),
  };
  Future<void> applySync(Map<String,dynamic> next, Map<String,dynamic> base) {
    final ideas = (next['ideas'] as List).map((e)=>Idea.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final collections = (next['collections'] as List).map((e)=>Collection.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    _ideas..clear()..addAll(ideas);
    _collections..clear()..addAll(collections);
    syncBase=base;
    return persist();
  }
  Future<void> flush() => _pending;
  bool dark = true;
  List<Idea> get ideas => List.unmodifiable(_ideas);
  List<Collection> get collections => List.unmodifiable(_collections);
  Future<void> load() async {
    final raw = await repository.read();
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final ideas = (j['ideas'] as List).map((e) => Idea.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final collections = (j['collections'] as List).map((e) => Collection.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    _ideas..clear()..addAll(ideas);
    _collections..clear()..addAll(collections);
    syncBase=Map<String,dynamic>.from(j['syncBase'] as Map? ?? syncBase);
    dark = j['dark'] as bool? ?? true;
    notifyListeners();
  }
  Future<void> persist() {
    final snapshot = jsonEncode({'version':1, 'ideas':_ideas.map((e)=>e.toJson()).toList(),
      'collections':_collections.map((e)=>e.toJson()).toList(), 'dark':dark, 'syncBase':syncBase});
    _pending = _pending.then((_) async {
      try { await repository.write(snapshot); saveError = null; }
      catch (_) { saveError = 'Could not save locally. Retry before closing.'; }
      notifyListeners();
    });
    notifyListeners();
    return _pending;
  }
  Future<void> setTheme(bool value) { dark = value; return persist(); }
  Future<void> addCollection(String name, {String? parentId}) {
    if (name.trim().isEmpty) return Future.value();
    _collections.add(Collection(_uuid.v4(),name.trim(),parentId:parentId));
    return persist();
  }
  Future<void> saveIdea({String? id, required String title, required String body,
    String? collectionId, bool favorite=false, IdeaStatus status=IdeaStatus.idea}) {
    final idea = Idea(id:id ?? _uuid.v4(), title:title.trim(), body:body,
      collectionId:collectionId, favorite:favorite, status:status, updatedAt:DateTime.now().toUtc());
    if (idea.title.isEmpty) return Future.value();
    _ideas.removeWhere((e)=>e.id==idea.id);
    _ideas.insert(0,idea);
    return persist();
  }
  Future<void> toggleFavorite(Idea i) => saveIdea(id:i.id,title:i.title,body:i.body,
    collectionId:i.collectionId,favorite:!i.favorite,status:i.status);
  Future<void> remove(String id) { _ideas.removeWhere((e)=>e.id==id); return persist(); }
  List<Idea> filter({String? collectionId, bool favorites=false, String query=''}) {
    final children = _collections.where((c)=>c.parentId==collectionId).map((c)=>c.id).toSet();
    final q=query.trim().toLowerCase();
    return _ideas.where((i)=>(collectionId==null || i.collectionId==collectionId || children.contains(i.collectionId))
      && (!favorites || i.favorite) && ('${i.title} ${i.body}'.toLowerCase().contains(q))).toList();
  }
  String collectionName(String? id) {
    for(final c in _collections) {
      if(c.id==id) {
        final parent = _collections.where((p)=>p.id==c.parentId).firstOrNull;
        return parent==null ? c.name : '${parent.name} / ${c.name}';
      }
    }
    return 'Inbox';
  }
  String exportIdeas(Iterable<Idea> items,{bool markdown=true}) {
    return items.map((i)=>[
      '${markdown ? '## ' : ''}${i.title}',
      'Project / folder: ${collectionName(i.collectionId)}',
      'Status: ${i.status.name}', '', i.body
    ].join('\n')).join(markdown?'\n\n---\n\n':'\n\n');
  }
}
