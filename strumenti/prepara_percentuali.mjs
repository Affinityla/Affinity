// Snapshot offline delle righe prodotte dallo stesso motore usato dal Worker.
import { readFileSync, writeFileSync } from 'node:fs';
import { gzipSync, gunzipSync } from 'node:zlib';
import { indicizza, rigaPercentuali } from '../eco/affinita.js';
const dati = new URL('../apps/gioco/assets/dati/',import.meta.url);
const profili = new URL('../data/affinita/',import.meta.url);
const leggi = (nome,base=dati)=>JSON.parse(readFileSync(new URL(nome,base),'utf8'));
const voc=readFileSync(new URL('vocabolario.txt',dati),'utf8');
const extra=leggi('extra.json',profili);
const modello=indicizza(voc,extra,new Int8Array(readFileSync(new URL('vettori.bin',dati))),
  new Int8Array(readFileSync(new URL('vettori-extra.bin',profili))));
const cat=leggi('enigmi.json');
const revisioni=leggi('../eco/revisione_catalogo.json',new URL('./',import.meta.url));
const parole=new Set([...cat.enigmi,...cat.classicaExtra,...revisioni.filter(r=>r.indizi)].map(e=>e.parola));
const indice={}, blocchi=[];
let offset=0;
for(let i=0;i<64;i++){
  const profilo=JSON.parse(gunzipSync(readFileSync(new URL(i+'.gz',profili))));
  for(const parola of parole){
    if(modello.indice.get(parola)%64!==i) continue;
    const riga=rigaPercentuali(modello,parola,profilo[parola]||[]);
    const z=gzipSync(new Uint8Array(riga.buffer),{level:6});
    indice[parola]=[offset,z.length]; offset+=z.length; blocchi.push(z);
  }
}
const header=Buffer.from(JSON.stringify({versione:1,extra,ids:[...cat.enigmi,...cat.classicaExtra].map(e=>e.id),vocabolario:leggi('versione.json',profili).firma,righe:indice}));
const size=Buffer.alloc(4);size.writeUInt32LE(header.length);
writeFileSync(new URL('affinita.bin',dati), Buffer.concat([size,header,...blocchi]));
console.log(Object.keys(indice).length+' soluzioni, '+offset+' byte compressi.');
