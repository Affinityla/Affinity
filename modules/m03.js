
/* Living Connection: no changes to score, saves or gameplay. */
(()=>{
 'use strict';
 const meter=document.querySelector('#cosmicmeter,#meter'); if(!meter)return;
 const canvas=document.createElement('canvas');canvas.className='connection-field';canvas.setAttribute('aria-hidden','true');meter.prepend(canvas);
 const ctx=canvas.getContext('2d',{alpha:true});if(!ctx)return;
 const motion=window.matchMedia('(prefers-reduced-motion: reduce)');
 const rand=(n)=>{let x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)};
 const nodes=Array.from({length:72},(_,i)=>({a:rand(i+1)*Math.PI*2,b:rand(i+81)*2-1,s:.22+rand(i+171)*.65,r:.36+rand(i+281)*.54,phase:rand(i+401)*6.283}));
 let raf=0,visible=false,last=0,elapsed=0,display=0,target=0,burst=-10,previous=null,win=false,frames=0;
 let W=300,H=300,ratio=1;
 function resize(){const r=canvas.getBoundingClientRect();if(!r.width||!r.height)return;W=r.width;H=r.height;ratio=Math.min(devicePixelRatio||1,2);const w=Math.round(W*ratio),h=Math.round(H*ratio);if(canvas.width!==w||canvas.height!==h){canvas.width=w;canvas.height=h;}}
 function read(){const raw=parseFloat(meter.style.getPropertyValue('--p'));target=Number.isFinite(raw)?Math.max(0,Math.min(100,raw)):0;const nowWin=meter.classList.contains('win');if(nowWin&&!win&&previous!==null)burst=elapsed;win=nowWin;previous=target;}
 function paint(dt){
  display=motion.matches?target:display+(target-display)*(1-Math.exp(-dt*5.5));if(Math.abs(target-display)<.05)display=target;
  const t=elapsed,q=display/100,cx=W/2,cy=H/2,r=Math.min(W,H)/3;ctx.setTransform(ratio,0,0,ratio,0,0);ctx.clearRect(0,0,W,H);
  const warm=win?[250,219,146]:q>.75?[247,194,111]:q>.4?[176,144,255]:[119,184,255];
  const rgb=warm.join(',');const count=38+Math.floor(q*34);const speed=.55+q*1.1;
  const points=[];
  // Project a slowly rotating sphere; keep the central readout uncluttered.
  for(let i=0;i<count;i++){const p=nodes[i],a=p.a+t*p.s*speed,rad=r*p.r;const z=Math.sqrt(1-p.b*p.b)*Math.sin(a),x=cx+rad*Math.sqrt(1-p.b*p.b)*Math.cos(a),y=cy+rad*(p.b*.85+z*.22);points.push({x,y,z,alpha:(.42+.45*(z+1)/2)*(.72+.28*Math.sin(t*1.5+p.phase)),i});}
  // Only short local links; opacity naturally increases as the network connects.
  ctx.lineWidth=.65;const threshold=r*(.19+q*.17);for(let i=0;i<points.length;i++){const a=points[i];let links=0;for(let j=i+1;j<points.length&&links<3;j++){const b=points[j],d=Math.hypot(a.x-b.x,a.y-b.y);if(d>threshold)continue;const mx=(a.x+b.x)/2,my=(a.y+b.y)/2;if(Math.hypot(mx-cx,my-cy)<r*.40)continue;ctx.strokeStyle=`rgba(${rgb},${(1-d/threshold)*(.18+.43*q)})`;ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);ctx.stroke();links++;}}
  for(const a of points){const center=Math.hypot(a.x-cx,a.y-cy)<r*.42;ctx.globalAlpha=a.alpha*(center?.14:1);ctx.fillStyle=a.i%5===0?'#fff5ce':`rgb(${rgb})`;ctx.beginPath();ctx.arc(a.x,a.y,(.75+q*.65)*(a.z+2)/2,0,Math.PI*2);ctx.fill();}ctx.globalAlpha=1;
  // Two tilted orbits with flowing luminous beads.
  for(let k=0;k<2;k++){const angle=k===0?-.35:.62;ctx.save();ctx.translate(cx,cy);ctx.rotate(angle);ctx.scale(1,.38+k*.18);const orbit=r*(1.16+k*.07);ctx.strokeStyle=`rgba(${rgb},${.24+q*.2})`;ctx.lineWidth=1;ctx.beginPath();ctx.arc(0,0,orbit,0,Math.PI*2);ctx.stroke();for(let i=0;i<9;i++){const a=t*(k?-.32:.47)*speed+i*6.283/9+k;const x=orbit*Math.cos(a),y=orbit*Math.sin(a);ctx.fillStyle=`rgba(${rgb},.16)`;ctx.beginPath();ctx.arc(x,y,5,0,6.283);ctx.fill();ctx.fillStyle=i%3===0?'#fff1c8':`rgb(${rgb})`;ctx.beginPath();ctx.arc(x,y,1.9+q*.6,0,6.283);ctx.fill();}ctx.restore();}
  // Accurate progress arc, easing only the decorative ring, never the number.
  ctx.lineCap='round';ctx.lineWidth=3.1;ctx.strokeStyle=`rgba(${rgb},.84)`;ctx.beginPath();ctx.arc(cx,cy,r*.965,-Math.PI/2,-Math.PI/2+q*6.283);if(q>0)ctx.stroke();
  const age=t-burst;if(age>=0&&age<1.6&&!motion.matches){const f=age/1.6;ctx.strokeStyle=`rgba(255,230,167,${.75*(1-f)})`;ctx.lineWidth=2;ctx.beginPath();ctx.arc(cx,cy,r*(.75+.65*f),0,6.283);ctx.stroke();for(let i=0;i<28;i++){const a=i*6.283/28+rand(i+700)*.12,rr=r*(.73+f*(.36+rand(i+800)*.34));ctx.globalAlpha=1-f;ctx.fillStyle=i%2?'#fff2c5':'#bc9dff';ctx.beginPath();ctx.arc(cx+rr*Math.cos(a),cy+rr*Math.sin(a),1.6+rand(i+900)*1.5,0,6.283);ctx.fill();}ctx.globalAlpha=1;}
  frames++;canvas.dataset.frames=String(frames);
 }
 function tick(now){raf=0;if(!visible||document.hidden||motion.matches)return;const dt=Math.min(.05,Math.max(0,(now-last)/1000));last=now;elapsed+=dt;read();paint(dt);raf=requestAnimationFrame(tick);}
 function refresh(){if(raf){cancelAnimationFrame(raf);raf=0;}if(!visible||document.hidden)return;resize();read();if(motion.matches){paint(0);return;}last=performance.now();raf=requestAnimationFrame(tick);}
 const observer=new IntersectionObserver(entries=>{visible=entries[0].isIntersecting;refresh()},{threshold:.01});observer.observe(meter);
 new ResizeObserver(()=>{resize();if(motion.matches&&visible){read();paint(0)}}).observe(meter);
 new MutationObserver(()=>{if(motion.matches&&visible){read();paint(0)}}).observe(meter,{attributes:true,attributeFilter:['style','class']});
 document.addEventListener('visibilitychange',refresh);if(motion.addEventListener)motion.addEventListener('change',refresh);else motion.addListener(refresh);
})();

