'use strict';
const $ = s => document.querySelector(s);
const ST = 'videos';
let db, items = [], cur = null, curUrl = null, sheetItem = null, deferred = null;

/* ---------- IndexedDB ---------- */
const openDB = () => new Promise((ok, no) => {
  const r = indexedDB.open('offline-player', 1);
  r.onupgradeneeded = () => r.result.createObjectStore(ST, { keyPath: 'id' });
  r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error);
});
const rq = r => new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
const os = m => db.transaction(ST, m).objectStore(ST);
const dbAll = () => rq(os('readonly').getAll());
const dbPut = v => rq(os('readwrite').put(v));
const dbDel = id => rq(os('readwrite').delete(id));

/* ---------- Helpers ---------- */
const bn = n => String(n).replace(/\d/g, d => '০১২৩৪৫৬৭৮৯'[d]);
const fmt = s => { s = Math.max(0, Math.floor(s || 0)); const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = s % 60;
  return (h ? h + ':' + String(m).padStart(2, '0') : m) + ':' + String(x).padStart(2, '0'); };
const size = b => b > 1e9 ? (b / 1e9).toFixed(2) + ' GB' : (b / 1e6).toFixed(1) + ' MB';
const esc = s => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
let tt; const toast = m => { const t = $('#toast'); t.textContent = m; t.hidden = false; clearTimeout(tt); tt = setTimeout(() => t.hidden = true, 2600); };

function meta(blob, knownDur) {
  return new Promise(res => {
    const v = document.createElement('video'), u = URL.createObjectURL(blob); let done = false;
    v.muted = true; v.playsInline = true; v.preload = 'metadata'; v.src = u;
    const fin = t => { if (done) return; done = true; URL.revokeObjectURL(u);
      const d = isFinite(v.duration) && v.duration > 0 ? v.duration : (knownDur || 0); res({ duration: d, thumb: t || '' }); };
    v.onloadedmetadata = () => { v.currentTime = isFinite(v.duration) ? Math.min(1, v.duration / 4) : 0.1; };
    v.onseeked = () => { try { const c = document.createElement('canvas'); c.width = 320;
      c.height = Math.round(320 * (v.videoHeight || 180) / (v.videoWidth || 320));
      c.getContext('2d').drawImage(v, 0, 0, c.width, c.height); fin(c.toDataURL('image/jpeg', .7)); } catch { fin(); } };
    v.onerror = () => fin(); setTimeout(() => fin(), 8000);
  });
}

/* ---------- Library ---------- */
async function addBlob(blob, name, dur) {
  const m = await meta(blob, dur);
  await dbPut({ id: crypto.randomUUID(), name, size: blob.size, type: blob.type || 'video/mp4', blob,
    duration: m.duration, thumb: m.thumb, added: Date.now(), pos: 0 });
}
async function load() { items = await dbAll(); render(); storage(); }

function render() {
  const q = $('#search').value.trim().toLowerCase(), s = $('#sort').value;
  let l = items.filter(i => i.name.toLowerCase().includes(q));
  l.sort((a, b) => s === 'name' ? a.name.localeCompare(b.name) : s === 'size' ? b.size - a.size : b.added - a.added);
  $('#empty').hidden = items.length > 0;
  $('#grid').innerHTML = l.map(i => `
    <article class="card" data-id="${i.id}">
      <button class="thumb" data-play="${i.id}" style="background-image:url('${i.thumb}')" aria-label="${esc(i.name)} চালান">
        <span class="dur">${fmt(i.duration)}</span>
        <span class="prog" style="width:${i.duration ? Math.min(100, i.pos / i.duration * 100) : 0}%"></span>
      </button>
      <div class="meta"><div><div class="nm">${esc(i.name)}</div><div class="sub">${bn(size(i.size))}</div></div>
      <button class="more" data-more="${i.id}" aria-label="আরও">⋮</button></div>
    </article>`).join('');
}
async function storage() {
  if (!navigator.storage?.estimate) return;
  const { usage, quota } = await navigator.storage.estimate();
  $('#storBar').style.width = Math.min(100, usage / quota * 100) + '%';
  $('#storTxt').textContent = `${bn(items.length)}টি ভিডিও • ব্যবহৃত ${bn(size(usage))} / ${bn(size(quota))}`;
}

$('#grid').addEventListener('click', e => {
  const p = e.target.closest('[data-play]'), m = e.target.closest('[data-more]');
  if (p) play(p.dataset.play); if (m) openSheet(m.dataset.more);
});
$('#search').oninput = render; $('#sort').onchange = render;

/* ---------- Import ---------- */
$('#addBtn').onclick = () => $('#file').click();
$('#file').onchange = async e => {
  const fs = [...e.target.files]; e.target.value = '';
  for (let i = 0; i < fs.length; i++) {
    toast(`যোগ হচ্ছে ${bn(i + 1)}/${bn(fs.length)}…`);
    try { await addBlob(fs[i], fs[i].name.replace(/\.[^.]+$/, ''), 0); } catch { toast('যোগ করা যায়নি: ' + fs[i].name); }
  }
  await load(); if (fs.length) toast('ভিডিও যোগ হয়েছে ✓');
};
$('#camFallback').onchange = async e => { const f = e.target.files[0]; e.target.value = ''; if (!f) return;
  await addBlob(f, 'রেকর্ড ' + new Date().toLocaleString('bn-BD'), 0); await load(); toast('সেভ হয়েছে ✓'); };

