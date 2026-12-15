// VFX 재제작(M7) 내보내기: pixelfx 효과(tools/vfx2/fx/*.js — import 는 ../../vendor/pixelfx/src/core/index.js) → 게임 시트(game/assets/vfx/<id>.png+.json)
//   + 크기 사다리(ladder: 판정 반경·길이마다 1배 픽셀로 따로 그린 시트, 런타임이 가장 가까운 것을 고른다)
//   + 16 방향(dirs: 회전 금지 규칙 — 방향마다 따로 그린 줄)
//   + 마스터 팔레트 스냅(환경 전용 eg/et/dc 제외, 예약 백 bk 는 allow_white 일 때만) · 알파 규칙(normal 0/255, add 4단)
//   + 색 수 검사(budget, 기본 6 — data/art_palette.json per_sprite_color_budget.vfx)
//   + 미리보기(art/vfx2/preview/<id>.png, 확대 + 판정 원 점선 + 무당 키 막대)
//   + Aseprite Web 프로젝트(art/vfx2/aseweb/<id>.aw.json — 바탕화면 'Aseprite Web' 으로 열어 손볼 수 있다)
//
//   node tools/vfx2_export.mjs                 모든 작업(tools/vfx2/jobs/*.json)
//   node tools/vfx2_export.mjs woldo           파일 이름(jobs/woldo.json)이나 출력 id 에 'woldo' 가 든 작업만
//   node tools/vfx2_export.mjs --dry woldo     시트는 쓰지 않고 미리보기·검사만
//
// 작업 JSON(배열): { id, src, opts?, blend?, budget?, allow_white?, dirs?, ladder?: {key, values}, impact_frame?, impact_hold?,
//                   layer?, keep_tail?, preview_r? }
// 효과 모듈은 export function frame(o) → { size:[w,h], origin:[x,y] } 로 캔버스를 옵션(o.r 등)에 맞출 수 있다.
import { readFileSync, readdirSync, writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { loadEffect, renderFrames, canvas, save } from "./vendor/pixelfx/tools/lib/fxlib.mjs";
import { encodePNG } from "./vendor/pixelfx/tools/lib/png.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const OUT = join(ROOT, "game", "assets", "vfx");
const PREV = join(ROOT, "art", "vfx2", "preview");
const ASEW = join(ROOT, "art", "vfx2", "aseweb");
const JOBS = join(ROOT, "tools", "vfx2", "jobs");
const FXDIR = join(ROOT, "tools", "vfx2", "fx");          // M7 효과 원본(git 추적). "korean/..." 처럼 범주가 붙으면 vendor/pixelfx 쪽

// ─── 팔레트 ─────────────────────────────────────────────
const MP = JSON.parse(readFileSync(join(ROOT, "tools", "master_palette.json"), "utf8"));
const ENV = new Set(MP.env_only_ramps || ["eg", "et", "dc"]);
const hexRgb = (h) => [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
const PAL_ALL = [], PAL_NOWHITE = [];
for (const [k, r] of Object.entries(MP.ramps)) {
  if (ENV.has(k)) continue;
  for (const h of r.colors) {
    PAL_ALL.push(h);
    if (k !== "bk") PAL_NOWHITE.push(h);
  }
}
const lab = (rgb) => {
  const f = (c) => { c /= 255; return c > 0.04045 ? ((c + 0.055) / 1.055) ** 2.4 : c / 12.92; };
  const [r, g, b] = rgb.map(f);
  let x = (r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047, y = r * 0.2126 + g * 0.7152 + b * 0.0722, z = (r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883;
  const g3 = (t) => (t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116);
  x = g3(x); y = g3(y); z = g3(z);
  return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
};
const palLab = (list) => list.map((h) => ({ h, rgb: hexRgb(h), lab: lab(hexRgb(h)) }));
const P_ALL = palLab(PAL_ALL), P_NOW = palLab(PAL_NOWHITE);
const snapCache = new Map();
function snap(r, g, b, allowWhite) {
  const key = (allowWhite ? 1 : 0) * 16777216 + (r << 16) + (g << 8) + b;
  let v = snapCache.get(key);
  if (v) return v;
  const L = lab([r, g, b]);
  let best = null, bd = 1e9;
  for (const p of allowWhite ? P_ALL : P_NOW) {
    const d = (p.lab[0] - L[0]) ** 2 + (p.lab[1] - L[1]) ** 2 + (p.lab[2] - L[2]) ** 2;
    if (d < bd) { bd = d; best = p; }
  }
  snapCache.set(key, best);
  return best;
}

/** 한 프레임 RGBA(투명 위) → 팔레트 스냅 + 알파 규칙. 쓰인 색을 used 에 센다. */
function post(rgba, blend, allowWhite, used) {
  const out = new Uint8ClampedArray(rgba.length);
  for (let i = 0; i < rgba.length; i += 4) {
    let a = rgba[i + 3];
    if (blend === "add") a = a < 16 ? 0 : a < 96 ? 85 : a < 192 ? 170 : 255;
    else a = a >= 128 ? 255 : 0;
    if (!a) continue;
    const p = snap(rgba[i], rgba[i + 1], rgba[i + 2], allowWhite);
    out[i] = p.rgb[0]; out[i + 1] = p.rgb[1]; out[i + 2] = p.rgb[2]; out[i + 3] = a;
    used.set(p.h, (used.get(p.h) || 0) + 1);
  }
  return out;
}

const empty = (rgba) => { for (let i = 3; i < rgba.length; i += 4) if (rgba[i]) return false; return true; };
const pad3 = (v) => String(Math.round(v)).padStart(3, "0");

// ─── 작업 읽기 ─────────────────────────────────────────
const argv = process.argv.slice(2), dry = argv.includes("--dry"), want = argv.filter((a) => !a.startsWith("--"));
const jobs = [];
for (const f of readdirSync(JOBS).filter((f) => f.endsWith(".json")).sort()) {
  const list = JSON.parse(readFileSync(join(JOBS, f), "utf8"));
  for (const j of list) jobs.push({ ...j, _file: f.replace(/\.json$/, "") });
}
const pick = jobs.filter((j) => !want.length || want.some((w) => j._file === w || j.id.includes(w)));
if (!pick.length) { console.error("no jobs match", want.join(" ")); process.exit(1); }
for (const d of [OUT, PREV, ASEW]) mkdirSync(d, { recursive: true });

let failed = 0;
const report = [];
for (const job of pick) {
  const fx = job.src.includes("/") ? await loadEffect(job.src) : await loadEffect(job.src, FXDIR);
  const blend = job.blend || "normal", budget = job.budget || 6, allowWhite = !!job.allow_white;
  const dirs = job.dirs || 1;
  const values = job.ladder ? job.ladder.values : [null];
  const variants = [];
  for (const v of values) {
    const opts = { ...(job.opts || {}) };
    if (v !== null) opts[job.ladder.key] = v;
    let meta = fx.meta;
    if (fx.mod.frame) {
      const fr = fx.mod.frame({ ...fx.meta.options, ...opts });
      meta = { ...fx.meta, size: fr.size, origin: fr.origin };
    }
    const fxv = { ...fx, meta, mod: { ...fx.mod, meta } };
    const rows = [];
    let n = 0;
    for (let d = 0; d < dirs; d++) {
      const o2 = dirs > 1 ? { ...opts, angle: (d * Math.PI * 2) / dirs } : opts;
      const r = renderFrames(fxv, { actor: false, options: o2, bg: "none", margin: 0 });
      const fr = r.frames.map((f) => f.clear);
      if (!meta.loop && !job.keep_tail && fr.length > 1 && empty(fr[fr.length - 1])) fr.pop();
      rows.push(fr);
      n = Math.max(n, fr.length);
    }
    for (const fr of rows) while (fr.length < n) fr.push(new Uint8ClampedArray(fr[0].length));
    variants.push({ v, rows, n, w: meta.size[0], h: meta.size[1], pivot: meta.origin, fps: meta.fps, loop: !!meta.loop });
  }

  const ladderIds = values.map((v) => (v === null ? job.id : `${job.id}_${job.ladder.key}${pad3(v)}`));
  for (let vi = 0; vi < variants.length; vi++) {
    const V = variants[vi], name = ladderIds[vi];
    const used = new Map();
    const rows = V.rows.map((fr) => fr.map((f) => post(f, blend, allowWhite, used)));
    const ncol = used.size, ok = ncol <= budget;
    if (!ok) failed++;
    report.push(`${name}  ${V.w}x${V.h}  ${V.n}f x ${dirs}dir  colors ${ncol}/${budget}${ok ? "" : "  ** OVER BUDGET **"}  [${[...used.entries()].sort((a, b) => b[1] - a[1]).map((e) => e[0]).join(" ")}]`);
    const W = V.w * V.n, H = V.h * dirs;
    const img = new Uint8ClampedArray(W * H * 4);
    const json = { frames: [], meta: {} };
    rows.forEach((fr, d) => fr.forEach((f, i) => {
      const x0 = i * V.w, y0 = d * V.h;
      for (let y = 0; y < V.h; y++) img.set(f.subarray(y * V.w * 4, (y + 1) * V.w * 4), ((y0 + y) * W + x0) * 4);
      json.frames.push({ filename: `${name} ${d * V.n + i}`, frame: { x: x0, y: y0, w: V.w, h: V.h }, rotated: false, trimmed: false,
        spriteSourceSize: { x: 0, y: 0, w: V.w, h: V.h }, sourceSize: { w: V.w, h: V.h }, duration: Math.round(1000 / V.fps) });
    }));
    const px = { id: name, name: fx.meta.name, fps: V.fps, loop: V.loop, frames: V.n, frameSize: [V.w, V.h], frameWidth: V.w, frameHeight: V.h,
      pivot: V.pivot, columns: V.n, blend, layer: job.layer || fx.meta.layer || null, src: job.src, m7: true };
    if (dirs > 1) px.dirs = dirs;
    if (job.ladder) { px.ladder = { key: job.ladder.key, values, ids: ladderIds }; px.ladder_value = V.v; }
    const kl = {};
    if (job.impact_frame !== undefined) { kl.impact_frame = job.impact_frame; kl.impact_hold = job.impact_hold ?? 2; }
    if (blend !== "normal") kl.blend_override = blend;
    json.meta = { app: "https://github.com/patch-gg/pixelfx", version: "1", image: `${name}.png`, format: "RGBA8888", size: { w: W, h: H }, scale: "1",
      frameTags: [{ name, from: 0, to: V.n * dirs - 1, direction: "forward" }], pixelfx: px, ...(Object.keys(kl).length ? { korealike: kl } : {}) };
    if (!dry) {
      save(join(OUT, `${name}.png`), encodePNG(W, H, img));
      save(join(OUT, `${name}.json`), JSON.stringify(json, null, 1));
    }
    V.post = rows;
    V.name = name;
    if (vi === 0 || vi === Math.floor(variants.length / 2)) {
      const cells = {};
      rows[0].forEach((f, i) => { cells[String(i)] = "data:image/png;base64," + Buffer.from(encodePNG(V.w, V.h, f)).toString("base64"); });
      const aw = { format: "aseprite-web", version: 1, name, width: V.w, height: V.h, fps: V.fps, loop: V.loop, frameCount: V.n,
        paletteName: "넋길 (65)", palette: PAL_ALL.map((h) => h.toUpperCase()), layers: [{ name: "fx", visible: true, opacity: 100, blend: blend === "add" ? "lighter" : "normal", cells }] };
      writeFileSync(join(ASEW, `${name}.aw.json`), JSON.stringify(aw));
    }
  }
  // 사다리 작업은 바탕 id(<id>.png/.json)도 쓴다: 가운데 칸 사본 + ladder 목록 — 옛 호출부는 이것을, M7 호출부는 VfxLib.variant 로 칸을 고른다.
  if (job.ladder && !dry) {
    const bi = job.ladder.base !== undefined ? values.indexOf(job.ladder.base) : Math.floor(values.length / 2);
    const bn = ladderIds[bi >= 0 ? bi : 0];
    const bj = JSON.parse(readFileSync(join(OUT, `${bn}.json`), "utf8"));
    bj.meta.image = `${job.id}.png`;
    bj.meta.pixelfx.id = job.id;
    bj.meta.pixelfx.ladder_base_of = bn;
    save(join(OUT, `${job.id}.png`), readFileSync(join(OUT, `${bn}.png`)));
    save(join(OUT, `${job.id}.json`), JSON.stringify(bj, null, 1));
  }
  writePreview(job, variants, dirs);
}
for (const m of report) console.log(m);
if (failed) { console.log(`\n${failed} sheet(s) over the color budget: fix the art (fewer ramp steps), do not raise the budget.`); process.exit(2); }

function writePreview(job, variants, dirs) {
  const showDirs = dirs > 1 ? [0, 2, 4, 6, 8, 12].filter((d) => d < dirs) : [0];
  const maxW = Math.max(...variants.map((v) => v.w)), maxH = Math.max(...variants.map((v) => v.h));
  const z = maxW <= 64 && maxH <= 64 ? 4 : maxW <= 140 && maxH <= 140 ? 3 : maxW <= 260 ? 2 : 1;
  const maxN = Math.max(...variants.map((v) => v.n));
  let H = 6;
  for (const v of variants) H += showDirs.length * (v.h * z + 14);
  const W = Math.min(6 + maxN * (maxW * z + 4), 4000);
  const cv = canvas(W, H, [23, 19, 31, 255]);
  let y = 4;
  for (const v of variants) {
    for (const d of showDirs) {
      cv.text(`${v.name}${dirs > 1 ? "  dir " + d : ""}`, 6, y, 1, [233, 220, 192]);
      y += 10;
      for (let i = 0; i < v.n; i++) {
        const x = 6 + i * (v.w * z + 4);
        if (x + v.w * z > W) break;
        const cell = new Uint8ClampedArray(v.w * v.h * 4);
        for (let k = 0; k < v.w * v.h; k++) cell.set([34, 28, 46, 255], k * 4);
        const R = job.preview_r ?? v.v ?? null;
        const [ox, oy] = v.pivot;
        if (R) for (let a = 0; a < 720; a++) {
          if (a % 6 > 2) continue;
          const t = (a / 720) * Math.PI * 2, px = Math.round(ox + Math.cos(t) * R), py = Math.round(oy + Math.sin(t) * R);
          if (px >= 0 && py >= 0 && px < v.w && py < v.h) cell.set([178, 18, 154, 255], (py * v.w + px) * 4);
        }
        for (let k = 0; k < 45; k++) { const py = oy - k; if (py >= 0 && py < v.h && ox >= 0 && ox < v.w) cell.set([84, 74, 107, 255], (py * v.w + ox) * 4); }
        const big = new Uint8ClampedArray(v.w * z * v.h * z * 4);
        const f = v.post[d][i];
        for (let yy = 0; yy < v.h * z; yy++) for (let xx = 0; xx < v.w * z; xx++) {
          const s = (Math.floor(yy / z) * v.w + Math.floor(xx / z)) * 4, o = (yy * v.w * z + xx) * 4;
          const a = f[s + 3] / 255;
          for (let c = 0; c < 3; c++) big[o + c] = Math.round(f[s + c] * a + cell[s + c] * (1 - a));
          big[o + 3] = 255;
        }
        cv.paste(big, v.w * z, v.h * z, x, y);
      }
      y += v.h * z + 4;
    }
  }
  save(join(PREV, `${job.id}.png`), encodePNG(W, H, cv.data));
}
