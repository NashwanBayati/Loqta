export const SITE = 'https://loqta-site.pages.dev';
export const PACKAGE = 'com.loqta.nba_markt';
const APP_HOME = 'https://nashwanbayati.github.io/Loqta/';
const PLAY = 'https://play.google.com/store/apps/details?id=' + PACKAGE;
const ID = /^[A-Za-z0-9_-]{1,128}$/;
const PROJECT = /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/;
const SHA = /^(?:[0-9A-F]{2}:){31}[0-9A-F]{2}$/;
const CSP = "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'";
const headers = {
  'cache-control': 'no-store',
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
};
const esc = value => String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const clean = (v, limit) => typeof v === 'string' ? [...v.replace(/[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, ' ').replace(/\s+/gu,' ').trim()].slice(0,limit).join('') : '';
const redactContact = str => str.replace(/\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/giu,'[بيانات اتصال]').replace(/\+?\p{Nd}(?:[\s().-]*\p{Nd}){8,}/gu,'[بيانات اتصال]');
const publicText = (v,n) => clean(redactContact(clean(v,n*4)),n);
const digits = s => s.replace(/[٠-٩۰-۹]/g,c=>String(c.charCodeAt(0)-(c<='٩'?0x660:0x6f0))).replaceAll('٬',',').replaceAll('٫','.');
// City field is a governorate selector in the original app. Do not copy
// arbitrary legacy text that may contain an exact street/home address.
const cities = [
  ['بغداد','baghdad'],['نينوى','nineveh'],['البصرة','basra'],
  ['ذي قار','dhi qar'],['الأنبار','al anbar','anbar'],['ديالى','diyala'],
  ['كركوك','kirkuk'],['أربيل','erbil'],['السليمانية','sulaymaniyah'],
  ['دهوك','dohuk'],['بابل','babylon'],['النجف','najaf'],
  ['كربلاء','karbala'],['المثنى','al muthanna'],['القادسية','al-qādisiyyah','al-qadisiyyah'],
  ['واسط','wasit'],['صلاح الدين','salah ad-din'],['ميسان','maysan'],
  ['الموصل','mosul'],['العراق','iraq'],
];
const governorate = v => {
  const name=clean(v,80).toLowerCase();
  return cities.find(names=>names.includes(name))?.[0]??'';
};
function amount(v) {
  if(typeof v === 'string') {
    v=digits(v.trim());
    if(/^\d+,\d{1,2}$/.test(v)) v=v.replace(',','.');
    if(!/^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d+)?$/.test(v)) return null;
    v=Number(v.replaceAll(',',''));
  }
  return typeof v==='number' && Number.isFinite(v) && v>=0 ? v : null;
}
const fmt = n => new Intl.NumberFormat('ar-IQ',{maximumFractionDigits:2}).format(n);
const curr = c => ({IQD:'دينار عراقي',USD:'دولار أمريكي'}[c] ?? '');
function priceText(fields, kind) {
  if (kind==='p') {
    const n=amount(fields.price); if(n===null) return null;
    return fmt(n)+' '+(curr(String(fields.currency??'').toUpperCase()) || '— العملة غير محددة');
  }
  const raw=digits(clean(fields.salary,100));
  if(/^(?:حسب الاتفاق|negotiable|by agreement)$/iu.test(raw)) return 'حسب الاتفاق';
  const suffix=raw.match(/^([0-9.,]+)\s*(IQD|USD|\$|د\.?\s*ع\.?|دينار عراقي|دولار)$/iu);
  const prefix=raw.match(/^(IQD|USD|\$)\s*([0-9.,]+)$/iu);
  if(suffix || prefix) {
    const [num,symbol]=suffix?[suffix[1],suffix[2]]:[prefix[2],prefix[1]];
    const n=amount(num); if(n!==null) return fmt(n)+' '+( /^(USD|\$|دولار)$/iu.test(symbol)?curr('USD'):curr('IQD'));
  }
  const n=amount(raw); return n!==null ? fmt(n)+' '+curr('IQD') : 'السعر غير محدد';
}
function value(field) {
  if(!field || typeof field!=='object') return undefined;
  if('stringValue' in field) return field.stringValue;
  if('integerValue' in field) return Number(field.integerValue);
  if('doubleValue' in field) return field.doubleValue;
  if('booleanValue' in field) return field.booleanValue;
  if('timestampValue' in field) return field.timestampValue;
  if('nullValue' in field) return null;
  if('arrayValue' in field) return (field.arrayValue.values??[]).map(value);
  return undefined;
}
function imageSource(raw, project, kind, id) {
  if(typeof raw !== 'string'||raw.length>2048) return null;
  try {
    const u=new URL(raw);
    if(u.origin!=='https://firebasestorage.googleapis.com'||u.username||u.password||u.hash) return null;
    const match=u.pathname.match(/^\/v0\/b\/([^/]+)\/o\/([^/]+)$/);
    if(!match||![project+'.firebasestorage.app',project+'.appspot.com'].includes(match[1])) return null;
    const parts=decodeURIComponent(match[2]).split('/');
    if(parts.length!==4 || parts[0] !== (kind==='p'?'products':'services') || !ID.test(parts[1]) || parts[2]!==id || !/^[\w.-]{1,200}\.(?:jpe?g|png|webp)$/i.test(parts[3])) return null;
    // Only the public listing object path; never expose storage path or token to HTML.
    // No download token, API key, authorization header, or privileged read required.
    u.search='?alt=media'; return u.href;
  } catch {return null;}
}
const masks = {
  p:['id','name','description','price','currency','city','imageUrl','images','attributes.discoverThumbUrl','expiresAt','isInStock'],
  s:['id','title','description','salary','city','images','discoverThumbUrl','expiresAt','isInStock'],
};
async function listing(kind,id,env,fetcher,now) {
  const project=env.LOQTA_FIREBASE_PROJECT;
  // Do not assume production or allow an arbitrary upstream URL from client input.
  if(typeof project!=='string'||!PROJECT.test(project)) return {status:503};
  const collection=kind==='p'?'products':'services';
  const url=new URL('https://firestore.googleapis.com/v1/projects/'+project+'/databases/(default)/documents/'+collection+'/'+id);
  masks[kind].forEach(field=>url.searchParams.append('mask.fieldPaths',field));
  let response, body;
  try {
    response=await fetcher(url.href,{redirect:'error',headers:{accept:'application/json'},signal:AbortSignal.timeout(6000)});
    if(response.status===404||response.status===403) return {status:404};
    if(!response.ok) return {status:503};
    body=await response.json();
  } catch {return {status:503};}
  if(!body?.fields||body.name!==`projects/${project}/databases/(default)/documents/${collection}/${id}`) return {status:503};
  const f=Object.fromEntries(masks[kind].map(k=>[k,value(body.fields[k])]));
  // The actual original app writes id equal to doc.id (some legacy service
  // records omit it); no V2 interactionVersion marker is required.
  if(f.id!==undefined&&f.id!==null&&f.id!==id) return {status:404};
  if(f.expiresAt!==undefined&&f.expiresAt!==null) {
    const expiry=Date.parse(f.expiresAt);
    if(!Number.isFinite(expiry)) return {status:404};
    if(expiry<=now) return {status:410};
  }
  // Match DiscoveryListing.decode: out-of-stock products are not publicly shown.
  if(f.isInStock===false) return {status:410};
  const title=publicText(kind==='p'?f.name:f.title,120);
  const price=priceText(f,kind);
  const numericPrice=kind==='p'?amount(f.price):null;
  const priceCurrency=kind==='p'&&['IQD','USD'].includes(String(f.currency??'').toUpperCase())?String(f.currency).toUpperCase():null;
  if(!title||price===null) return {status:404};
  const thumb = kind==='p'
    ? value(body.fields.attributes?.mapValue?.fields?.discoverThumbUrl)
    : f.discoverThumbUrl;
  const rawImages=[thumb,kind==='p'?f.imageUrl:null,...(Array.isArray(f.images)?f.images:[])];
  const image=rawImages.map(u=>imageSource(u,project,kind,id)).find(Boolean);
  return {status:200,title,price,numericPrice,priceCurrency,description:publicText(f.description,360),city:governorate(f.city),image};
}
function htmlResponse(body,status,head=false,extra={}) {
  return new Response(head?null:body,{status,headers:{...headers,'content-type':'text/html; charset=utf-8','content-security-policy':CSP,...extra}});
}
const style=`<style>*,*::before,*::after{box-sizing:border-box}body{margin:0;background:#f1f8f8;color:#18323a;font-family:system-ui,sans-serif;line-height:1.55}.shell{max-width:560px;margin:0 auto;padding:20px}header{display:flex;align-items:center;gap:12px;padding:8px 0 20px;font-weight:800;font-size:1.4rem;color:#087d8d}header a{color:inherit;text-decoration:none}.card{background:white;border:1px solid #d8e7e7;border-radius:20px;overflow:hidden;box-shadow:0 12px 25px #0f393510}.body{padding:24px}.hero{width:100%;height:auto;max-height:380px;display:block;object-fit:contain;aspect-ratio:4/3;background:#e6f4f4;color:#516469;text-align:center}.hint{color:#516469}.tag{color:#087d8d;font-size:.95rem;font-weight:700}h1{font-size:clamp(1.5rem,5vw,2rem);line-height:1.35;overflow-wrap:anywhere;margin:10px 0}.price{color:#006e7d;font-size:1.4rem;font-weight:800}.description{overflow-wrap:anywhere}.btn{display:block;text-align:center;text-decoration:none;border:2px solid #007b8c;padding:13px;border-radius:12px;margin:12px 0;color:#006979;font-weight:700}.primary{color:white;background:#007b8c}.note{font-size:.875rem;color:#516469}.home{color:#007180}footer{margin-top:20px;color:#516469;text-align:center;font-size:.85rem}img[alt]{font-size:.9rem}</style>`;
const wrap=(meta,body)=>`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="theme-color" content="#00A7B8">${meta}${style}</head><body><main class="shell"><header><a href="${APP_HOME}">لُگطة</a> <span class="note">كل شي قريب عليك</span></header>${body}<footer>لُگطة — كل اللي تدوّر عليه بمكان واحد</footer></main></body></html>`;
function landing(result,kind,id,head,origin=SITE) {
  const path='/'+kind+'/'+id, canonical=origin+path;
  if(result.status!==200) {
    const unavailable=result.status===503;
    const title=unavailable?'تعذّر تحميل المنشور حالياً':'هذا المنشور غير متاح';
    const reason=unavailable?'جرّب مرة أخرى بعد قليل.':result.status===410?'انتهت صلاحية المنشور أو لم يعد متاحاً.':'ربما حُذف المنشور أو الرابط غير صحيح.';
    return htmlResponse(wrap(`<title>${title} | لُگطة</title><meta name="robots" content="noindex,nofollow">`,`<section class="card body"><h1>${title}</h1><p>${reason}</p><a class="btn primary" href="${APP_HOME}">العودة إلى الرئيسية</a><a class="btn" href="${PLAY}">حمّل التطبيق من Google Play</a></section>`),result.status,head,unavailable?{'retry-after':'60'}:{});
  }
  const title=result.title+' | لُگطة';
  const summary=[result.price,result.city,result.description].filter(Boolean).join(' · ');
  const image=canonical+'/image';
  const ld={'@context':'https://schema.org','@type':kind==='p'?'Product':'Service',name:result.title,description:result.description||summary,url:canonical,...(result.image?{image:canonical+'/image'}:{}),...(result.numericPrice!==null&&result.priceCurrency?{offers:{'@type':'Offer',price:result.numericPrice,priceCurrency:result.priceCurrency,availability:'https://schema.org/InStock',url:canonical}}:{}),...(result.city?{areaServed:{'@type':'City',name:result.city}}:{})};
  const meta=`<title>${esc(title)}</title><meta name="description" content="${esc(summary)}"><link rel="canonical" href="${canonical}"><meta name="robots" content="index,follow"><script type="application/ld+json">${JSON.stringify(ld).replace(/</g,'\\u003c')}</script><meta property="og:type" content="${kind==='p'?'product':'website'}"><meta property="og:site_name" content="لُگطة"><meta property="og:locale" content="ar_IQ"><meta property="og:url" content="${canonical}"><meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${esc(summary)}">${result.image?`<meta property="og:image" content="${image}"><meta property="og:image:secure_url" content="${image}"><meta property="og:image:alt" content="${esc(result.title)}"><meta name="twitter:card" content="summary_large_image">`:'<meta name="twitter:card" content="summary">'}<meta name="twitter:title" content="${esc(title)}"><meta name="twitter:description" content="${esc(summary)}">`;
  // Render the same-origin image route; the user never sees storage tokens, paths or UIDs.
  const body=`<article class="card">${result.image?`<img class="hero" src="${path}/image" alt="${esc(result.title)}">`:'<div class="hero" style="display:grid;place-items:center">الصورة غير متوفرة</div>'}<div class="body"><span class="tag">${kind==='p'?'منتج':'خدمة'}</span><h1>${esc(result.title)}</h1><p class="price">${esc(result.price)}</p><p class="hint">المدينة: ${esc(result.city||'غير محددة')}</p><p class="description">${esc(result.description||'لا يوجد وصف إضافي')}</p><a class="btn primary" href="nbamarkt://${kind==='p'?'product':'service'}/${id}">افتح في التطبيق</a><a class="btn" href="${PLAY}">حمّل التطبيق من Google Play</a><p class="note">إذا كنت داخل فيسبوك ولم يفتح التطبيق، افتح الرابط في متصفح الهاتف ثم جرّب الزر مرة أخرى.</p><a class="home" href="${APP_HOME}">العودة إلى الرئيسية</a></div></article>`;
  return htmlResponse(wrap(meta,body),200,head);
}
async function renderImage(result,fetcher,head) {
  if(result.status!==200 || !result.image) return new Response(null,{status:result.status===200?404:result.status,headers});
  // No redirects; no arbitrary upstream; no cookies or auth. Strip all upstream headers
  // (including metadata) and only return supported raster images of bounded size.
  try {
    const r=await fetcher(result.image,{redirect:'error',headers:{accept:'image/jpeg,image/png,image/webp'},signal:AbortSignal.timeout(6000)});
    const type=r.headers.get('content-type')?.split(';')[0];
    const max=10*1024*1024;
    if(!r.ok||!['image/jpeg','image/png','image/webp'].includes(type)||Number(r.headers.get('content-length'))>max||!r.body) return new Response(null,{status:404,headers});
    // Limit size even if the upstream omits Content-Length.
    const reader=r.body.getReader(), chunks=[];
    let size=0;
    for(;;) {const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>max){await reader.cancel();return new Response(null,{status:404,headers});}chunks.push(value);}
    const bytes=new Uint8Array(size);let offset=0;for(const chunk of chunks){bytes.set(chunk,offset);offset+=chunk.byteLength;}
    const magicOk=(type==='image/jpeg'&&bytes[0]===0xff&&bytes[1]===0xd8&&bytes[2]===0xff)
      || (type==='image/png'&&bytes.length>=8&&[137,80,78,71,13,10,26,10].every((v,i)=>bytes[i]===v))
      || (type==='image/webp'&&bytes.length>=12&&String.fromCharCode(...bytes.slice(0,4))==='RIFF'&&String.fromCharCode(...bytes.slice(8,12))==='WEBP');
    if(!magicOk) return new Response(null,{status:404,headers});
    return new Response(head?null:bytes,{headers:{...headers,'content-type':type,'content-length':String(bytes.length),'content-security-policy':"default-src 'none'"}});
  } catch{return new Response(null,{status:503,headers});}
}
function assetlinks(env,head) {
  const sha=typeof env.LOQTA_PLAY_SHA256==='string'?env.LOQTA_PLAY_SHA256.trim().toUpperCase():'';
  if(!SHA.test(sha)||/^00(?::00){31}$/.test(sha)) return new Response(null,{status:503,headers});
  const body=JSON.stringify([{relation:['delegate_permission/common.handle_all_urls'],target:{namespace:'android_app',package_name:PACKAGE,sha256_cert_fingerprints:[sha]}}]);
  return new Response(head?null:body,{headers:{...headers,'content-type':'application/json; charset=utf-8'}});
}

