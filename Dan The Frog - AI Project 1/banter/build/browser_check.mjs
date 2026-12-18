// Tests "Banter Preview.html" in a HIDDEN browser (no window): every clip file exists and decodes, buttons play, the portrait box pops up,
// the frame pulses with the audio, Stop works, search and filters work, "play all visible" plays only what is shown, the redo list copies.
// Also saves screenshots to _checks/.     node build/browser_check.mjs
import { spawn, spawnSync } from "node:child_process";
import { pathToFileURL, fileURLToPath } from "node:url";
import { setPriority, constants, homedir } from "node:os";
import { writeFileSync, mkdirSync } from "node:fs";
import path from "node:path";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "..");
const page = pathToFileURL(path.join(root, "Banter Preview.html")).href;
const out = path.join(root, "_checks");
mkdirSync(out, { recursive: true });
const profile = path.join(homedir(), "AppData", "Local", "Temp", "claude", "s", "516599926442", "scratchpad", "edge_profile_cdp_" + process.pid);   // a fresh private profile each run, so a leftover browser can never lock it
const port = 9333 + Math.floor(Math.random() * 500);
const edge = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";

const proc = spawn(edge, ["--headless=new", "--disable-gpu", "--no-first-run", "--autoplay-policy=no-user-gesture-required",
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--window-size=1400,1000", "about:blank"], { stdio: "ignore" });
try { setPriority(proc.pid, constants.priority.PRIORITY_LOW); } catch {}
const sleep = ms => new Promise(r => setTimeout(r, ms));
const results = { checks: [], problems: [] };
const ok = (name, pass, detail = "") => { results.checks.push({ name, pass, detail }); if (!pass) results.problems.push(name + " " + detail); console.log((pass ? "PASS " : "FAIL ") + name + (detail ? "  " + detail : "")); };

async function main() {
  let targets;
  for (let i = 0; i < 60; i++) { try { targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(); if (targets.length) break; } catch {} await sleep(250); }
  const ws = new WebSocket(targets.find(t => t.type === "page").webSocketDebuggerUrl);
  await new Promise(r => ws.addEventListener("open", r));
  let id = 0; const pending = new Map(); const logs = [];
  ws.addEventListener("message", m => {
    const d = JSON.parse(m.data);
    if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); }
    if (d.method === "Runtime.exceptionThrown") logs.push("EXCEPTION " + JSON.stringify(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text).slice(0, 300));
    if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") logs.push("console.error " + JSON.stringify(d.params.args.map(a => a.value ?? a.description)).slice(0, 300));
  });
  const send = (method, params = {}) => new Promise(res => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  const ev = async expr => { const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true }); if (r.result?.exceptionDetails) throw new Error(JSON.stringify(r.result.exceptionDetails).slice(0, 300)); return r.result?.result?.value; };
  const shot = async name => { const r = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(path.join(out, name), Buffer.from(r.result.data, "base64")); };
  const go = async url => { await send("Page.navigate", { url }); await sleep(1500); };
  await send("Runtime.enable"); await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", { width: 1400, height: 1000, deviceScaleFactor: 1, mobile: false });

  // 1) every clip file exists, loads lazily, decodes with sound, is not clipped; every button and picture exists
  const quick = process.env.QUICK_IDS ? "=" + process.env.QUICK_IDS : "";   // QUICK_IDS=id1,id2 decodes only those clips (a fast re-check after a redo)
  await go(page + "?selftest" + quick);
  let title = "";
  for (let i = 0; i < 900; i++) { title = await ev("document.title"); if (title.startsWith("SELFTEST")) break; await sleep(500); }
  const st = await ev("document.querySelector('#selftest').textContent");
  const parsed = JSON.parse(st.replace(/^SELFTEST /, ""));
  results.selftest = parsed;
  ok("every clip file exists and decodes with sound", title.startsWith("SELFTEST OK"), `${parsed.clips}/${parsed.lines} clips, ${parsed.buttons} buttons, problems: ${JSON.stringify(parsed.problems).slice(0, 400)}`);
  const htmlKb = await ev("Math.round([...document.scripts].reduce((n, s) => n + s.textContent.length, 0) / 1024)");   // the file's own script payload: data + code, no audio
  ok("the page itself stays small (audio is not embedded)", htmlKb < 3500, `${htmlKb} KB of page data and code`);

  // 2) clicking a line plays it: box pops up, audio really flows, frame pulses, ends cleanly
  await go(page);
  const total = await ev("DATA.lines.length");
  ok("page lists every line", (await ev("document.querySelectorAll('button.play').length")) === total, `${total} lines`);
  const firstId = await ev("document.querySelector('#char_dan button.play').dataset.id");
  await ev(`document.querySelector('[data-id="${firstId}"]').click()`);
  await sleep(500);
  let peakP = 0, flowing = 0;
  for (let i = 0; i < 30; i++) {
    const s = await ev("({on: document.querySelector('#comm').classList.contains('on'), p: parseFloat(getComputedStyle(document.querySelector('#comm')).getPropertyValue('--p'))||0, t: ctx ? ctx.currentTime : -1, state: ctx ? ctx.state : 'none'})");
    peakP = Math.max(peakP, s.p); if (s.t > 0.3 && s.state === "running") flowing++;
    await sleep(120);
  }
  ok("audio engine running after a click", flowing > 5, `running samples: ${flowing}/30`);
  ok("frame pulses with the voice", peakP > 0.05, `peak pulse ${peakP.toFixed(2)}`);
  await sleep(4500);
  ok("box hides when the line ends", !(await ev("document.querySelector('#comm').classList.contains('on')")));
  ok("button highlight cleared", !(await ev("!!document.querySelector('button.play.on')")));

  // 3) search and filters
  const expectDarling = await ev("DATA.lines.filter(l => l.hay.includes('darling')).length");
  await ev("(() => { const s = document.querySelector('#search'); s.value = 'darling'; s.dispatchEvent(new Event('input')); })()");
  const vis1 = await ev("visibleLines().length");
  ok("search finds the right lines", vis1 === expectDarling && vis1 > 0 && vis1 < total, `'darling' -> ${vis1} (expected ${expectDarling})`);
  ok("sections without a match disappear", (await ev("[...document.querySelectorAll('.char')].filter(s => !s.hidden).length")) < 6);
  ok("counter and Play-all-visible label follow the filter", (await ev("document.querySelector('#btnPlayVisible').textContent")).includes(`(${vis1})`) && (await ev("document.querySelector('#shown').textContent")).includes(`${vis1} of ${total}`));
  await shot("shot_search_darling.png");
  await ev("document.querySelector('#btnClearFilters').click()");
  ok("Clear filters restores everything", (await ev("visibleLines().length")) === total);

  await ev("document.querySelector('.chip-btn[data-sid=\"kaz\"]').click()");
  const kazN = await ev("DATA.lines.filter(l => l.speaker === 'kaz').length");
  ok("driver chip shows only that driver", (await ev("visibleLines().length")) === kazN && (await ev("visibleLines().every(l => l.speaker === 'kaz')")), `${kazN} lines`);
  await ev("document.querySelector('.chip-btn[data-fam=\"Pass\"]').click()");
  const kazPass = await ev("DATA.lines.filter(l => l.speaker === 'kaz' && l.fam === 'Pass').length");
  ok("driver chip + moment chip combine", (await ev("visibleLines().length")) === kazPass && kazPass > 0, `${kazPass} lines`);
  await ev("(() => { const s = document.querySelector('#search'); s.value = 'zzzzqqqq'; s.dispatchEvent(new Event('input')); })()");
  ok("no match shows the message and nothing to play", (await ev("!document.querySelector('#nomatch').hidden")) && (await ev("visibleLines().length")) === 0);
  await ev("document.querySelector('#btnClearFilters').click()");

  // 4) Play all visible: plays exactly the filtered set, in order, by itself
  await ev("document.querySelector('.chip-btn[data-sid=\"zara\"]').click(); document.querySelector('.chip-btn[data-fam=\"Grid start\"]').click();");
  const want = await ev("visibleLines().map(l => l.id)");
  await ev("document.querySelector('#btnPlayVisible').click()");
  const played = [];
  for (let i = 0; i < 120 && played.length < want.length + 0; i++) { const c = await ev("current ? current.line.id : ''"); if (c && !played.includes(c)) played.push(c); await sleep(150); }
  for (let i = 0; i < 40; i++) { if (!(await ev("!!current"))) break; await sleep(250); }
  ok("Play all visible plays the shown lines in order", JSON.stringify(played) === JSON.stringify(want) && want.length >= 2, `wanted ${want.join(", ")} | played ${played.join(", ")}`);
  await sleep(600);
  ok("it ends by itself", !(await ev("!!current")) && !(await ev("document.querySelector('#comm').classList.contains('on')")));
  await ev("document.querySelector('#btnClearFilters').click()");

  // 5) Stop, per-character Play all, random, radio toggle, redo list
  await ev("document.querySelector('#char_vera button.play').click()");
  await sleep(300);
  await ev("document.querySelector('#btnStop').click()");
  await sleep(200);
  ok("Stop silences and hides the box", !(await ev("document.querySelector('#comm').classList.contains('on')")) && !(await ev("!!current")));
  await ev("document.querySelector('#char_rocco .char-head .btn').click()");
  const seen = new Set();
  for (let i = 0; i < 60; i++) { const c = await ev("current ? current.line.id : ''"); if (c) seen.add(c); if (seen.size >= 2) break; await sleep(250); }
  ok("a driver's Play all moves on to the next line by itself", seen.size >= 2, [...seen].join(", "));
  await ev("document.querySelector('#btnStop').click()");
  await sleep(300);
  ok("Stop also ends a Play-all run", !(await ev("!!current")));
  await ev("document.querySelector('#btnRandom').click()"); await sleep(700);
  ok("Random line plays", await ev("!!current"));
  await ev("document.querySelector('#btnStop').click()");
  await ev("document.querySelector('#radio').checked = false; document.querySelector('#radio').dispatchEvent(new Event('change'))");
  await ev(`document.querySelector('[data-id="${firstId}"]').click()`); await sleep(400);
  ok("plays with the radio filter off", await ev("!!current"));
  await ev("document.querySelector('#btnStop').click()");
  await ev("document.querySelectorAll('.redo input')[0].click(); document.querySelectorAll('.redo input')[5].click();");
  const redo = await ev("redoText()");
  ok("redo list holds the ticked lines", redo.startsWith("REDO LIST (2)") && redo.split("\n").length === 3, redo.replace(/\n/g, " // ").slice(0, 160));
  ok("redo counter updates", (await ev("document.querySelector('#btnCopy').textContent")) === "Copy redo list (2)");
  await ev("document.querySelector('#btnClear').click()");
  await ev("document.querySelector('#radio').checked = true; document.querySelector('#radio').dispatchEvent(new Event('change'))");

  // 6) screenshots: overview, filtered, and each new speaker's comm box
  await go(page); await ev("groupEls.forEach((d, i) => d.open = i < 1)"); await sleep(300); await shot("shot_overview.png");
  await ev("document.querySelector('.chip-btn[data-sid=\"goldie\"]').click()"); await sleep(300); await shot("shot_filter_goldie.png");
  for (const who of ["boss", "kaz", "mika", "jax", "lou", "goldie", "jin", "zara", "glitch"]) { await go(page + "?demo=" + who); await sleep(400); await shot(`shot_demo_${who}.png`); }
  ok("no script errors", logs.length === 0, logs.slice(0, 3).join(" | "));
  ws.close();
}
try { await main(); } catch (e) { ok("test run completed", false, String(e).slice(0, 300)); }
finally {
  // Edge starts helper processes that survive a plain kill, so stop everything that was started with THIS run's private profile folder.
  try { spawnSync("powershell", ["-NoProfile", "-Command", `Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -like '*${path.basename(profile)}*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }`], { stdio: "ignore" }); } catch {}
  proc.kill(); writeFileSync(path.join(out, "browser_check.json"), JSON.stringify(results, null, 1)); console.log(`\n${results.checks.filter(c => c.pass).length}/${results.checks.length} checks passed`); process.exit(results.problems.length ? 1 : 0); }
