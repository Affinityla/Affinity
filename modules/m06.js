/* Local backups are not authoritative online account data. */
const BACKUP_FORMAT='affinity-local-v1';
function exportLocal(){return JSON.stringify({format:BACKUP_FORMAT,version:'0.10.0',date:new Date().toISOString(),state:S},null,2)}
function validateLocal(text){
 if(typeof text!=='string'||text.length>4_000_000)throw Error('Dimensione non valida.');
 const doc=JSON.parse(text),v=doc?.state;
 const plain=x=>x!==null&&typeof x==='object'&&!Array.isArray(x)&&Object.getPrototypeOf(x)===Object.prototype;
 const num=x=>Number.isSafeInteger(x)&&x>=0&&x<=1e9;
 const ids=a=>Array.isArray(a)&&a.length<=D.p.length&&a.every(id=>typeof id==='string'&&Object.hasOwn(byId,id));
 const pairs=a=>Array.isArray(a)&&a.length<=10000&&a.every(t=>Array.isArray(t)&&t.length===2&&typeof t[0]==='string'&&t[0].length<=200&&typeof t[1]==='number'&&Number.isFinite(t[1])&&t[1]>=0&&t[1]<=100);
 const round=r=>r===null||plain(r)&&Object.hasOwn(byId,r.id)&&Number.isInteger(r.h)&&r.h>=1&&r.h<=5&&pairs(r.tries)&&[null,'solved','revealed'].includes(r.end)&&(r.reward===null||Array.isArray(r.reward)&&r.reward.length===2&&r.reward.every(num));
 if(doc?.format!==BACKUP_FORMAT||!plain(v)||!num(v.coins)||!num(v.xp)||!num(v.attempts)||!num(v.perfect)||typeof v.owned!=='boolean'||!plain(v.solved)||!Object.entries(v.solved).every(([k,x])=>Object.hasOwn(byId,k)&&x===true))throw Error('Backup non compatibile.');
 if(!['seen','queue','cycleSeen'].every(k=>ids(v[k]))||!['classic','training','infinite','adventure'].every(k=>round(v[k]))||!plain(v.daily)||!Object.entries(v.daily).every(([k,r])=>/^\d{4}-\d{2}-\d{2}$/.test(k)&&round(r)))throw Error('Cronologia o partita non valida.');
 if(!plain(v.classicSession)||!['solved','coins','xp'].every(k=>num(v.classicSession[k])))throw Error('Sessione non valida.');
 if(!plain(v.stars)||!Object.entries(v.stars).every(([k,x])=>/^\d+$/.test(k)&&+k>=1&&+k<=100&&[1,2,3].includes(x)))throw Error('Adventure non valida.');
 if(!plain(v.localStats)||!['training','infinite'].every(k=>num(v.localStats[k]))||!plain(v.records)||!Object.values(v.records).every(x=>typeof x==='number'&&Number.isFinite(x)&&x>=0&&x<=1e9))throw Error('Statistiche non valide.');
 if(!plain(v.contracts)||!Object.entries(v.contracts).every(([k,c])=>plain(c)&&c.id===k&&typeof c.name==='string'&&typeof c.metric==='string'&&['active','completed','abandoned'].includes(c.status)&&['target','progress','coins','xp'].every(a=>num(c[a]))&&Array.isArray(c.categories)&&c.categories.every(x=>typeof x==='string')))throw Error('Contratti non validi.');
 if(Object.keys(v.contracts).some(k=>['__proto__','constructor','prototype'].includes(k)))throw Error('Chiave non valida.');
 return Object.fromEntries(Object.keys(fresh()).map(k=>[k,v[k]]));
}
$('backupOut').onclick=()=>{const blob=new Blob([exportLocal()],{type:'application/json'}),url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='AFFINITY_backup_'+day()+'.json';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),2000);$('backupStatus').textContent='Backup preparato. Conserva il file in un luogo sicuro.'};
$('backupIn').onclick=()=>$('backupFile').click();
$('backupFile').onchange=async e=>{try{const f=e.target.files[0];if(!f)return;if(f.size>4_000_000)throw Error('File troppo grande.');const nextState=validateLocal(await f.text());if(!confirm('Sostituire tutti i progressi locali con questo backup?'))return;AffinityStorage.setItem('affinity-mini-v1',JSON.stringify(nextState));S=nextState;R=null;for(const k of Object.keys(challenges))delete challenges[k];navigate('profile');$('backupStatus').textContent='Progressi ripristinati.';}catch(err){$('backupStatus').textContent='Ripristino non riuscito: '+err.message;}finally{e.target.value=''}};
