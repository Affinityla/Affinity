
(()=>{
  'use strict';
  const VERSION='0.66.29', SOURCE_VERSION='0.66.28';
  const STORE='affinity-deep-linguistic-v28', APPROVAL='affinity-next-update-approval-v1';
  const LIMIT_MIN=10000, LIMIT_MAX=80000;
  const norm=s=>String(s??'').normalize('NFC').toLocaleLowerCase('it').replace(/[’]/g,"'").replace(/[^\p{L}\p{M}\p{N}' -]+/gu,' ').replace(/\s+/g,' ').trim();
  const tokenRe=/[\p{L}\p{M}]+(?:['’\-][\p{L}\p{M}]+)*/gu;
  const stop=new Set('il lo la i gli le un uno una dei degli delle del dello della di a da in con su per tra fra al allo alla ai agli alle nel nello nella nei negli nelle sul sullo sulla sui sugli sulle e o ma che'.split(' '));
  const preps=new Set(['a','ad','da','di','in','con','su','per','tra','fra','verso','sotto','sopra','dentro','fuori','presso']);
  const connectors=new Set(['e','ma','però','mentre','quando','perché','poiché','se','quindi','dunque','oppure']);
  const cache=new Map();
  function analyses(word){const w=norm(word);if(cache.has(w))return cache.get(w);let rows=[];try{rows=window.AffinityFullMorph?.lookup(w)||[]}catch{};cache.set(w,rows);if(cache.size>512)cache.delete(cache.keys().next().value);return rows;}
  function roleRows(word){return analyses(word).map(x=>({form:x.form,lemma:norm(x.lemma),tag:x.tag,major:String(x.tag||'').split(/[-:]/)[0]}));}
  function finiteVerb(word){return roleRows(word).filter(x=>['VER','AUX','MOD','CAU','ASP'].includes(x.major)&&/:(?:ind|sub|cond|impr)\+/.test(x.tag));}
  function headKind(word){const rows=roleRows(word);if(rows.some(x=>/^(NOUN|NPR|PRO)(?:[-:]|$)/.test(x.tag)))return 'nominal';if(rows.some(x=>/^ADJ(?::|$)/.test(x.tag)))return 'adjective';return 'unknown';}
  function person(tag){const m=String(tag).match(/\+(1|2|3)\+([sp])/);return m?{person:Number(m[1]),number:m[2]==='s'?'singular':'plural'}:null;}
  function cleaned(tokens){return tokens.filter(t=>!stop.has(norm(t))).map(norm).filter(Boolean).join(' ');}
  function clauseTokens(text){return String(text||'').slice(0,1000).match(tokenRe)||[];}
  function nominal(tokens,preferLast=true){
    if(!tokens.length)return {text:'',head:'',confidence:0,kind:'unknown'};
    let candidate=-1;
    for(let i=0;i<tokens.length;i++)if(headKind(tokens[i])==='nominal')candidate=i;
    if(candidate<0){for(let i=tokens.length-1;i>=0;i--)if(!stop.has(norm(tokens[i]))&&!preps.has(norm(tokens[i]))){candidate=i;break;}}
    if(candidate<0)return {text:'',head:'',confidence:0,kind:'unknown'};
    let start=candidate;
    while(start>0){const t=norm(tokens[start-1]);if(preps.has(t)||connectors.has(t))break;start--;}
    const words=tokens.slice(start).filter(t=>!connectors.has(norm(t)));
    const head=norm(tokens[candidate]);
    return {text:cleaned(words)||head,head,confidence:headKind(head)==='nominal'?.82:.48,kind:headKind(head)};
  }
  function clause(text,inheritedSubject=''){
    const tokens=clauseTokens(text);if(!tokens.length)return null;
    const verbs=[];for(let i=0;i<tokens.length;i++){const a=finiteVerb(tokens[i]);if(a.length)verbs.push({i,form:norm(tokens[i]),analyses:a});}
    if(!verbs.length)return {text:String(text).trim(),tokens,verbs:[],roles:[],status:'no_finite_verb',confidence:0.1};
    const v=verbs[0];let predicateIndex=v.i,chosen=v.analyses.find(a=>/^VER:/.test(a.tag))||v.analyses[0],predicateForm=v.form;
    if(chosen&&/^(essere|avere)$/.test(chosen.lemma))for(let j=v.i+1;j<Math.min(tokens.length,v.i+4);j++){const part=roleRows(tokens[j]).find(a=>/^VER:part\+past/.test(a.tag));if(part){predicateIndex=j;chosen=part;predicateForm=v.form+' '+norm(tokens[j]);break;}}
    const before=tokens.slice(0,v.i),after=tokens.slice(predicateIndex+1);
    const prepAt=after.findIndex(t=>preps.has(norm(t)));
    const direct=prepAt<0?after:after.slice(0,prepAt);
    const prepTokens=prepAt<0?[]:after.slice(prepAt);
    const subj=nominal(before);
    const directObj=nominal(direct);
    const lemma=chosen?.lemma||v.form,gram=person((v.analyses.find(a=>/^VER:/.test(a.tag))||v.analyses[0])?.tag), roles=[];
    const add=(a,role,b,confidence,evidence)=>{if(a&&b)roles.push({a:norm(a),role,b:norm(b),verb:lemma,confidence,evidence});};
    const implicit=gram?({1:{singular:'io',plural:'noi'},2:{singular:'tu',plural:'voi'},3:{singular:'soggetto sottinteso',plural:'soggetti sottintesi'}}[gram.person]?.[gram.number]):null;
    const subject=subj.head||inheritedSubject||implicit||'';
    if(subject)add(subject,'agent',lemma,Math.min(.92,subj.confidence||.62),subj.head?'Morph-it! + posizione del sintagma':inheritedSubject?'soggetto condiviso dalla coordinazione':'Morph-it! · soggetto sottinteso dedotto dalla flessione');
    if(directObj.head){
      const isCopula=/^(essere|diventare|sembrare|restare|parere)$/.test(lemma);
      add(subject||lemma,isCopula?'predicate':'object',directObj.head,Math.min(.86,directObj.confidence),isCopula?'costruzione copulare candidata':'posizione del sintagma + analisi Morph-it!');
    }
    if(prepTokens.length){let i=0;while(i<prepTokens.length){const prep=norm(prepTokens[i]);if(!preps.has(prep)){i++;continue;}let j=i+1;while(j<prepTokens.length&&!preps.has(norm(prepTokens[j]))&&!connectors.has(norm(prepTokens[j])))j++;const obj=nominal(prepTokens.slice(i+1,j));if(obj.head){const map={con:'instrument_or_companion',per:'purpose_or_beneficiary',a:'recipient_or_goal',da:'source_or_agent',di:'complement',in:'location',su:'location',tra:'location',fra:'location',verso:'goal',sotto:'location',sopra:'location'};add(subject||lemma,map[prep]||'prepositional_complement',obj.head,Math.min(.72,obj.confidence*.88),'preposizione '+prep+' · ruolo ambiguo');}i=j;}}
    const matched=verbs.map(x=>({form:x.form,lemmas:[...new Set(x.analyses.map(a=>a.lemma))],tags:x.analyses.map(a=>a.tag).slice(0,6)}));
    let agreement='not_checked';if(subj.head&&gram){const rows=roleRows(subj.head);const nums=rows.map(x=>/(?:[:+]p)$/.test(x.tag)?'plural':/(?:[:+]s)$/.test(x.tag)?'singular':null).filter(Boolean);if(nums.length)agreement=nums.includes(gram.number)?'compatible':'possible_mismatch';}
    const certainty=roles.length?Math.min(...roles.map(r=>r.confidence)):0.25;
    return {text:String(text).trim(),tokens,verb:lemma,verbForm:predicateForm,verbAnalyses:matched,grammaticalFeatures:gram,subject:subj.head||inheritedSubject||null,implicitSubject:subj.head||inheritedSubject?null:implicit,object:directObj.head||null,prepositionalPhrases:prepTokens.length?prepTokens.join(' '):'',agreement,roles,status:certainty>=.7?'hypothesis_supported_by_grammar':'ambiguous_hypothesis',confidence:certainty,source:'Morph-it! 0.4.8 + regole sintattiche locali',independentFactCheck:false};
  }
  function parse(input){const text=String(input||'').slice(0,2000).trim();if(!text)return {clauses:[],error:'Inserisci una frase.'};const parts=text.split(/(?<=[.!?;])\s+|\n+/).map(x=>x.trim()).filter(Boolean).slice(0,12),clauses=[];for(const part of parts){const tokens=clauseTokens(part),verbAt=[];for(let i=0;i<tokens.length;i++)if(finiteVerb(tokens[i]).length)verbAt.push(i);const cuts=[];for(let j=1;j<verbAt.length;j++){const k=tokens.findIndex((t,i)=>i>verbAt[j-1]&&i<verbAt[j]&&connectors.has(norm(t)));if(k>=0)cuts.push(k);}let start=0,inherited='';for(const cut of cuts){const row=clause(tokens.slice(start,cut).join(' '),inherited);if(row){clauses.push(row);inherited=row.subject||row.implicitSubject||inherited;}start=cut+1;}const row=clause(tokens.slice(start).join(' '),inherited);if(row)clauses.push(row);}return {version:VERSION,clauses,source:'Morph-it! + analisi sintattica euristica',rawTextRetained:false};}
  const model={version:1,capacity:LIMIT_MIN,frames:[],studied:0,accepted:0,abstained:0,botReviews:{},lastAt:null,autoCursor:0,autoStudies:0};
  try{const old=JSON.parse(AffinityStorage.getItem(STORE)||'null');if(old&&old.version===1&&Array.isArray(old.frames)){model.capacity=Math.min(LIMIT_MAX,Math.max(LIMIT_MIN,old.capacity||LIMIT_MIN));model.frames=old.frames.filter(x=>x&&typeof x.key==='string'&&Array.isArray(x.votes)).slice(-model.capacity);model.studied=Number(old.studied)||0;model.accepted=Number(old.accepted)||0;model.abstained=Number(old.abstained)||0;model.botReviews=old.botReviews||{};model.lastAt=old.lastAt||null;model.autoCursor=Number(old.autoCursor)||0;model.autoStudies=Number(old.autoStudies)||0;}}catch{}
  let frameIndex=new Map(model.frames.map((x,i)=>[x.key,i]));
  function persist(){try{AffinityStorage.setItem(STORE,JSON.stringify(model));return true}catch(e){model.storageError=String(e).slice(0,180);return false;}}
  function grow(){if(model.frames.length>=model.capacity*.8&&model.capacity<LIMIT_MAX){model.capacity=Math.min(LIMIT_MAX,model.capacity*2);persist();}}
  function roster(){try{if(typeof names!=='undefined'&&Array.isArray(names)&&names.length===12)return [...names]}catch{}return ['ATLAS','LOGOS','NEXUS','OMEGA','SIRIUS','LYRA','ORION','TITAN','HELIX','AXIOM','QUASAR','ZENITH'];}
  const bots=roster();
  function voteFor(bot,frame,parsed){
    const index=bots.indexOf(bot),role=frame.role,checks=[
      ()=>frame.a.length>0&&frame.b.length>0,
      ()=>frame.verb.length>0,
      ()=>parsed.verbAnalyses.length>0,
      ()=>!['possible_mismatch'].includes(parsed.agreement),
      ()=>frame.confidence>=.45,
      ()=>role!=='object'||!!parsed.object,
      ()=>role!=='agent'||!!(parsed.subject||parsed.implicitSubject),
      ()=>frame.evidence.length>3,
      ()=>!['soggetto sottinteso','soggetti sottintesi'].includes(frame.a),
      ()=>frame.a!==frame.b,
      ()=>parsed.status!=='no_finite_verb',
      ()=>true
    ];
    const accepted=Boolean(checks[index%checks.length]());
    return {bot,accepted,check:['validità dei termini','riconoscimento del verbo','traccia morfologica','accordo','confidenza sintattica','complemento oggetto','ruolo del soggetto','tracciabilità','soggetto esplicito','identità dei nodi','struttura della frase','tutela prudenziale'][index],at:new Date().toISOString()};
  }
  function learn(parsed,source='user_phrase'){let added=0,repeated=0,abstained=0;for(const c of parsed.clauses){if(!c.verb||!c.roles.length){abstained++;continue;}for(const r of c.roles){const key=JSON.stringify([r.a,r.role,r.b,r.verb]);let row=frameIndex.has(key)?model.frames[frameIndex.get(key)]:null;const votes=bots.map(b=>voteFor(b,r,c));const yes=votes.filter(v=>v.accepted).length;if(!row){if(model.frames.length>=model.capacity){abstained++;continue;}row={key,a:r.a,role:r.role,b:r.b,verb:r.verb,status:'hypothesis',confidence:r.confidence,evidence:r.evidence,source,votes:[],observations:0,first:new Date().toISOString()};frameIndex.set(key,model.frames.length);model.frames.push(row);added++;}else repeated++;row.observations++;row.last=new Date().toISOString();row.source=source;row.votes=[...new Map([...row.votes,...votes].map(v=>[v.bot,v])).values()].slice(-12);row.reviewCount=(row.reviewCount||0)+1;row.consensus=Math.round(100*yes/12);row.status='hypothesis';row.confidence=Math.min(.95,Math.max(row.confidence,r.confidence));for(const v of votes)model.botReviews[v.bot]=(model.botReviews[v.bot]||0)+1;}model.studied++;}
    model.accepted+=added;model.abstained+=abstained;model.lastAt=new Date().toISOString();grow();const saved=persist();return {added,repeated,abstained,saved,capacity:model.capacity,botCount:bots.length};}
  function summary(){return {version:VERSION,frames:model.frames.length,capacity:model.capacity,capacityCeiling:LIMIT_MAX,studied:model.studied,autonomousStudies:model.autoStudies,autoCursor:model.autoCursor,accepted:model.accepted,abstained:model.abstained,bots:bots.length,botReviews:{...model.botReviews},storage:window.AffinityStorage?.status?.()||null,lastAt:model.lastAt,storageError:model.storageError||null};}
  function exportApproval(){const data={kind:'AFFINITY_NEXT_UPDATE_APPROVAL',schema:1,approved:true,sourceVersion:'0.66.31',sourceSha256:'de931211f53e97b66013f36c8cb8b1a52dec1db9072b38fd4e9c0bc3c79cbcfc',sourceHashScope:'SHA-256 of this HTML after replacing the sourceSha256 value in this approval module with an empty string',targetVersion:'0.66.32',scope:'next local build only',approvedAt:new Date().toISOString(),note:'Richiesta locale esportata dall’utente. Non autorizza pubblicazione o acquisti.'};try{window.AffinityStorage.setItem(APPROVAL,JSON.stringify(data));const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([JSON.stringify(data,null,2)],{type:'application/json'}));a.download='AFFINITY_0.66.32_approvazione.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);return data;}catch(e){return {error:String(e)}}}
  function ui(){if(document.getElementById('affinityLanguageOpen'))return;const home=document.getElementById('homeview');if(!home)return;const style=document.createElement('style');style.textContent='#affinityLanguageOpen{width:100%;margin:0 0 14px}#affinityLanguagePanel{margin:12px 0 18px;padding:16px;border:1px solid #6e75cb;border-radius:18px;background:linear-gradient(145deg,rgba(25,31,66,.97),rgba(48,27,68,.97));color:#f5f5ff}#affinityLanguagePanel[hidden]{display:none}#affinityLanguagePanel textarea{width:100%;min-height:96px;box-sizing:border-box;padding:12px;border-radius:12px;background:#10152b;color:#fff;border:1px solid #6f79b6;font:inherit}#affinityLanguagePanel button{margin:8px 8px 0 0;padding:10px 14px;border-radius:10px;border:1px solid #8a8dff;background:#262958;color:#fff;font:inherit}#affinityLanguagePanel pre{white-space:pre-wrap;overflow-wrap:anywhere;max-height:360px;overflow:auto;background:#101326;padding:12px;border-radius:10px}#affinityLanguagePanel small{opacity:.82}';document.head.append(style);const open=document.createElement('button');open.id='affinityLanguageOpen';open.type='button';open.className='modecard';open.innerHTML='<strong>🧠 DEEP LINGUISTIC INTELLIGENCE</strong><span>Analisi frasi, ruoli e crescita della rete</span>';const anchor=document.getElementById('humanLabOpen');if(anchor)anchor.insertAdjacentElement('afterend',open);else home.prepend(open);const panel=document.createElement('section');panel.id='affinityLanguagePanel';panel.hidden=true;panel.setAttribute('aria-label','Laboratorio linguistico Allusive');panel.innerHTML='<h2>Deep Linguistic Intelligence · 0.66.29</h2><p>Analisi morfologica e sintattica locale. Le relazioni apprese restano ipotesi e non cambiano il punteggio del gioco.</p><form id="affinityLanguageForm"><label for="affinityLanguageText">Scrivi una frase</label><textarea id="affinityLanguageText" maxlength="2000" placeholder="Esempio: Il gatto cattura il topo con le zampe."></textarea><button type="submit">Analizza e apprendi</button><button type="button" id="affinityLanguageClose">Chiudi</button></form><div id="affinityLanguageStatus" role="status"></div><pre id="affinityLanguageOutput" aria-live="polite">Nessuna frase analizzata.</pre><h3>Memoria linguistica</h3><pre id="affinityLanguageMemory"></pre><button type="button" id="affinityNextApproval">Approva il prossimo aggiornamento (0.66.32)</button><p><small>Lessico Morph-it! 0.4.8, licenza CC BY-SA 2.0, e fonti locali già incluse. Analisi euristica: nessuna nuova fonte scaricata o verifica dei fatti. L’approvazione è locale ed esportabile; non pubblica né modifica automaticamente il gioco.</small></p><div id="affinityApprovalStatus" role="status"></div>';const lab=document.getElementById('humanLabOpen');if(lab)lab.insertAdjacentElement('afterend',panel);else home.prepend(panel);
    const refresh=()=>{document.getElementById('affinityLanguageMemory').textContent=JSON.stringify(summary(),null,2)};open.addEventListener('click',()=>{panel.hidden=!panel.hidden;refresh();if(!panel.hidden)panel.scrollIntoView({behavior:'smooth',block:'nearest'});});document.getElementById('affinityLanguageClose').addEventListener('click',()=>panel.hidden=true);document.getElementById('affinityLanguageForm').addEventListener('submit',e=>{e.preventDefault();const val=document.getElementById('affinityLanguageText').value;const parsed=parse(val);const result=learn(parsed,'user_phrase');document.getElementById('affinityLanguageOutput').textContent=JSON.stringify(parsed,null,2);document.getElementById('affinityLanguageStatus').textContent=`Analisi completata · ${result.added} relazioni apprese come ipotesi · ${result.repeated} ricorrenti · ${result.abstained} non risolte · ${result.botCount} bot hanno esaminato i ruoli${result.saved?' · salvato':' · salvataggio non confermato'}.`;refresh();});document.getElementById('affinityNextApproval').addEventListener('click',()=>{const res=exportApproval();document.getElementById('affinityApprovalStatus').textContent=res.error?'Errore: '+res.error:'Approvazione 0.66.29 registrata e file JSON esportato.';});refresh();}
  function autonomousStep(){if(document.hidden||!window.AffinityStorage||!Array.isArray(D?.p)||!D.p.length)return;const total=D.p.length;const p=D.p[model.autoCursor%total];model.autoCursor=(model.autoCursor+1)%total;const clues=Array.isArray(p?.[4])?p[4]:[];const text=clues[model.autoStudies%Math.max(1,clues.length)];if(typeof text==='string'){const result=learn(parse(text),'authored_clue_hypothesis');model.autoStudies++;if(!result.saved)model.storageError='Memoria linguistica non confermata';}persist();}
  window.AffinityDeepLinguistic={parse,learn,summary,report:()=>({summary:summary(),frames:model.frames.slice(-500)}),approveNext:exportApproval,step:autonomousStep};
  if(document.documentElement.dataset.affinityReady==='true')ui();else window.addEventListener('affinity-ready',ui,{once:true});
  const startAutonomous=()=>setInterval(autonomousStep,20000);
  if(document.documentElement.dataset.affinityReady==='true')startAutonomous();else window.addEventListener('affinity-ready',startAutonomous,{once:true});
})();

