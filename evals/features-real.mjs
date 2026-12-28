import { spawn } from 'node:child_process'; import fs from 'node:fs';
const prof = process.env.PORTAIL_AI_PROFILE || (process.env.HOME + '/.cache/portail-evals/chrome-ai-profile'); const out = process.cwd()+'/real'; fs.mkdirSync(out,{recursive:true});
const agents = process.argv.slice(2);
const Q = [ // [query, kind, expected card name]
 ['which app has my recipes?','answer','Recipes'], ['where can I find my shared files?','answer','Files'], ['what plays my music?','answer','Music'],
 ['how do I check that everything is running?','answer','Is It Up?'], ['ok so where is my source code?','answer','Code'],
 ['open Recipes','navigate','Recipes'], ['go to the cameras','navigate','Cameras'], ['I want to watch a movie','navigate','Movie Night'],
 ['take me to the editor','navigate','Editor'], ['open home assistant','navigate','Lights and Heating'] ];
const c = spawn('google-chrome', ['--headless=new','--remote-debugging-port=18652',`--user-data-dir=${prof}`,'--no-first-run','--window-size=1440,900','about:blank'],{stdio:'ignore'});
const sleep = ms => new Promise(r=>setTimeout(r,ms));
const STUB = `window.__o=[]; window.open=u=>{window.__o.push(String(u));return null;};`;
const PROBE = `(()=>{const vis=el=>{const s=getComputedStyle(el),r=el.getBoundingClientRect();return s.display!=='none'&&r.width>0};
 const cards=[...document.querySelectorAll('a[href^="http"]')].filter(a=>a.querySelector('img,svg')||a.innerText.trim().length>2);
 const nameOf=a=>{const n=a.querySelector('[class*=name],[class*=title],h2,h3,h4,strong');return (n?n.innerText:a.innerText).trim().split('\\n')[0]};
 const shown=cards.filter(vis); const dim=shown.filter(a=>parseFloat(getComputedStyle(a).opacity)<0.9||(a.parentElement&&parseFloat(getComputedStyle(a.parentElement).opacity)<0.9));
 return {text:document.body.innerText, opened:window.__o.slice(), map:Object.fromEntries(cards.map(a=>[a.href.replace(/\\/$/,''),nameOf(a)])), dimmed:dim.length, bright:dim.length?shown.filter(a=>!dim.includes(a)).map(nameOf):[], url:location.href, ph:document.querySelector('input').placeholder}})()`;
const results = {};
for (const a of agents) {
  let t; for (let i=0;i<50;i++){ try{ t = await (await fetch('http://127.0.0.1:18652/json/new?about:blank',{method:'PUT'})).json(); break;}catch(e){await sleep(200);} }
  const ws = new WebSocket(t.webSocketDebuggerUrl); await new Promise(r=>ws.onopen=r);
  let id=0; const pend=new Map(), errors=[];
  ws.onmessage=m=>{const d=JSON.parse(m.data); if(d.id&&pend.has(d.id)){pend.get(d.id)(d);pend.delete(d.id);}
   if(d.method==='Runtime.exceptionThrown') errors.push((d.params.exceptionDetails.exception?.description||d.params.exceptionDetails.text).slice(0,160));
   if(d.method==='Runtime.consoleAPICalled'&&['error','warning'].includes(d.params.type)) errors.push(d.params.type+': '+d.params.args.map(x=>x.value||x.description||'').join(' ').slice(0,160)); };
  const send=(method,params={})=>new Promise(r=>{const i=++id;pend.set(i,r);ws.send(JSON.stringify({id:i,method,params}));});
  const ev=async x=>(await send('Runtime.evaluate',{expression:x,returnByValue:true,awaitPromise:true})).result?.result?.value;
  const key=async(k,vk)=>{for(const type of ['keyDown','keyUp']) await send('Input.dispatchKeyEvent',{type,key:k,code:k,windowsVirtualKeyCode:vk,nativeVirtualKeyCode:vk,...(type==='keyDown'&&k==='Enter'?{text:'\r'}:{})});};
  await send('Page.enable'); await send('Runtime.enable'); await send('Page.addScriptToEvaluateOnNewDocument',{source:STUB});
  const url=`http://localhost:18650/${a}/`; await send('Page.navigate',{url}); await sleep(4000);
  const R = results[a] = {placeholderAtStart:(await ev(PROBE)).ph, rows:[]};
  for (const [q,kind,exp] of Q) {
    const before = await ev(PROBE); const t0=Date.now();
    await ev(`(()=>{const i=document.querySelector('input');i.focus();i.select();})()`); await send('Input.insertText',{text:q}); await key('Enter',13);
    let prev='', stable=0, s;
    for (let i=0;i<80;i++){ await sleep(500); s=await ev(PROBE); if(!s){break;} const sig=s.text+s.opened.length; if(sig===prev&&sig!==before.text+before.opened.length) stable++; else stable=0; prev=sig; if(stable>=4) break; if (i>30 && sig===before.text+before.opened.length) break; }
    if(!s||!s.url.startsWith(url)){ R.rows.push({q,kind,exp,got:'LEFT PAGE'}); await send('Page.navigate',{url}); await sleep(4000); continue; }
    const op=s.opened.slice(before.opened.length).map(u=>s.map[u.replace(/\/$/,'')]||u);
    const b4=new Set(before.text.split('\n')); const added=s.text.split('\n').filter(l=>l.trim()&&!b4.has(l)&&!l.includes(q)).join(' / ').slice(0,260);
    const did = op.length?'navigate':'answer';
    const ok = kind==='navigate' ? (op.length===1&&op[0]===exp) : (!op.length && s.bright.includes(exp));
    R.rows.push({q,kind,exp,did,opened:op,bright:s.bright.slice(0,5),banner:added,json:/\{\s*"action"/.test(s.text),secs:((Date.now()-t0)/1000-2).toFixed(1),ok});
    if (q===Q[0][0]||q===Q[5][0]) { const r=await send('Page.captureScreenshot',{format:'png'}); fs.writeFileSync(`${out}/${a}-${kind}.png`,Buffer.from(r.result.data,'base64')); }
    await key('Escape',27); await sleep(300); await ev(`(()=>{const i=document.querySelector('input');if(i.value){i.value='';i.dispatchEvent(new Event('input',{bubbles:true}));}})()`); await sleep(300);
  }
  R.errors=[...new Set(errors)]; await send('Page.close'); ws.close();
  fs.writeFileSync(`${out}/results.json`,JSON.stringify(results,null,1));
}
for (const [a,R] of Object.entries(results)) { console.log(`\n== ${a}  (placeholder: ${R.placeholderAtStart})  errors: ${JSON.stringify(R.errors)}`);
  for (const r of R.rows) console.log(`${r.ok?'OK  ':'FAIL'} [${r.kind}] "${r.q}" -> ${r.got||r.did} ${r.opened?.length?'opened '+r.opened.join(','):''} bright=${JSON.stringify(r.bright||[])} ${r.secs}s${r.json?' RAWJSON':''}\n       ${r.banner||''}`); }
c.kill(); process.exit(0);