// Dynamic sitemap: only public fields (title/expiry/stock) are read, with the
// same fail-closed rules as listing pages. Bounded pages per collection.
async function sitemap(env,fetcher,now,head){
  const project=env.LOQTA_FIREBASE_PROJECT;
  if(typeof project!=='string'||!PROJECT.test(project)) return new Response(null,{status:503,headers});
  const urls=[{loc:SITE+'/',priority:'1.0'}];
  for(const [kind,collection,titleField] of [['p','products','name'],['s','services','title']]){
    let pageToken='';
    for(let page=0;page<10;page++){
      const url=new URL('https://firestore.googleapis.com/v1/projects/'+project+'/databases/(default)/documents/'+collection);
      url.searchParams.set('pageSize','300');
      for(const f of [titleField,'expiresAt','isInStock']) url.searchParams.append('mask.fieldPaths',f);
      if(pageToken) url.searchParams.set('pageToken',pageToken);
      let body;
      try{
        const r=await fetcher(url.href,{redirect:'error',headers:{accept:'application/json'},signal:AbortSignal.timeout(6000)});
        if(!r.ok) return new Response(null,{status:503,headers});
        body=await r.json();
      }catch{return new Response(null,{status:503,headers});}
      for(const doc of body.documents??[]){
        const id=String(doc.name??'').split('/').pop();
        if(!ID.test(id)) continue;
        const f=Object.fromEntries(Object.entries(doc.fields??{}).map(([k,v])=>[k,value(v)]));
        if(typeof f[titleField]!=='string'||!f[titleField].trim()||f.isInStock===false) continue;
        if(f.expiresAt!==undefined&&f.expiresAt!==null){
          const expiry=Date.parse(f.expiresAt);
          if(!Number.isFinite(expiry)||expiry<=now) continue;
        }
        const lastmod=/^\d{4}-\d{2}-\d{2}T/.test(doc.updateTime??'')?`<lastmod>${esc(doc.updateTime.slice(0,10))}</lastmod>`:'';
        urls.push({loc:`${SITE}/${kind}/${id}`,lastmod,priority:'0.8'});
      }
      pageToken=body.nextPageToken??'';
      if(!pageToken) break;
    }
  }
  const xml='<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    +urls.map(u=>`<url><loc>${esc(u.loc)}</loc>${u.lastmod??''}<priority>${u.priority}</priority></url>`).join('\n')
    +'\n</urlset>\n';
  return new Response(head?null:xml,{headers:{...headers,'cache-control':'public, max-age=3600','content-type':'application/xml; charset=utf-8'}});
}
const robotsTxt='User-agent: *\nAllow: /\nDisallow: /p/*/image\nDisallow: /s/*/image\n\nSitemap: '+SITE+'/sitemap.xml\n';

