/* Reproducible Cloudflare Pages direct-upload preview. No Firebase production access. */
import {readFile,mkdir,writeFile,copyFile} from 'node:fs/promises';
import {resolve,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
const here=dirname(fileURLToPath(import.meta.url)),root=resolve(here,'../..');
const output=resolve(process.argv[2]||resolve(root,'../loqta-pages-upload'));
await mkdir(output,{recursive:true});
await mkdir(resolve(output,'demo'),{recursive:true});
const handler=(await readFile(resolve(here,'../src/handler.js'),'utf8'));
const [association]=JSON.parse(await readFile(resolve(here,'../verified-assetlinks.json'),'utf8'));
const fingerprint=association.target.sha256_cert_fingerprints[0];
const wrapper=`
const DEMO_PROJECT='loqta-preview-public';
const v=s=>({stringValue:s}), n=x=>({integerValue:String(x)});
function demoFetch(request,env) {
 return async url=>{
  const u=new URL(url);
  if(u.hostname==='firebasestorage.googleapis.com'){
   const raw=decodeURIComponent(u.pathname);
   const name=raw.includes('/products/')||raw.includes('products/')?'product.png':'service.png';
   return env.ASSETS.fetch(new Request(new URL('/demo/'+name,request.url)));
  }
  const route=u.pathname.match(/\\/(products|services)\\/([A-Za-z0-9_-]+)$/);
  if(!route)return new Response(null,{status:404});
  const [,kind,id]=route;
  const product=kind==='products';
  if(!['demo-product','demo-service','demo-expired'].includes(id)|| (product&&id==='demo-service')||(!product&&id!=='demo-service'))return new Response(null,{status:404});
  const image='https://firebasestorage.googleapis.com/v0/b/'+DEMO_PROJECT+'.firebasestorage.app/o/'+encodeURIComponent(kind+'/demo/'+id+'/photo.png')+'?alt=media';
  const base={id:v(id),interactionVersion:n(2),city:v(product?'بغداد':'أربيل'),description:v('هذا إعلان تجريبي لعرض طريقة عمل روابط LOQTA، وليس عرضاً حقيقياً.')};
  const fields=product?{...base,name:v('سماعة لاسلكية (تجريبي)'),price:n(45000),currency:v('IQD'),imageUrl:v(image),isInStock:{booleanValue:true},...(id==='demo-expired'?{expiresAt:{timestampValue:'2020-01-01T00:00:00Z'}}:{})}:{...base,title:v('صيانة أجهزة منزلية (تجريبي)'),salary:v('حسب الاتفاق'),discoverThumbUrl:v(image)};
  return Response.json({name:'projects/'+DEMO_PROJECT+'/databases/(default)/documents/'+kind+'/'+id,fields});
 }
}
export default {async fetch(request,env){
 const path=new URL(request.url).pathname;
 if(path.startsWith('/p/')||path.startsWith('/s/')||path==='/.well-known/assetlinks.json'){
  const vars={...env,LOQTA_PLAY_SHA256:env.LOQTA_PLAY_SHA256||'${fingerprint}'};
  if(env.LOQTA_FIREBASE_PROJECT)return handle(request,vars);
  return handle(request,{...vars,LOQTA_FIREBASE_PROJECT:DEMO_PROJECT},demoFetch(request,env));
 }
 return env.ASSETS.fetch(request);
}};
`;
await writeFile(resolve(output,'_worker.js'),handler+'\n'+wrapper);
for(const [name,src] of [['product.png','assets/images/wireless headset.png'],['logo.png','assets/loqta_logo.png']])await copyFile(resolve(root,src),resolve(output,'demo',name));
await copyFile(resolve(here,'service.png'),resolve(output,'demo/service.png'));
await copyFile(resolve(here,'index.html'),resolve(output,'index.html'));
await writeFile(resolve(output,'_routes.json'),JSON.stringify({version:1,include:['/p/*','/s/*','/.well-known/assetlinks.json'],exclude:[]}));
console.log(output);
