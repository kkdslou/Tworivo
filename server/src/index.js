import { DurableObject } from 'cloudflare:workers';
const json=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const secret=/^[0-9a-f-]{72}$/i;
const hash=async s=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s))),b=>b.toString(16).padStart(2,'0')).join('');
const random=()=>crypto.randomUUID()+crypto.randomUUID();
const empty=()=>({ideas:[],collections:[]});
const cleanName=s=>typeof s==='string'&&s.trim().length>0&&s.trim().length<=80;
const validSnapshot=s=>{
  if(!s||!Array.isArray(s.ideas)||!Array.isArray(s.collections)||s.ideas.length>5000||s.collections.length>1000)return false;
  const unique=arr=>arr.every(x=>x&&typeof x.id==='string'&&uuid.test(x.id))&&new Set(arr.map(x=>x.id)).size===arr.length;
  return unique(s.ideas)&&unique(s.collections)&&s.collections.every(c=>cleanName(c.name)&&(c.parentId==null||uuid.test(c.parentId)))&&
  s.ideas.every(i=>typeof i.title==='string'&&i.title.length<=2000&&typeof i.body==='string'&&i.body.length<=200000&&typeof i.favorite==='boolean'&&['idea','planned','inProgress','done'].includes(i.status)&&typeof i.updatedAt==='string'&&Number.isFinite(Date.parse(i.updatedAt))&&(i.collectionId==null||uuid.test(i.collectionId)));
};
export default {
  async fetch(request,env){
    const match=new URL(request.url).pathname.match(/^\/v1\/([0-9a-f-]{36})\/(create|join|state|push|invite|revoke|rename)$/i);
    if(request.method!=='POST'||!match||!uuid.test(match[1]))return json({error:'Not found'},404);
    if(!request.headers.get('Authorization')?.startsWith('Bearer '))return json({error:'Unauthorized'},401);
    return env.WORKSPACES.get(env.WORKSPACES.idFromName(match[1])).fetch(request);
  }
};
export class Workspace extends DurableObject {
  async fetch(request){
    const action=new URL(request.url).pathname.split('/').pop();
    const token=request.headers.get('Authorization')?.slice(7)||'';
    if(!secret.test(token))return json({error:'Unauthorized'},401);
    let raw;
    try{
      const reader=request.body.getReader();const chunks=[];let size=0;
      while(true){const {value,done}=await reader.read();if(done)break;size+=value.length;if(size>750000){await reader.cancel();return json({error:'Too large'},413);}chunks.push(value);}
      const buffer=new Uint8Array(size);let offset=0;for(const c of chunks){buffer.set(c,offset);offset+=c.length;}
      raw=JSON.parse(new TextDecoder().decode(buffer));
    }catch{return json({error:'Invalid body'},400);}
    if(!raw||!uuid.test(raw.device||''))return json({error:'Invalid device'},400);
    const tokenHash=await hash(token);
    const inviteHash=action==='join'&&typeof raw.invite==='string'&&secret.test(raw.invite)?await hash(raw.invite):null;
    const nextInvite=action==='invite'?random():null;
    const nextHash=nextInvite?await hash(nextInvite):null;
    const now=Date.now();
    return this.ctx.storage.transactionSync(()=>{
      const kv=this.ctx.storage.kv;
      let state=kv.get('workspace');
      const save=()=>kv.put('workspace',state);
      const info=()=>Object.entries(state.devices).map(([id,d])=>({id,name:d.name,platform:d.platform,lastSeen:d.lastSeen,online:now-d.lastSeen<30000}));
      const newDevice=()=>({tokenHash,name:raw.name.trim(),platform:String(raw.platform||'unknown').slice(0,30),lastSeen:now});
      if(action==='create'){
        if(state)return json({error:'Already exists'},409);
        if(!cleanName(raw.name))return json({error:'Invalid name'},400);
        state={revision:0,snapshot:empty(),devices:{[raw.device]:newDevice()},invite:null};
        save();return json({ok:true});
      }
      if(!state)return json({error:'Unauthorized'},401);
      if(action==='join'){
        if(!inviteHash||!state.invite||state.invite.hash!==inviteHash||state.invite.expires<now)return json({error:'Invalid or expired invitation'},403);
        if(!cleanName(raw.name)||Object.keys(state.devices).length>=20||state.devices[raw.device])return json({error:'Invalid device or limit'},400);
        state.devices[raw.device]=newDevice();state.invite=null;save();return json({ok:true});
      }
      const current=state.devices[raw.device];
      if(!current||current.tokenHash!==tokenHash)return json({error:'Unauthorized'},401);
      current.lastSeen=now;
      if(action==='state'){save();return json({revision:state.revision,snapshot:state.snapshot,devices:info()});}
      if(action==='push'){
        if(raw.revision!==state.revision)return json({error:'Revision conflict'},409);
        if(!validSnapshot(raw.snapshot))return json({error:'Invalid snapshot'},400);
        state.snapshot=raw.snapshot;state.revision++;save();return json({revision:state.revision,snapshot:state.snapshot});
      }
      if(action==='invite'){state.invite={hash:nextHash,expires:now+5*60*1000};save();return json({invite:nextInvite,expires:state.invite.expires});}
      if(action==='rename'){if(!cleanName(raw.name))return json({error:'Invalid name'},400);current.name=raw.name.trim();save();return json({ok:true});}
      if(action==='revoke'){
        if(!uuid.test(raw.target||'')||!state.devices[raw.target])return json({error:'Unknown device'},404);
        if(Object.keys(state.devices).length===1){
          // Preserve server state and allow the last device to revoke itself; no access remains.
          delete state.devices[raw.target];state.invite=null;save();return json({ok:true});
        }
        delete state.devices[raw.target];state.invite=null;save();return json({ok:true});
      }
      return json({error:'Not found'},404);
    });
  }
}
