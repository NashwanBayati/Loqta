import test from 'node:test';
import assert from 'node:assert/strict';
import {handle,SITE,PACKAGE} from '../src/handler.js';
const env={LOQTA_FIREBASE_PROJECT:'loqta-test-public'};
const now=Date.parse('2026-12-26T00:00:00Z');
const id='AbC123_test';
const collection='products';
const img='https://firebasestorage.googleapis.com/v0/b/loqta-test-public.firebasestorage.app/o/products%2FsellerSecret%2FAbC123_test%2Fphoto.jpg?alt=media&token=secret';
const str=stringValue=>({stringValue}), num=integerValue=>({integerValue:String(integerValue)});
const product={id:str(id),name:str('سيارة <script>alert("x")</script>'),description:str('هاتف 07701234567 وإيميل demo@example.com. وصف للإعلان'),price:num(1200000),currency:str('IQD'),city:str('بغداد'),imageUrl:str(img),expiresAt:{timestampValue:'2027-01-01T00:00:00Z'},isInStock:{booleanValue:true},sellerId:str('sellerSecret'),locationLat:{doubleValue:31.11111},contact:str('123456789')};
const service={id:str(id),title:str('مهندس مدني'),description:str('خدمة هندسية'),salary:str('١٥٠ USD'),city:str('الموصل'),images:{arrayValue:{values:[str(img.replace('products%2F','services%2F'))]}},ownerId:str('sellerSecret'),contact:str('123456789')};
function fake(fields,kind=collection,fetches=[]) {
  return async (u,opts)=>{
    fetches.push(u);
    assert.ok(!opts.headers.authorization);
    if(u.startsWith('https://firebasestorage.googleapis.com')) {
      assert.ok(!u.includes('token='));
      return new Response(new Uint8Array([0xff,0xd8,0xff,0xd9]),{headers:{'content-type':'image/jpeg','x-goog-meta-private':'secret'}});
    }
    const url=new URL(u);
    assert.equal(url.hostname,'firestore.googleapis.com');
    assert.equal(url.pathname,`/v1/projects/loqta-test-public/databases/(default)/documents/${kind}/${id}`);
    const mask=url.searchParams.getAll('mask.fieldPaths');
    for(const field of ['sellerId','ownerId','contact','locationLat','locationLng','savedBy','likedBy','age']) assert.ok(!mask.includes(field));
    return Response.json({name:`projects/loqta-test-public/databases/(default)/documents/${kind}/${id}`,fields});
  };
}
const call=(path,fakeFetch,options={},vars=env)=>handle(new Request(SITE+path,options),vars,fakeFetch,now);
test('product: crawler-safe SSR OG, product fallback, public details, canonical path and escaping',async()=>{
  const r=await call('/p/'+id+'?fbclid=tracking',fake(product),{headers:{'user-agent':'facebookexternalhit/1.1'}});
  assert.equal(r.status,200);
  const html=await r.text();
  for(const s of ['https://nashwanbayati.github.io/Loqta/','og:title','og:description','og:image','بغداد','دينار عراقي','nbamarkt://product/'+id,PACKAGE,SITE+'/p/'+id+'/image','&lt;script&gt;']) assert.ok(html.includes(s),s);
  for(const s of ['<script>', 'sellerSecret','locationLat','07701234567','demo@example.com','token=','fbclid','iq.lakta.app']) assert.ok(!html.includes(s),s);
  assert.equal(r.headers.get('cache-control'),'no-store');
});
test('service: WhatsApp SSR matches source salary and service fallback',async()=>{
  const r=await call('/s/'+id,fake(service,'services'),{headers:{'user-agent':'WhatsApp/2'}});
  assert.equal(r.status,200);const h=await r.text();
  for(const s of ['مهندس مدني','الموصل','دولار أمريكي','nbamarkt://service/'+id]) assert.ok(h.includes(s));
});
test('deleted and inaccessible documents never expose old fields',async()=>{
  for(const code of [404,403]) {
    const r=await call('/p/'+id,async()=>new Response(JSON.stringify(product),{status:code}));
    assert.equal(r.status,404);const h=await r.text();
    assert.ok(h.includes('العودة إلى الرئيسية'));assert.ok(!h.includes(product.name.stringValue));
  }
});
test('expired, out-of-stock, malformed date and wrong document ids fail closed',async()=>{
  for(const [fields,status] of [[{...product,expiresAt:{timestampValue:'2026-12-25T00:00:00Z'}},410],[{...product,isInStock:{booleanValue:false}},410],[{...product,expiresAt:str('not-a-date')},404],[{...product,id:str('another')},404]]) {
    const r=await call('/p/'+id,fake(fields));
    assert.equal(r.status,status);assert.ok(!(await r.text()).includes('og:image'));
  }
});
test('no project config or failed upstream returns 503, not false listing',async()=>{
  for(const r of [await call('/p/'+id,()=>assert.fail('unexpected fetch'),{},{}),await call('/p/'+id,()=>{throw Error('offline');})]){
    assert.equal(r.status,503);assert.ok((await r.text()).includes('تعذّر تحميل المنشور'));
  }
});
test('reject malformed route and methods without fetching',async()=>{
  for(const path of ['/s/a%2Fb','/p/!bad','/p/a/b','/p/']) assert.equal((await call(path,()=>assert.fail('no fetch'))).status,404);
  assert.equal((await call('/p/'+id,()=>assert.fail('no fetch'),{method:'POST'})).status,405);
});
test('restrict image references to public listing path and proxy bytes, no token or private headers',async()=>{
  const fetches=[];const r=await call('/p/'+id+'/image',fake(product,collection,fetches));
  assert.equal(r.status,200);assert.equal(r.headers.get('content-type'),'image/jpeg');assert.equal(r.headers.get('x-goog-meta-private'),null);assert.equal((await r.arrayBuffer()).byteLength,4);assert.equal(fetches.length,2);
  for(const raw of ['javascript:evil','https://evil.example/track.jpg',img.replace('products%2F','chat_images%2F'),img.replace(id,'different')]) {
    const bad={...product,imageUrl:str(raw)};
    const h=await (await call('/p/'+id,fake(bad))).text();
    assert.ok(!h.includes('og:image'));assert.ok(h.includes('الصورة غير متوفرة'));
    assert.equal((await call('/p/'+id+'/image',fake(bad))).status,404);
  }
});
test('image endpoint rechecks expiration; head returns empty body',async()=>{
  assert.equal((await call('/p/'+id+'/image',fake({...product,expiresAt:{timestampValue:'2026-01-01T00:00:00Z'}}))).status,410);
  const r=await call('/p/'+id,fake(product),{method:'HEAD'});assert.equal(r.status,200);assert.equal(await r.text(),'');
});
test('assetlinks unavailable until supplied certificate; correct package and media type',async()=>{
  const path='/.well-known/assetlinks.json';
  for(const sha of [undefined,'FINGERPRINT_PLACEHOLDER',Array(32).fill('00').join(':')]) assert.equal((await call(path,()=>assert.fail('no fetch'),{},{...env,LOQTA_PLAY_SHA256:sha})).status,503);
  // This is a deliberately synthetic test fingerprint; never deploy or recommend it.
  const testSha=Array.from({length:32},(_,i)=>i.toString(16).padStart(2,'0').toUpperCase()).join(':');
  const r=await call(path,()=>assert.fail('no fetch'),{},{...env,LOQTA_PLAY_SHA256:testSha});
  assert.equal(r.status,200);assert.match(r.headers.get('content-type'),/^application\/json/);
  const [link]=await r.json();assert.equal(link.target.package_name,PACKAGE);assert.deepEqual(link.target.sha256_cert_fingerprints,[testSha]);
});
test('canonical production, explicitly pinned preview URL only',async()=>{
  const preview='https://qa-deeplinks.loqta-site.pages.dev';
  const p='/p/'+id;
  const r=await handle(new Request(preview+p),{...env,LOQTA_PREVIEW_ORIGIN:preview},fake(product),now);
  assert.ok((await r.text()).includes(preview+p+'/image'));
  const forged=await handle(new Request('https://evil.example'+p),{...env,LOQTA_PREVIEW_ORIGIN:'https://evil.example'},fake(product),now);
  assert.ok((await forged.text()).includes(SITE+p+'/image'));
});
test('configured verified public Play signing certificate matches association artifact',async()=>{
  const {readFile}=await import('node:fs/promises');
  const expected=JSON.parse(await readFile(new URL('../verified-assetlinks.json',import.meta.url),'utf8'));
  const r=await call('/.well-known/assetlinks.json',()=>assert.fail('no fetch'),{},{...env,LOQTA_PLAY_SHA256:'54:DC:AD:7D:16:00:9B:49:17:77:8B:42:6B:08:1C:C9:03:51:64:47:9D:CE:67:12:88:BE:39:77:D1:E8:B1:30'});
  assert.equal(r.status,200);assert.deepEqual(await r.json(),expected);
});