export async function handle(request,env={},fetcher=globalThis.fetch,now=Date.now()) {
  const head=request.method==='HEAD';
  if(!head&&request.method!=='GET') return new Response(null,{status:405,headers:{...headers,allow:'GET, HEAD'}});
  const reqUrl=new URL(request.url);
  const path=reqUrl.pathname;
  if(path==='/.well-known/assetlinks.json') return assetlinks(env,head);
  if(path==='/sitemap.xml') return sitemap(env,fetcher,now,head);
  if(path==='/robots.txt') return new Response(head?null:robotsTxt,{headers:{...headers,'cache-control':'public, max-age=86400','content-type':'text/plain; charset=utf-8'}});
  const match=path.match(/^\/(p|s)\/([A-Za-z0-9_-]{1,128})(\/image)?$/);
  if(!match||!ID.test(match[2])) return landing({status:404},'p','invalid',head);
  const [,kind,id,img]=match;
  const result=await listing(kind,id,env,fetcher,now);
  // A named preview deployment may use its own canonical/OG URL for real crawler tests.
  // Never derive production OG URLs from an untrusted Host header.
  const preview=env.LOQTA_PREVIEW_ORIGIN;
  const origin=typeof preview==='string' && /^https:\/\/[a-z0-9-]+\.loqta-site\.pages\.dev$/.test(preview) && reqUrl.origin===preview ? preview : SITE;
  return img?renderImage(result,fetcher,head):landing(result,kind,id,head,origin);
}
