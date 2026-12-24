// node dl.mjs <out folder> <id> ...  : fetches Poly Haven textures (CC0) at 2K jpg, checks md5
import fs from 'fs';import path from 'path';import crypto from 'crypto';
const out=process.argv[2],H={headers:{'User-Agent':'texture-fetch/1.0'}};
await Promise.all(process.argv.slice(3).map(async id=>{
  const f=await(await fetch('https://api.polyhaven.com/files/'+id,H)).json(), i=await(await fetch('https://api.polyhaven.com/info/'+id,H)).json(); const d=path.join(out,id); fs.mkdirSync(d,{recursive:true}); const r=[];
  for(const [k,n] of [['Diffuse','diff'],['nor_gl','nor'],['arm','arm'],['Displacement','disp']]){const e=(f[k]||f[k+'_01']||f[k.toLowerCase()+'_01'])?.['2k']?.jpg; if(!e){r.push('MISSING '+k+' of '+Object.keys(f).join());continue}
    if(new URL(e.url).host!=='dl.polyhaven.org')throw e.url; const b=Buffer.from(await(await fetch(e.url,H)).arrayBuffer()); if(crypto.createHash('md5').update(b).digest('hex')!==e.md5)throw 'md5 '+e.url; fs.writeFileSync(path.join(d,n+'.jpg'),b); r.push(n+' '+(b.length>>10)+'K')}
  fs.writeFileSync(path.join(d,'SOURCE.json'),JSON.stringify({id,name:i.name,authors:Object.keys(i.authors),license:'CC0',url:'https://polyhaven.com/a/'+id,size_mm:i.dimensions},null,1)); console.log(id,'|',Object.keys(i.authors).join(', '),'|',r.join(' '))}));
