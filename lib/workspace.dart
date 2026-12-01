import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

enum IdeaStatus { idea, planned, inProgress, done }

class Collection {
  const Collection(this.id, this.name, {this.parentId,this.archived=false});
  final String id, name;
  final String? parentId;
  final bool archived;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'parentId': parentId,'archived':archived};
  factory Collection.fromJson(Map<String, dynamic> j) =>
      Collection(j['id'] as String, j['name'] as String, parentId: j['parentId'] as String?,archived:j['archived']==true);
}

class Idea {
  const Idea({required this.id, required this.title, required this.body,
    required this.updatedAt, this.collectionId, this.favorite = false,
    this.status = IdeaStatus.idea, this.tags = const [], this.pinned = false, this.deletedAt, this.image, this.history = const [],this.extra=const {}});
  final String id, title, body;
  final String? collectionId;
  final DateTime updatedAt;
  final bool favorite;
  final IdeaStatus status;
  final List<String> tags;
  final bool pinned;
  final DateTime? deletedAt;
  final String? image;
  final List<Map<String,dynamic>> history;
  final Map<String,dynamic> extra;
  String get priority=>const ['low','normal','high','urgent'].contains(extra['priority'])?extra['priority'] as String:'normal';
  DateTime? get start=>DateTime.tryParse(extra['start']?.toString()??'')?.toLocal();
  List<Map<String,dynamic>> get subtasks=>(extra['subtasks'] is List?(extra['subtasks'] as List):const []).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();
  List<String> get dependencies=>(extra['dependencies'] is List?(extra['dependencies'] as List):const []).whereType<String>().toList();
  String get recurrence=>const ['daily','weekly','monthly'].contains(extra['recurrence'])?extra['recurrence'] as String:'none';
  DateTime? get due=>DateTime.tryParse(extra['due']?.toString()??'')?.toLocal();
  List<String> get links=>(extra['links'] as List? ?? []).whereType<String>().toList();
  List<Map<String,dynamic>> get attachments=>(extra['attachments'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'body': body,
    'collectionId': collectionId, 'favorite': favorite, 'status': status.name,
    'updatedAt': updatedAt.toUtc().toIso8601String(), 'tags':tags,'pinned':pinned,'deletedAt':deletedAt?.toUtc().toIso8601String(),'image':image,'history':history,'extra':extra};
  factory Idea.fromJson(Map<String, dynamic> j) => Idea(
    id: j['id'] as String, title: j['title'] as String, body: j['body'] as String,
    collectionId: j['collectionId'] as String?, favorite: j['favorite'] as bool,
    status: IdeaStatus.values.byName(j['status'] as String),
    updatedAt: DateTime.parse(j['updatedAt'] as String), tags:(j['tags'] as List? ?? []).cast<String>(),pinned:j['pinned']==true,deletedAt:j['deletedAt']==null?null:DateTime.parse(j['deletedAt'] as String),image:j['image'] as String?,history:(j['history'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e as Map)).toList(),extra:Map<String,dynamic>.from(j['extra'] as Map? ?? {}));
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
  int accent = 0xff8976ea;
  double blur=16, opacity=.12;
  String language='en', background='aurora';
  String? customBackground;
  bool trayEnabled=false;
  String themeChoice='legacy',panelStyle='glass',wallpaperFit='cover',fontChoice='system';
  double cornerRadius=24,wallpaperDim=.55,wallpaperBlur=0,textScale=1,sidebarWidth=260,borderOpacity=.16;
  int backgroundStart=0xff13182e,backgroundEnd=0xff292044;
  bool showBorders=true,compact=false,reducedMotion=false;
  Map<String,dynamic> get appearanceSettings=>{'themeChoice':themeChoice,'dark':dark,'accent':accent,'blur':blur,'opacity':opacity,'background':background,'panelStyle':panelStyle,'wallpaperFit':wallpaperFit,'fontChoice':fontChoice,'cornerRadius':cornerRadius,'wallpaperDim':wallpaperDim,'wallpaperBlur':wallpaperBlur,'textScale':textScale,'sidebarWidth':sidebarWidth,'borderOpacity':borderOpacity,'backgroundStart':backgroundStart,'backgroundEnd':backgroundEnd,'showBorders':showBorders,'compact':compact,'reducedMotion':reducedMotion};
  void _applyAppearance(Map<String,dynamic> j){
    String option(String key,List<String> values,String old){final v=j[key];return values.contains(v)?v as String:old;}
    double number(String key,double old,double min,double max){final v=j[key];return v is num&&v.isFinite?v.toDouble().clamp(min,max).toDouble():old;}
    int color(String key,int old){final v=j[key];return v is int&&v>=0&&v<=0xffffffff?(v|0xff000000):old;}
    bool flag(String key,bool old)=>j[key] is bool?j[key] as bool:old;
    themeChoice=option('themeChoice',['legacy','light','dark','system'],themeChoice);dark=flag('dark',dark);
    accent=color('accent',accent);backgroundStart=color('backgroundStart',backgroundStart);backgroundEnd=color('backgroundEnd',backgroundEnd);
    blur=number('blur',blur,0,30);opacity=number('opacity',opacity,.05,.8);
    background=option('background',['aurora','ocean','mono','forest','sunset','custom'],background);
    panelStyle=option('panelStyle',['glass','solid','minimal'],panelStyle);
    wallpaperFit=option('wallpaperFit',['cover','contain','fill'],wallpaperFit);fontChoice=option('fontChoice',['system','mono','serif'],fontChoice);
    cornerRadius=number('cornerRadius',cornerRadius,0,32);wallpaperDim=number('wallpaperDim',wallpaperDim,.35,.9);wallpaperBlur=number('wallpaperBlur',wallpaperBlur,0,30);
    textScale=number('textScale',textScale,.85,1.25);sidebarWidth=number('sidebarWidth',sidebarWidth,220,340);borderOpacity=number('borderOpacity',borderOpacity,0,.7);
    showBorders=flag('showBorders',showBorders);compact=flag('compact',compact);reducedMotion=flag('reducedMotion',reducedMotion);
  }
  void previewAppearance(Map<String,dynamic> patch){_applyAppearance(patch);notifyListeners();}
  Future<void> customize(Map<String,dynamic> patch){_applyAppearance(patch);return persist();}
  Future<void> resetAppearance(){_applyAppearance({'themeChoice':'dark','dark':true,'accent':0xff8976ea,'blur':16,'opacity':.12,'background':'aurora','panelStyle':'glass','wallpaperFit':'cover','fontChoice':'system','cornerRadius':24,'wallpaperDim':.55,'wallpaperBlur':0,'textScale':1,'sidebarWidth':260,'borderOpacity':.16,'backgroundStart':0xff13182e,'backgroundEnd':0xff292044,'showBorders':true,'compact':false,'reducedMotion':false});customBackground=null;return persist();}

  Map<String,dynamic> hubSettings={'widgets':['Overview','Upcoming','Pinned','Recent'],'templates':<dynamic>[],'spaces':<dynamic>[],'themes':<dynamic>[],'reminderMinutes':60};
  Future<void> hubPrefs(Map<String,dynamic> patch){hubSettings={...hubSettings,...patch};return persist();}
  int get reminderMinutes=>(hubSettings['reminderMinutes'] as num? ?? 60).toInt().clamp(0,1440).toInt();
  Future<void> createProjectFromTemplate(String name,String body)async{
    final id=_uuid.v4();_collections.add(Collection(id,name.trim()));await saveIdea(title:'Project plan',body:body,collectionId:id);
  }
  bool autoBackup=true, reminderEnabled=true, autoCheckUpdates=true;
  String shortcut='N';
  Set<String> notified={};
  bool isArchived(String? id){final c=_collections.where((c)=>c.id==id).firstOrNull;return c!=null&&(c.archived||_collections.any((p)=>p.id==c.parentId&&p.archived));}
  List<Idea> get visibleIdeas=>activeIdeas.where((i)=>!isArchived(i.collectionId)).toList();
  List<Idea> get archivedIdeas=>activeIdeas.where((i)=>isArchived(i.collectionId)).toList();
  Future<void> archive(String id,bool value){final n=_collections.indexWhere((c)=>c.id==id);if(n<0)return Future.value();final c=_collections[n];_collections[n]=Collection(c.id,c.name,parentId:c.parentId,archived:value);return persist();}
  Future<void> patchIdea(String id,Map<String,dynamic> patch){final n=_ideas.indexWhere((i)=>i.id==id);if(n<0)return Future.value();final j=_ideas[n].toJson();j['extra']={..._ideas[n].extra,...patch};j['updatedAt']=DateTime.now().toUtc().toIso8601String();_ideas[n]=Idea.fromJson(j);return persist();}
  Idea? byId(String id)=>_ideas.where((x)=>x.id==id).firstOrNull;
  bool isBlocked(Idea i)=>i.dependencies.any((id){final dep=byId(id);return dep==null||dep.deletedAt!=null||dep.status!=IdeaStatus.done;});
  bool canDepend(String source,String target){
    if(source==target||byId(target)==null)return false;
    final seen=<String>{};final stack=[target];
    while(stack.isNotEmpty){final id=stack.removeLast();if(id==source)return false;if(seen.add(id))stack.addAll(byId(id)?.dependencies??const <String>[]);}
    return true;
  }
  Future<void> setDependencies(String id,List<String> values){
    final unique=values.toSet().toList();
    if(unique.any((v)=>!canDepend(id,v)))throw StateError('Circular or missing dependency');
    return patchIdea(id,{'dependencies':unique});
  }
  DateTime nextOccurrence(DateTime date,String recurrence){
    if(recurrence=='monthly'){final first=DateTime(date.year,date.month+1,1);final last=DateTime(first.year,first.month+1,0).day;return DateTime(first.year,first.month,date.day.clamp(1,last).toInt(),date.hour,date.minute,date.second);}
    return DateTime(date.year,date.month,date.day+(recurrence=='weekly'?7:1),date.hour,date.minute,date.second);
  }
  Future<void> changeStatus(Idea i,IdeaStatus value)async{
    final current=byId(i.id);if(current==null||current.deletedAt!=null||current.status==value)return;
    if(value==IdeaStatus.done&&isBlocked(current))throw StateError('Complete dependencies first');
    final j=current.toJson();j['status']=value.name;j['updatedAt']=DateTime.now().toUtc().toIso8601String();
    final extra={...current.extra};
    // Declarative local rules: only fixed, non-executable actions.
    for(final rule in (hubSettings['rules'] as List? ?? []).whereType<Map>()){
      if(rule['enabled']!=true||rule['status']!=value.name)continue;
      if(rule['action']=='pin')j['pinned']=true;
      if(rule['action']=='favorite')j['favorite']=true;
      if(rule['action']=='tag'&&rule['value'] is String){j['tags']={...(j['tags'] as List).whereType<String>(),rule['value'] as String}.toList();}
    }
    j['extra']=extra;_ideas[_ideas.indexWhere((x)=>x.id==i.id)]=Idea.fromJson(j);
    if(value==IdeaStatus.done&&current.recurrence!='none'&&current.due!=null){
      // Idempotent per source occurrence across synced devices.
      final nextId=const Uuid().v5(Uuid.NAMESPACE_URL,'tworivo:repeat:'+current.id);
      if(byId(nextId)==null){
        var due=nextOccurrence(current.due!,current.recurrence);
        final now=DateTime.now();for(var step=0;due.isBefore(now)&&step<5000;step++){due=nextOccurrence(due,current.recurrence);}
        if(!due.isBefore(now)){
          final next={...current.toJson(),'id':nextId,'status':IdeaStatus.planned.name,'updatedAt':DateTime.now().toUtc().toIso8601String(),'history':<dynamic>[],
            'extra':{...extra,'due':due.toUtc().toIso8601String(),'start':current.start==null?null:due.subtract(current.due!.difference(current.start!)).toUtc().toIso8601String(),'subtasks':current.subtasks.map((x)=>{...x,'done':false}).toList()}};
          _ideas.insert(0,Idea.fromJson(next));
        }
      }
    }
    await persist();
  }
  Future<void> setCollectionIcon(String id,String icon){final values=Map<String,dynamic>.from(hubSettings['projectIcons'] as Map? ?? {});values[id]=icon;return hubPrefs({'projectIcons':values});}
  String collectionIcon(String id)=>(hubSettings['projectIcons'] as Map?)?[id]?.toString()??'folder';

  Future<void> systemPrefs({bool? backup,bool? reminders,bool? updates,String? hotkey}){autoBackup=backup??autoBackup;reminderEnabled=reminders??reminderEnabled;autoCheckUpdates=updates??autoCheckUpdates;shortcut=hotkey??shortcut;return persist();}
  Future<void> markNotified(String key){notified.add(key);return persist();}
  List<Idea> get trash => _ideas.where((i)=>i.deletedAt!=null).toList();
  List<Idea> get activeIdeas => _ideas.where((i)=>i.deletedAt==null).toList();
  Future<void> preferences({int? accentValue,double? blurValue,double? opacityValue,String? locale,String? backdrop,String? image,bool clearImage=false,bool? tray}) {
    accent=accentValue??accent;blur=blurValue??blur;opacity=opacityValue??opacity;language=locale??language;background=backdrop??background;trayEnabled=tray??trayEnabled;
    if(clearImage)customBackground=null;else if(image!=null)customBackground=image;
    return persist();
  }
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
    accent=j['accent'] as int? ?? accent;blur=(j['blur'] as num? ?? blur).toDouble().clamp(0.0,30.0).toDouble();opacity=(j['opacity'] as num? ?? opacity).toDouble().clamp(.05,.8).toDouble();language=j['language'] as String? ?? 'en';background=j['background'] as String? ?? 'aurora';customBackground=j['customBackground'] as String?;trayEnabled=j['trayEnabled']==true;autoBackup=j['autoBackup']!=false;reminderEnabled=j['reminderEnabled']!=false;autoCheckUpdates=j['autoCheckUpdates']!=false;shortcut=j['shortcut'] as String? ?? 'N';notified=(j['notified'] as List? ?? []).whereType<String>().toSet();
    _applyAppearance(Map<String,dynamic>.from(j['appearance'] as Map? ?? {}));
    hubSettings={...hubSettings,...Map<String,dynamic>.from(j['hubSettings'] as Map? ?? {})};
    notifyListeners();
  }
  Future<void> persist() {
    final snapshot = jsonEncode({'version':1, 'ideas':_ideas.map((e)=>e.toJson()).toList(),
      'collections':_collections.map((e)=>e.toJson()).toList(), 'dark':dark, 'syncBase':syncBase,'accent':accent,'blur':blur,'opacity':opacity,'language':language,'background':background,'customBackground':customBackground,'trayEnabled':trayEnabled,'autoBackup':autoBackup,'reminderEnabled':reminderEnabled,'autoCheckUpdates':autoCheckUpdates,'shortcut':shortcut,'notified':notified.toList(),'appearance':appearanceSettings,'hubSettings':hubSettings});
    _pending = _pending.then((_) async {
      final previousError=saveError;
      try { await repository.write(snapshot); saveError = null; }
      catch (_) { saveError = 'Could not save locally. Retry before closing.'; }
      if(previousError!=saveError)notifyListeners();
    });
    notifyListeners();
    return _pending;
  }
  Future<void> setTheme(bool value) { dark = value;themeChoice=value?'dark':'light'; return persist(); }
  Future<void> addCollection(String name, {String? parentId}) {
    if (name.trim().isEmpty) return Future.value();
    _collections.add(Collection(_uuid.v4(),name.trim(),parentId:parentId));
    return persist();
  }
  Future<void> saveIdea({String? id, required String title, required String body,
    String? collectionId, bool favorite=false, IdeaStatus status=IdeaStatus.idea,List<String>? tags,bool? pinned,String? image,bool clearImage=false}) {
    final old=_ideas.where((i)=>i.id==id).firstOrNull;
    final transition=old!=null&&old.status!=status;
    if(old!=null&&transition&&status==IdeaStatus.done&&isBlocked(old))throw StateError('Complete dependencies first');
    final history=<Map<String,dynamic>>[...?old?.history];
    if(old!=null&&(old.title!=title.trim()||old.body!=body))history.insert(0,{'title':old.title,'body':old.body,'updatedAt':old.updatedAt.toIso8601String()});
    if(history.length>10)history.removeRange(10,history.length);
    final idea = Idea(id:id ?? _uuid.v4(), title:title.trim(), body:body,
      collectionId:collectionId, favorite:favorite, status:transition?old!.status:status, updatedAt:DateTime.now().toUtc(),tags:tags??old?.tags??[],pinned:pinned??old?.pinned??false,image:clearImage?null:image??old?.image,history:history,deletedAt:old?.deletedAt,extra:old?.extra??{});
    if (idea.title.isEmpty) return Future.value();
    _ideas.removeWhere((e)=>e.id==idea.id);
    _ideas.insert(0,idea);
    return transition?changeStatus(idea,status):persist();
  }
  Future<void> toggleFavorite(Idea i) => saveIdea(id:i.id,title:i.title,body:i.body,
    collectionId:i.collectionId,favorite:!i.favorite,status:i.status);
  Future<void> togglePin(Idea i)=>saveIdea(id:i.id,title:i.title,body:i.body,collectionId:i.collectionId,favorite:i.favorite,status:i.status,pinned:!i.pinned);
  Future<void> _trashState(String id,DateTime? value) {
    final n=_ideas.indexWhere((i)=>i.id==id);if(n<0)return Future.value();
    final j=_ideas[n].toJson();j['deletedAt']=value?.toUtc().toIso8601String();j['updatedAt']=DateTime.now().toUtc().toIso8601String();_ideas[n]=Idea.fromJson(j);return persist();
  }
  Future<void> remove(String id)=>_trashState(id,DateTime.now().toUtc());
  Future<void> restore(String id)=>_trashState(id,null);
  Future<void> purge(String id){_ideas.removeWhere((i)=>i.id==id&&i.deletedAt!=null);return persist();}
  Future<void> importIdeas(List<Idea> incoming) {
    for(final i in incoming){final j=i.toJson();j['id']=_uuid.v4();j['collectionId']=null;j['deletedAt']=null;_ideas.add(Idea.fromJson(j));}
    return persist();
  }
  Future<void> importBackup(Map<String,dynamic> data) {
    final records=(data['ideas'] as List).map((e)=>Idea.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final folders=(data['collections'] as List).map((e)=>Collection.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final remap={for(final c in folders)c.id:_uuid.v4()};
    for(final c in folders){_collections.add(Collection(remap[c.id]!,c.name,parentId:remap[c.parentId],archived:c.archived));}
    final ideaIds={for(final i in records)i.id:_uuid.v4()};
    for(final i in records){final j=i.toJson();j['id']=ideaIds[i.id];j['collectionId']=remap[i.collectionId];j['extra']={...i.extra,'links':i.links.map((id)=>ideaIds[id]).whereType<String>().toList(),'dependencies':i.dependencies.map((id)=>ideaIds[id]).whereType<String>().toList()};_ideas.add(Idea.fromJson(j));}
    return persist();
  }
  List<Idea> filter({String? collectionId, bool favorites=false, String query=''}) {
    final children = _collections.where((c)=>c.parentId==collectionId).map((c)=>c.id).toSet();
    final q=query.trim().toLowerCase();
    final terms=q.split(RegExp(r'\s+')).where((t)=>t.isNotEmpty);
    final result=activeIdeas.where((i)=>!isArchived(i.collectionId)&&(collectionId==null || i.collectionId==collectionId || children.contains(i.collectionId))
      && (!favorites || i.favorite) && terms.every((t)=>t.startsWith('tag:')?i.tags.any((tag)=>tag.toLowerCase()==t.substring(4)):t.startsWith('status:')?i.status.name.toLowerCase()==t.substring(7):t.startsWith('priority:')?i.priority==t.substring(9):'${i.title} ${i.body} ${i.tags.join(' ')} ${collectionName(i.collectionId)} ${i.attachments.map((a)=>a['name']).join(' ')}'.toLowerCase().contains(t))).toList();
    result.sort((a,b)=>a.pinned!=b.pinned?(a.pinned?-1:1):b.updatedAt.compareTo(a.updatedAt));return result;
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
      'Status: ${i.status.name}', if(i.tags.isNotEmpty)'Tags: ${i.tags.join(', ')}', '', i.body
    ].join('\n')).join(markdown?'\n\n---\n\n':'\n\n');
  }
}
