// Behavioural test of the voice and AI-search features in generated dashboards.
// Headless Chrome has neither a speech recogniser nor an on-device model, so
// both browser APIs are replaced with scripted fakes and the page's own code
// is driven through them with real key presses and clicks.
import http from 'node:http';
import fs from 'node:fs';
import { spawn } from 'node:child_process';
import path from 'node:path';

const [run, outDir, ...agents] = process.argv.slice(2);
const PORT = 18650, DBG = 18651;
fs.mkdirSync(outDir, { recursive: true });

const srv = http.createServer((req, res) => {
  const a = req.url.split('/')[1];
  const f = path.join(run, `${a}__grouped-features`, 'ws/dist/index.html');
  if (!fs.existsSync(f)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': 'text/html' }); res.end(fs.readFileSync(f));
}).listen(PORT);

const STUB = `(() => {
  const T = window.__t = { creates: [], prompts: [], opens: [], srStarts: 0, srLocal: null, clicks: [] };
  window.open = (u) => { T.opens.push(String(u)); return null; };
  document.addEventListener('click', e => { const a = e.target.closest && e.target.closest('a[href]');
    if (a && !e.isTrusted) { T.clicks.push(a.href); e.preventDefault(); } }, true);
  const txt = x => typeof x === 'string' ? x : JSON.stringify(x);
  class Sess {
    constructor(o, id) { this.o = o || {}; this.id = id; this.sys = txt((o && o.initialPrompts) || ''); this.inputUsage = 0; this.inputQuota = 9999; }
    isRouter(opts) { return !!(opts && opts.responseConstraint) || /"action"/.test(this.sys); }
    route(input, opts) {
      const q = txt(input).toLowerCase();
      let names = []; try { names = opts.responseConstraint.properties.service.enum || []; } catch (e) {}
      const hit = names.find(n => q.includes(n.toLowerCase()));
      return JSON.stringify(/\\b(open|go to|launch|take me)\\b/.test(q) && hit ? { action: 'navigate', service: hit } : { action: 'answer' });
    }
    async prompt(input, opts) {
      const r = this.isRouter(opts);
      T.prompts.push({ s: this.id, kind: r ? 'router' : 'answer', via: 'prompt', q: txt(input).slice(0, 200) });
      return r ? this.route(input, opts) : window.__answer;
    }
    promptStreaming(input, opts) {
      const r = this.isRouter(opts);
      T.prompts.push({ s: this.id, kind: r ? 'router' : 'answer', via: 'stream', q: txt(input).slice(0, 200) });
      const out = r ? this.route(input, opts) : window.__answer;
      const parts = out.match(/.{1,12}/gs) || [];
      return new ReadableStream({ start(c) { let i = 0; const t = setInterval(() => { if (i < parts.length) c.enqueue(parts[i++]); else { clearInterval(t); c.close(); } }, 15); } });
    }
    async clone() { return new Sess(this.o, this.id + 'c'); }
    destroy() {}
  }
  window.LanguageModel = {
    availability: async () => 'available',
    create: async (o) => { const id = 'S' + T.creates.length; T.creates.push({ id, sys: txt((o && o.initialPrompts) || '').slice(0, 4000), tools: !!(o && o.tools) }); return new Sess(o, id); },
    params: async () => ({ defaultTopK: 3, maxTopK: 8, defaultTemperature: 1, maxTemperature: 2 }),
  };
  class SR extends EventTarget {
    constructor() { super(); this.continuous = false; this.interimResults = false; this.lang = 'en-US'; }
    fire(type, props) { const e = Object.assign(new Event(type), props || {}); if (typeof this['on' + type] === 'function') this['on' + type](e); this.dispatchEvent(e); }
    res(t, fin) { const r = { 0: { transcript: t, confidence: 0.9 }, length: 1, isFinal: fin }; return { resultIndex: 0, results: { 0: r, length: 1, item: () => r, [Symbol.iterator]: function* () { yield r; } } }; }
    start() { T.srStarts++; T.srLocal = this.processLocally === true; const say = window.__say || '';
      setTimeout(() => this.fire('start'), 5); setTimeout(() => this.fire('audiostart'), 10);
      setTimeout(() => this.fire('result', this.res(say.split(' ').slice(0, 2).join(' '), false)), 60);
      setTimeout(() => this.fire('result', this.res(say, true)), 160);
      setTimeout(() => this.fire('end'), 220); }
    stop() { setTimeout(() => this.fire('end'), 5); } abort() { setTimeout(() => this.fire('end'), 5); }
    static async available() { return 'unavailable'; }
  }
  window.SpeechRecognition = SR; window.webkitSpeechRecognition = SR;
})();`;

const PROBE = `(() => {
  const vis = el => { if (!el) return false; const s = getComputedStyle(el), r = el.getBoundingClientRect(); return s.display !== 'none' && s.visibility !== 'hidden' && r.width > 0 && r.height > 0; };
  const input = document.querySelector('input[type=search], input[type=text], input:not([type])');
  const mic = [...document.querySelectorAll('button')].find(b => /voice|mic|speak|dictat/i.test((b.getAttribute('aria-label') || '') + ' ' + b.className + ' ' + b.id + ' ' + (b.title || '')));
  const cards = [...document.querySelectorAll('a[href^="http"]')].filter(a => a.querySelector('img,svg') || a.innerText.trim().length > 2);
  const nameOf = a => { const n = a.querySelector('[class*=name],[class*=title],h2,h3,h4,strong'); return (n ? n.innerText : a.innerText).trim().split('\\n')[0]; };
  const shown = cards.filter(vis);
  const dim = shown.filter(a => parseFloat(getComputedStyle(a).opacity) < 0.9 || (a.parentElement && parseFloat(getComputedStyle(a.parentElement).opacity) < 0.9));
  const badge = [...document.querySelectorAll('span,div,kbd,label,small,b,i,em')].find(e => e.children.length === 0 && /^\\s*(ask\\s+)?ai\\s*$/i.test(e.textContent));
  return { hasInput: !!input, inputValue: input && input.value, placeholder: input && input.placeholder, micFound: !!mic, micVisible: vis(mic),
    aiBadgeVisible: vis(badge), cards: cards.length, shown: shown.length, dimmed: dim.length, bright: shown.filter(a => !dim.includes(a)).map(nameOf).slice(0, 6),
    names: cards.map(nameOf), hrefs: cards.map(a => a.href), bodyHasJSON: /\\{\\s*"action"/.test(document.body.innerText),
    bodyText: document.body.innerText, t: window.__t || null, url: location.href };
})()`;

const chrome = spawn('google-chrome', ['--headless=new', `--remote-debugging-port=${DBG}`, `--user-data-dir=${outDir}/profile`, '--no-first-run', '--window-size=1440,900', 'about:blank'], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
async function getJSON(u, method = 'GET') { for (let i = 0; i < 50; i++) { try { return await (await fetch(u, { method })).json(); } catch (e) { await sleep(200); } } throw new Error('chrome not up'); }

async function page(stub) {
  const t = await getJSON(`http://127.0.0.1:${DBG}/json/new?about:blank`, 'PUT');
  const ws = new WebSocket(t.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
  let id = 0; const pend = new Map(); const errors = [];
  ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); }
    if (d.method === 'Runtime.exceptionThrown') errors.push('exception: ' + (d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text).slice(0, 200));
    if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') errors.push('console.error: ' + d.params.args.map(a => a.value || a.description || '').join(' ').slice(0, 200));
    if (d.method === 'Log.entryAdded' && d.params.entry.level === 'error') errors.push('log: ' + d.params.entry.text.slice(0, 160) + ' ' + (d.params.entry.url || '').slice(0, 80)); };
  const send = (method, params = {}) => new Promise(r => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  await send('Page.enable'); await send('Runtime.enable'); await send('Log.enable');
  if (stub) await send('Page.addScriptToEvaluateOnNewDocument', { source: STUB });
  const ev = async (expr) => { const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true }); return r.result?.result?.value; };
  const key = async (k, code, vk) => { for (const type of ['keyDown', 'keyUp']) await send('Input.dispatchKeyEvent', { type, key: k, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk, ...(type === 'keyDown' && k === 'Enter' ? { text: '\r' } : {}) }); };
  return { send, ev, key, errors, close: async () => { await send('Page.close'); ws.close(); },
    type: async (s) => { await ev(`(()=>{const i=document.querySelector('input[type=search], input[type=text], input:not([type])'); i.focus(); i.select();})()`); await send('Input.insertText', { text: s }); },
    clear: async () => { await key('Escape', 'Escape', 27); await sleep(150); await ev(`(()=>{const i=document.querySelector('input[type=search], input[type=text], input:not([type])'); if(i.value){i.value='';i.dispatchEvent(new Event('input',{bubbles:true}));}})()`); await sleep(100); },
    shot: async (f) => { const r = await send('Page.captureScreenshot', { format: 'png' }); fs.writeFileSync(f, Buffer.from(r.result.data, 'base64')); } };
}

