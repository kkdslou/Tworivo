import { DurableObject } from 'cloudflare:workers';
const json=(data,status=200)=>Response.json(data,{status,headers:{'Cache-Control':'no-store'}});
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const secret=/^[0-9a-f-]{72}$/i;
const hash=async s=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s))),b=>b.toString(16).padStart(2,'0')).join('');
const random=()=>crypto.randomUUID()+crypto.randomUUID();
const cleanName=s=>typeof s==='string'&&s.trim().length>0&&s.trim().length<=80;
const validSnapshot=s=>s&&s.v===1&&typeof s.nonce==='string'&&s.nonce.length===16&&typeof s.mac==='string'&&s.mac.length===24&&typeof s.data==='string'&&s.data.length<=650000&&[s.nonce,s.mac,s.data].every(x=>/^[A-Za-z0-9+/]*={0,2}$/.test(x));
export default {
  async fetch(request,env){
    const url=new URL(request.url); if(request.method==='GET'&&url.pathname==='/health')return json({ok:true,protocol:2});
    const match=url.pathname.match(/^\/v2\/([0-9a-f-]{36})\/(create|join|state|push|invite|revoke|rename)$/i);
    if(request.method!=='POST'||!match||!uuid.test(match[1]))return json({error:'Not found'},404);
    if(!secret.test(request.headers.get('Authorization')?.replace(/^Bearer /,'')||'')||!request.headers.get('Authorization')?.startsWith('Bearer '))return json({error:'Unauthorized'},401);
    if(!env.RATE_LIMIT||!env.CREATE_LIMIT)return json({error:'Relay configuration incomplete'},503);
    const ip=request.headers.get('CF-Connecting-IP')||'unknown';
    if(!(await env.RATE_LIMIT.limit({key:ip})).success)return json({error:'Rate limited'},429);
    if(match[2]==='create'&&!(await env.CREATE_LIMIT.limit({key:ip})).success)return json({error:'Creation rate limited'},429);
    return env.WORKSPACES.get(env.WORKSPACES.idFromName(match[1].toLowerCase())).fetch(request);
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
        state={revision:0,snapshot:null,devices:{[raw.device]:newDevice()},invite:null};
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
      const presenceChanged=now-current.lastSeen>=15000;
      if(presenceChanged||action!=='state')current.lastSeen=now;
      if(action==='state'){if(presenceChanged)save();return json({revision:state.revision,snapshot:state.snapshot,devices:info()});}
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
