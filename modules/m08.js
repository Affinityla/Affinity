/* Hardcore / Marathon / Climb 0.10.0. Wallet rewards share the first-solve registry. */
const CHALLENGE_RULES={"marathon_sizes":[25,50,100,250,500,1000],"hardcore_xp_multiplier":1.25,"hardcore_max_hints":5,"climb_attempts":3,"climb_tiers":[{"difficulty":"easy","cap":10,"hints":5},{"difficulty":"normal","cap":25,"hints":3},{"difficulty":"hard","cap":25,"hints":2},{"difficulty":"expert","cap":25,"hints":2},{"difficulty":"legendary","cap":25,"hints":1},{"difficulty":"mythic","cap":25,"hints":1},{"difficulty":"impossible","cap":25,"hints":1}],"climb_milestones":{"10":5,"25":15,"50":30,"100":50,"250":100,"500":200,"1000":500}};
const challenges={};const challengeModes=['hardcore','marathon','climb'];
const priorChallengeNavigate=navigate;
navigate=function(m,scroll=true){priorChallengeNavigate(m,scroll);if(challengeModes.includes(m))renderChallenge(m)};
function challengeOrder(list){return shuffle(list).sort((a,b)=>Number(!!S.solved[a[0]])-Number(!!S.solved[b[0]]));}
function startChallenge(m,size=0){const pool=available();let order=[];
 if(m==='marathon'){if(!CHALLENGE_RULES.marathon_sizes.includes(size)||size>pool.length)return false;order=challengeOrder(pool).slice(0,size).map(p=>({id:p[0],h:5}));}
 else if(m==='hardcore')order=challengeOrder(pool).map(p=>({id:p[0],h:CHALLENGE_RULES.hardcore_max_hints}));
 else if(m==='climb')for(const tier of CHALLENGE_RULES.climb_tiers)order.push(...challengeOrder(pool.filter(p=>p[3]===tier.difficulty)).slice(0,tier.cap).map(p=>({id:p[0],h:tier.hints})));
 if(!order.length)return false;
 challenges[m]={mode:m,order,idx:0,round:newRound(byId[order[0].id]),solved:0,skipped:0,coins:0,xp:0,done:false,message:'',history:[]};renderChallenge(m);return true;
}
function challengeFinish(t,message){t.done=true;t.message=message;S.records['challenge_'+t.mode]=Math.max(S.records['challenge_'+t.mode]||0,t.solved);save();}
function challengeAdvance(t){t.idx++;if(t.idx>=t.order.length){challengeFinish(t,'Percorso completato.');return}t.round=newRound(byId[t.order[t.idx].id]);}
function challengeAward(t){let oldR=R,oldMode=mode;R=t.round;mode=t.mode;try{finish();t.coins+=R.reward[0];t.xp+=R.reward[1];}finally{R=oldR;mode=oldMode;}}
function challengeGuess(t,w){if(!t||t.done||t.round.end)return false;w=norm(w);if(!w)return false;
 if(t.round.tries.some(a=>a[0]===w)){t.message='Parola già provata.';return false}
 const p=byId[t.round.id],n=score(p,w);if(n===null){t.message='Parola senza dati semantici. Tentativo non contato.';return false}
 NeuralMemory.observe(p,w,n,t.mode);t.round.tries.push([w,n]);S.attempts++;t.message=`${w} · ${n}%`;save();
 if(n===100){challengeAward(t);t.solved++;t.history.unshift(`✓ ${p[2]} · +${t.round.reward[0]} monete · +${t.round.reward[1]} XP`);
  if(t.mode==='climb'){const bonus=CHALLENGE_RULES.climb_milestones[t.solved],key='climb_milestone_'+t.solved;if(bonus&&!S.records[key]){S.records[key]=1;S.coins+=bonus;t.coins+=bonus;t.message+=` · Traguardo +${bonus} monete`;save();}}
  challengeAdvance(t);return true;
 }
 if(t.mode==='hardcore'||t.mode==='climb'&&t.round.tries.length>=CHALLENGE_RULES.climb_attempts){t.history.unshift('✗ Soluzione: '+p[2]);challengeFinish(t,'Sfida terminata · soluzione: '+p[2]);}
 return true;
}
function challengeSkip(t){if(t.done||t.mode!=='marathon')return;t.skipped++;t.history.unshift('Saltato: '+byId[t.round.id][2]);t.message='Enigma saltato, nessun premio.';challengeAdvance(t)}
function challengeHint(t){if(!t.done)t.round.h=Math.min(t.order[t.idx].h,t.round.h+1)}
function renderChallenge(m){$('extra').classList.remove('hidden');$('extraTitle').textContent={hardcore:'Hardcore · Una vita',marathon:'Marathon · Resistenza',climb:'Climb · La scalata'}[m];const a=$('extraContent');a.replaceChildren();const t=challenges[m];const add=(x,c)=>a.append(el('p',x,c));const btn=(x,f,c)=>a.append(button(x,f,c));renderStats();
 if(!t){add(m==='hardcore'?'Una sola risposta valida per enigma. Un errore conclude la sfida. Monete ordinarie e XP ×1,25 alla prima soluzione.':m==='marathon'?'Scegli una distanza: enigmi distinti, senza timer. Puoi saltare senza premio.':'Difficoltà crescente reale, massimo tre tentativi validi per enigma e meno indizi ai livelli superiori.','notice');
  if(m==='marathon'){for(const size of CHALLENGE_RULES.marathon_sizes){const b=button(`${size} enigmi${size>available().length?' · catalogo insufficiente':''}`,()=>startChallenge(m,size));b.disabled=size>available().length;a.append(b);}}
  else btn('Inizia '+(m==='hardcore'?'Hardcore':'Climb'),()=>startChallenge(m),'primary');return;
 }
 add(`${t.solved} risolti · ${t.skipped} saltati · +${t.coins} monete · +${t.xp} XP`,'notice');if(t.message)add(t.message,'notice');
 if(t.done){add(`Record locale: ${S.records['challenge_'+m]||0} enigmi`);btn('Nuova partita',()=>{delete challenges[m];renderChallenge(m)},'primary');btn('Home',()=>navigate('home'));return;}
 const p=byId[t.round.id],cap=t.order[t.idx].h;add(`Enigma ${t.idx+1}/${t.order.length} · ${difficulties[p[3]]||p[3]} · Indizi ${t.round.h}/${cap}`);const progress=el('progress');progress.max=t.order.length;progress.value=t.idx;progress.style.width='100%';a.append(progress);
 const last=t.round.tries.at(-1)?.[1];let meter=el('div',last===undefined?'—':last+'%','challenge-meter');meter.style.setProperty('--aff',last===undefined?0:last);const orb=el('span',undefined,'challenge-orbit');orb.setAttribute('aria-hidden','true');for(let i=0;i<12;i++){const dot=el('i');dot.style.setProperty('--i',i);orb.append(dot)}meter.append(orb);a.append(meter);p[4].slice(0,t.round.h).forEach(h=>add(h,'clue'));
 if(m==='climb')add(`Tentativi ${t.round.tries.length}/${CHALLENGE_RULES.climb_attempts}`);
 const f=el('form'),w=el('input');w.placeholder='Scrivi una parola…';w.setAttribute('aria-label','Parola');w.autocomplete='off';w.maxLength=120;f.append(w,el('button','Verifica','primary'));f.onsubmit=e=>{e.preventDefault();challengeGuess(t,w.value);renderChallenge(m)};a.append(f);
 const b=button('Prossimo indizio',()=>{challengeHint(t);renderChallenge(m)});b.disabled=t.round.h>=cap;a.append(b);
 if(m==='marathon')btn('Salta enigma',()=>{challengeSkip(t);renderChallenge(m)});
 for(const row of t.round.tries.slice(-5).reverse())add(`${row[0]} · ${row[1]}%`);for(const h of t.history.slice(0,4))add(h,'notice');btn('Termina sfida',()=>{challengeFinish(t,'Sfida terminata volontariamente.');renderChallenge(m)});
}