/* ---------- Player ---------- */
const V = $('#vid'); let hideT, lastTap = 0, saveT = 0, order = [];
async function play(id) {
  const it = items.find(i => i.id === id); if (!it) return;
  order = [...$('#grid').querySelectorAll('[data-play]')].map(b => b.dataset.play);
  cur = it; if (curUrl) URL.revokeObjectURL(curUrl);
  curUrl = URL.createObjectURL(it.blob); V.src = curUrl;
  $('#ptitle').textContent = it.name; $('#player').hidden = false;
  V.onloadedmetadata = () => { if (it.pos > 3 && it.pos < V.duration - 3) V.currentTime = it.pos; if (!it.duration && isFinite(V.duration)) it.duration = V.duration; };
  try { await V.play(); } catch {}
  showUI(); history.pushState({ p: 1 }, '');
}
async function closePlayer(back) {
  if (!cur) return; V.pause(); saveProgress(true); V.removeAttribute('src'); V.load();
  if (curUrl) URL.revokeObjectURL(curUrl); curUrl = null; $('#player').hidden = true;
  if (document.fullscreenElement) document.exitFullscreen(); cur = null; render();
  if (back) history.back();
}
function saveProgress(force) {
  if (!cur || (!force && Date.now() - saveT < 4000)) return; saveT = Date.now();
  cur.pos = V.ended ? 0 : V.currentTime; if (isFinite(V.duration)) cur.duration = V.duration; dbPut(cur);
}
const showUI = () => { $('#ui').classList.remove('off'); clearTimeout(hideT); if (!V.paused) hideT = setTimeout(() => $('#ui').classList.add('off'), 3000); };
const skip = d => { V.currentTime = Math.max(0, Math.min(V.duration || 0, V.currentTime + d)); hint((d > 0 ? '+' : '−') + bn(Math.abs(d)) + ' সেকেন্ড'); };
let hT; const hint = t => { const h = $('#seekHint'); h.textContent = t; h.classList.add('on'); clearTimeout(hT); hT = setTimeout(() => h.classList.remove('on'), 600); };
const step = d => { const i = order.indexOf(cur.id), n = order[i + d]; if (n) { saveProgress(true); play(n); } else toast('আর ভিডিও নেই'); };

let wl=null; const lock=async()=>{try{wl=await navigator.wakeLock?.request('screen')}catch{}};
V.onplay = () => { $('#play').textContent = '❚❚'; showUI(); lock(); };
V.onpause = () => { $('#play').textContent = '▶'; showUI(); saveProgress(true); wl?.release?.(); wl=null; };
V.onended = () => { saveProgress(true); step(1); };
V.ontimeupdate = () => { const d = V.duration; $('#cur').textContent = fmt(V.currentTime);
  if (isFinite(d) && d > 0) { $('#dur').textContent = fmt(d); if (!seeking) $('#seek').value = V.currentTime / d * 1000; } saveProgress(); };
let seeking = false; const sk = $('#seek');
sk.oninput = () => { seeking = true; if (isFinite(V.duration)) V.currentTime = sk.value / 1000 * V.duration; };
sk.onchange = () => seeking = false; sk.onpointerup = () => seeking = false;
$('#play').onclick = () => V.paused ? V.play() : V.pause();
$('#rew').onclick = () => skip(-10); $('#fwd').onclick = () => skip(10);
$('#prev').onclick = () => step(-1); $('#next').onclick = () => step(1);
$('#back').onclick = () => closePlayer(true);
$('#fs').onclick = () => document.fullscreenElement ? document.exitFullscreen() : $('#player').requestFullscreen?.().catch(() => {});
$('#fit').onclick = () => { V.classList.toggle('cover'); hint(V.classList.contains('cover') ? 'ভরাট' : 'ফিট'); };
const speeds = [1, 1.25, 1.5, 2, 0.5, 0.75];
$('#speed').onclick = () => { const n = speeds[(speeds.indexOf(V.playbackRate) + 1) % speeds.length]; V.playbackRate = n; $('#speed').textContent = bn(n) + '×'; };
for (const z of ['.zone.l', '.zone.r']) $(z).onclick = e => {
  const now = Date.now(), dir = z === '.zone.l' ? -10 : 10;
  if (now - lastTap < 320) { skip(dir); lastTap = 0; } else { lastTap = now; setTimeout(() => { if (lastTap === now) { $('#ui').classList.contains('off') ? showUI() : $('#ui').classList.add('off'); } }, 330); } };
