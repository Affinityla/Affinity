window.addEventListener('affinity-ready',()=>{
 const home=document.getElementById('homeview');
 const hero=home.querySelector('.hero');
 const tools=document.createElement('details');
 tools.id='affTools30';
 const summary=document.createElement('summary');
 summary.textContent='Studio e laboratori';
 tools.append(summary);
 home.append(tools);
 const launch=document.getElementById('developerLaunch010');
 const recovery=[...document.body.children].filter(el=>el.tagName==='BUTTON'&&['Memoria · recupero e ricerca','Backup prima del recupero'].includes(el.textContent));
 for(const el of [launch,...home.children,...recovery]){
   if(el&&(el===launch||recovery.includes(el)||['humanLabOpen','affinityLanguageOpen','affinityLanguagePanel'].includes(el.id)||el.textContent==='Language Laboratory')) tools.append(el);
 }
 const open=document.getElementById('affinityBotOpen');
 const panel=document.getElementById('affinityBotSection');
 hero.after(open,panel);
 open.addEventListener('click',()=>panel.scrollIntoView({block:'start'}));
 const studio=document.getElementById('developerStudio010');
 const content=studio.querySelector(':scope > section');
 function foldReports(){
   for(const report of content.querySelectorAll(':scope > pre')){
     const details=document.createElement('details');
     const label=document.createElement('summary');
     label.textContent='Mostra rapporto tecnico';
     report.before(details);
     details.append(label,report);
   }
 }
 new MutationObserver(foldReports).observe(content,{childList:true});
 foldReports();
},{once:true});