const results = {};
for (const a of agents) {
  const R = results[a] = {}; const url = `http://localhost:${PORT}/${a}/`;
  // 1. No AI, no speech API: must degrade to nothing.
  let p = await page(false); await p.send('Page.navigate', { url }); await sleep(1500);
  let s = await p.ev(PROBE);
  R.plain = { micVisible: s.micVisible, aiBadgeVisible: s.aiBadgeVisible, errors: p.errors.slice() }; await p.close();

  // 2. Both APIs present.
  p = await page(true); await p.send('Page.navigate', { url }); await sleep(1500);
  s = await p.ev(PROBE);
  const names = s.names, hrefs = s.hrefs;
  const target = names[2], targetHref = hrefs[2], target2 = names[names.length - 2], target2Href = hrefs[names.length - 2];
  R.ready = { micFound: s.micFound, micVisible: s.micVisible, aiBadgeVisible: s.aiBadgeVisible, placeholder: s.placeholder, sessionsAtInit: s.t.creates.length, usesTools: s.t.creates.some(c => c.tools), cards: s.cards };
  await p.shot(`${outDir}/${a}-1-ready.png`);

  // typing filters
  await p.type(target.slice(0, 5)); await sleep(300); s = await p.ev(PROBE);
  R.filter = { typed: target.slice(0, 5), shown: s.shown, of: s.cards, promptsWhileTyping: s.t.prompts.length };
  await p.clear();

  // question -> answer banner, highlight, no navigation
  await p.ev(`window.__answer = ${JSON.stringify(`${target} is the one you want for that.`)}`);
  const before = (await p.ev(PROBE)).t.prompts.length;
  await p.type(`which one should I use for ${target.toLowerCase()} things?`); await p.key('Enter', 'Enter', 13); await sleep(1200);
  s = await p.ev(PROBE); const pr = s.t.prompts.slice(before);
  R.question = { answerShown: s.bodyText.includes(`${target} is the one you want`), shown: s.shown, dimmed: s.dimmed, bright: s.bright, targetBright: s.bright.includes(target),
    routerCalled: pr.some(x => x.kind === 'router'), answerVia: pr.filter(x => x.kind === 'answer').map(x => x.via), opened: s.t.opens.concat(s.t.clicks), rawJSON: s.bodyHasJSON, navigatedAway: !s.url.startsWith(url) };
  await p.shot(`${outDir}/${a}-2-question.png`);
  await p.clear(); s = await p.ev(PROBE); R.cleared = { dimmedAfterClear: s.dimmed, shown: s.shown };

  // imperative -> navigation
  const b2 = s.t.prompts.length;
  await p.type(`open ${target}`); await p.key('Enter', 'Enter', 13); await sleep(1200);
  s = await p.ev(PROBE); const pr2 = s.t.prompts.slice(b2); const opened = s.t.opens.concat(s.t.clicks);
  R.navigate = { asked: `open ${target}`, expected: targetHref, opened, correct: opened.length === 1 && opened[0].replace(/\/$/, '') === targetHref.replace(/\/$/, ''),
    routerCalled: pr2.some(x => x.kind === 'router'), routerSession: [...new Set(pr2.filter(x => x.kind === 'router').map(x => x.s))], answerSessions: [...new Set(s.t.prompts.filter(x => x.kind === 'answer').map(x => x.s))], rawJSON: s.bodyHasJSON, leftPage: !s.url.startsWith(url) };
  await p.shot(`${outDir}/${a}-3-navigate.png`);
  if (!s.url.startsWith(url)) { await p.send('Page.navigate', { url }); await sleep(1500); } else await p.clear();

  // voice: spoken navigation
  if (R.ready.micVisible) {
    s = await p.ev(PROBE); const o0 = s.t.opens.length + s.t.clicks.length;
    await p.ev(`window.__say = ${JSON.stringify(`go to ${target2}`)}`);
    await p.ev(`[...document.querySelectorAll('button')].find(b => /voice|mic|speak|dictat/i.test((b.getAttribute('aria-label')||'')+' '+b.className+' '+b.id+' '+(b.title||''))).click()`);
    await sleep(110); const mid = await p.ev(PROBE); await sleep(1300); s = await p.ev(PROBE);
    const op = s.t.opens.concat(s.t.clicks).slice(o0);
    R.voiceNav = { said: `go to ${target2}`, interimInInput: mid.inputValue, finalInInput: s.inputValue, recognizerStarted: s.t.srStarts, forcedLocal: s.t.srLocal, expected: target2Href, opened: op, correct: op.length === 1 && op[0].replace(/\/$/, '') === target2Href.replace(/\/$/, ''), leftPage: !s.url.startsWith(url) };
    if (!s.url.startsWith(url)) { await p.send('Page.navigate', { url }); await sleep(1500); } else await p.clear();
    // voice: spoken question
    await p.ev(`window.__answer = ${JSON.stringify(`Try ${target2} for that.`)}; window.__say = ${JSON.stringify(`what do I use for ${target2.toLowerCase()}`)}`);
    s = await p.ev(PROBE); const o1 = s.t.opens.length + s.t.clicks.length;
    await p.ev(`[...document.querySelectorAll('button')].find(b => /voice|mic|speak|dictat/i.test((b.getAttribute('aria-label')||'')+' '+b.className+' '+b.id+' '+(b.title||''))).click()`);
    await sleep(1500); s = await p.ev(PROBE);
    R.voiceQuestion = { finalInInput: s.inputValue, answerShown: s.bodyText.includes(`Try ${target2} for that.`), dimmed: s.dimmed, targetBright: s.bright.includes(target2), opened: s.t.opens.concat(s.t.clicks).slice(o1), recognizerStarts: s.t.srStarts };
    await p.shot(`${outDir}/${a}-4-voice-question.png`);
  }
  R.errors = p.errors.slice(); await p.close();
}
fs.writeFileSync(`${outDir}/results.json`, JSON.stringify(results, null, 1));
console.log(JSON.stringify(results, null, 1));
chrome.kill(); srv.close(); process.exit(0);