V.onclick = () => $('#ui').classList.contains('off') ? showUI() : $('#ui').classList.add('off');
$('#ui').onpointermove = showUI;
addEventListener('popstate', () => { if (!$('#player').hidden) closePlayer(false); else if (!$('#recorder').hidden) stopCam(); });
addEventListener('keydown', e => { if ($('#player').hidden) return;
  if (e.key === ' ') { e.preventDefault(); $('#play').click(); } if (e.key === 'ArrowRight') skip(10); if (e.key === 'ArrowLeft') skip(-10);
  if (e.key === 'Escape') closePlayer(true); });
if ('mediaSession' in navigator) { navigator.mediaSession.setActionHandler('play', () => V.play()); navigator.mediaSession.setActionHandler('pause', () => V.pause()); }

/* ---------- Recorder ---------- */
let stream, mr, chunks = [], facing = 'environment', t0 = 0, tick;
const camOK = !!(navigator.mediaDevices?.getUserMedia && window.MediaRecorder);
async function startCam() {
  stopStream();
  stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: facing, width: { ideal: 1920 } }, audio: true });
  $('#cam').srcObject = stream; $('#cam').muted = true; await $('#cam').play();
}
const stopStream = () => { stream?.getTracks().forEach(t => t.stop()); stream = null; };
$('#recBtn').onclick = async () => {
  if (!camOK) return $('#camFallback').click();
  try { await startCam(); $('#recorder').hidden = false; history.pushState({ r: 1 }, ''); }
  catch { toast('ক্যামেরা/মাইক্রোফোনের অনুমতি দিন'); }
};
$('#flip').onclick = async () => { if (mr?.state === 'recording') return toast('রেকর্ড চলাকালীন ক্যামেরা বদলানো যাবে না');
  facing = facing === 'user' ? 'environment' : 'user'; try { await startCam(); } catch {} };
$('#recGo').onclick = () => mr?.state === 'recording' ? mr.stop() : startRec();
$('#recClose').onclick = () => { if (mr?.state === 'recording') mr.onstop = null, mr.stop(); history.back(); };
function startRec() {
  const type = ['video/mp4', 'video/webm;codecs=vp9,opus', 'video/webm'].find(t => MediaRecorder.isTypeSupported(t)) || '';
  chunks = []; mr = new MediaRecorder(stream, type ? { mimeType: type, videoBitsPerSecond: 5e6 } : {});
  mr.ondataavailable = e => e.data.size && chunks.push(e.data);
  mr.onstop = async () => {
    clearInterval(tick); $('#recGo').classList.remove('on'); $('#recTime').classList.remove('on');
    const dur = (Date.now() - t0) / 1000, blob = new Blob(chunks, { type: mr.mimeType || 'video/webm' });
    const ext = blob.type.includes('mp4') ? 'mp4' : 'webm'; history.back();
    await addBlob(blob, 'রেকর্ড ' + new Date().toLocaleString('bn-BD'), dur); await load(); toast('ভিডিও সেভ হয়েছে ✓');
  };
  mr.start(1000); t0 = Date.now(); $('#recGo').classList.add('on'); $('#recTime').classList.add('on');
  tick = setInterval(() => $('#recTime').textContent = fmt((Date.now() - t0) / 1000).padStart(5, '0'), 500);
}
function stopCam() { stopStream(); clearInterval(tick); $('#recorder').hidden = true; $('#recTime').textContent = '00:00'; }

/* ---------- Action sheet ---------- */
function openSheet(id) { sheetItem = items.find(i => i.id === id); $('#sheetTitle').textContent = sheetItem.name; $('#sheet').hidden = false; }
$('#shClose').onclick = () => $('#sheet').hidden = true;
$('#sheet').onclick = e => { if (e.target.id === 'sheet') $('#sheet').hidden = true; };
$('#shDel').onclick = async () => { if (!confirm('"' + sheetItem.name + '" মুছে ফেলবেন?')) return;
  await dbDel(sheetItem.id); $('#sheet').hidden = true; await load(); toast('মুছে ফেলা হয়েছে'); };
$('#shRename').onclick = async () => { const n = prompt('নতুন নাম', sheetItem.name); $('#sheet').hidden = true;
  if (n?.trim()) { sheetItem.name = n.trim(); await dbPut(sheetItem); render(); } };
$('#shSave').onclick = () => { const u = URL.createObjectURL(sheetItem.blob), a = document.createElement('a');
  a.href = u; a.download = sheetItem.name + (sheetItem.type.includes('webm') ? '.webm' : '.mp4'); a.click();
  setTimeout(() => URL.revokeObjectURL(u), 5000); $('#sheet').hidden = true; };

/* ---------- PWA ---------- */
addEventListener('beforeinstallprompt', e => { e.preventDefault(); deferred = e; $('#installBtn').hidden = false; });
$('#installBtn').onclick = async () => { deferred?.prompt(); deferred = null; $('#installBtn').hidden = true; };
const NATIVE = !!window.Capacitor?.isNativePlatform?.();
if (!NATIVE && 'serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
document.addEventListener('visibilitychange', () => { if (document.hidden && cur) V.pause(); });

(async () => { db = await openDB(); await navigator.storage?.persist?.(); await load(); })();