test('original schema legacy null/string date, service plain IQD salary, and missing service ID', async()=>{
  for (const fields of [
    {...product,expiresAt:{nullValue:null}},
    {...product,expiresAt:str('2027-01-01T00:00:00Z')},
  ]) assert.equal((await call('/p/'+id,fake(fields))).status,200);
  assert.equal((await call('/p/'+id,fake({...product,expiresAt:str('2026-05-31T13:05:30.532023')}))).status,410);
  const {'id':_ignored,...legacyService}=service;
  const html=await (await call('/s/'+id,fake({...legacyService,salary:str('٢٥٬٠٠٠')},'services'))).text();
  assert.ok(html.includes('دينار عراقي'));
  assert.ok(!html.includes('دولار أمريكي'));
});

test('unknown legacy city/address is not exposed outside app',async()=>{
 const html=await (await call('/p/'+id,fake({...product,city:str('House 14, private lane')}))).text();
 assert.ok(html.includes('غير محددة'));assert.ok(!html.includes('private lane'));
});

test('legacy decimal-comma price is not mistaken for dollars or rounded',async()=>{
 const html=await (await call('/p/'+id,fake({...product,price:str('10,5')}))).text();
 assert.ok(html.includes('دينار عراقي'));assert.ok(html.includes(new Intl.NumberFormat('ar-IQ',{maximumFractionDigits:2}).format(10.5)));
});

test('product page carries JSON-LD Product with offer and twitter meta',async()=>{
  const r=await call('/p/'+id,fake(product));
  const html=await r.text();
  assert.ok(html.includes('application/ld+json'));
  assert.ok(html.includes('"@type":"Product"'));
  assert.ok(html.includes('"price":1200000'));
  assert.ok(html.includes('"priceCurrency":"IQD"'));
  assert.ok(html.includes('twitter:title'));
  assert.ok(html.includes('og:type" content="product"'));
  assert.ok(!html.includes('<script>alert'));
});
test('sitemap lists only public active listings plus homepage',async()=>{
  const doc=(kind,docId,fields)=>({name:`projects/loqta-test-public/databases/(default)/documents/${kind}/${docId}`,fields,updateTime:'2026-12-20T10:00:00Z'});
  const fetcher=async(u)=>{
    const url=new URL(u);
    assert.ok(url.searchParams.getAll('mask.fieldPaths').every(f=>['name','title','expiresAt','isInStock'].includes(f)));
    if(url.pathname.endsWith('/products')) return Response.json({documents:[
      doc('products','good1',{name:str('سيارة'),expiresAt:{timestampValue:'2027-06-01T00:00:00Z'},isInStock:{booleanValue:true}}),
      doc('products','expired1',{name:str('منتهي'),expiresAt:{timestampValue:'2026-01-01T00:00:00Z'}}),
      doc('products','sold1',{name:str('مباع'),isInStock:{booleanValue:false}}),
    ]});
    return Response.json({documents:[doc('services','svc1',{title:str('خدمة')})]});
  };
  const r=await call('/sitemap.xml',fetcher);
  assert.equal(r.status,200);
  assert.match(r.headers.get('content-type'),/application\/xml/);
  const xml=await r.text();
  for(const s of [SITE+'/',SITE+'/p/good1',SITE+'/s/svc1','<lastmod>2026-12-20</lastmod>']) assert.ok(xml.includes(s),s);
  for(const s of ['expired1','sold1']) assert.ok(!xml.includes(s),s);
});
test('robots.txt allows indexing and points at sitemap',async()=>{
  const r=await call('/robots.txt',async()=>assert.fail('unexpected fetch'));
  assert.equal(r.status,200);
  const txt=await r.text();
  assert.ok(txt.includes('Allow: /'));
  assert.ok(txt.includes('Sitemap: '+SITE+'/sitemap.xml'));
});
