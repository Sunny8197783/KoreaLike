// 주사화전 폭발(진화, M7): 마지막 관통 지점(또는 사거리 끝)에서 경면주사 화약통이 터진다. o.r = 실제 폭발 판정 반경(크기 사다리).
// 각궁 꽂힘의 먹 테 십자 섬광 · 금 빛살을 판정 원 크기로 키운 '진화' 판:
//   f0(정지 2배): 흰 불덩이 심 + 금 빛살 열두 갈래 + 판정 원 전체에 흰-금 2px 테(먹 받침) = 어디까지 터지는지 첫 프레임에 다 보인다
//   f1~f3: 불의 띠가 판정 원까지 밀려 나간다(바깥 가장자리 = 바깥을 향한 불 혀, 흰 → 금 → 주홍 → 적 → 짙은 적 껍질, 먹 테)
//   f3~f10: 띠가 테에서 불꽃 무리로 부서져 위로 피어오르며 식고, 안쪽 땅에는 화상 불씨가 너울댄다(화공 3초의 예고)
//   f1~f12: 불티가 바깥으로 튀어 끌림 · 중력으로 떨어지며 식는다, f6~f12: 판정 테는 짙은 적 점선으로 남았다 사라진다
// 피벗 = 폭발 중심(판정 원 중심). 6색: hk #1a1a1a · 짙은 적 #8c1f22 · 적 #c8322d · 주홍 #e4604f · 황 #e8b931 · 황백 #fff1b8.
import { hex, clamp, rand, lerp, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), W: hex("#fff1b8"),
};
const RAMP = [C.W, C.Y, C.RH, C.R, C.RD];
const FPS = 24, N = 14;

export const meta = {
  name: "Jusahwajeon blast (M7 evolution)",
  desc: "Cinnabar fire-bomb burst sized to the real blast radius: white-hot core, twelve gold rays and a white-gold rim on the full hit circle in the first frame; a tongued fire band pushes out to the rim, breaks into rising flame clusters that cool, ground embers flicker inside (burn), sparks spray and fall, the rim lingers as a dashed dark-red ring.",
  tags: ["nk2", "weapon_red", "explosion", "fire", "evolution", "one-shot"], size: [152, 152], origin: [76, 76], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 60, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 16;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const key = (x, y) => x + "," + y;

/** 위가 뾰족한 불꽃 하나(겹친 껍질). h 높이 · w 반폭 · h0 = 가장 뜨거운 껍질의 RAMP 번호(0 흰 … 4 짙은 적) */
function flame(cells, cx, cy, h, w, h0, lean) {
  cx = Math.round(cx); cy = Math.round(cy);
  const H = Math.max(2, Math.round(h));
  for (let j = 0; j <= H; j++) {
    const v = j / H;                                            // 0 밑 → 1 꼭지
    const prof = v < 0.32 ? Math.sqrt(0.35 + 0.65 * (v / 0.32)) : Math.pow((1 - v) / 0.68, 0.85);
    const wv = w * prof;
    const sx = lean * v * v;
    for (let x = -Math.ceil(w) - 2; x <= Math.ceil(w) + 2; x++) {
      const dx = x - sx;
      if (Math.abs(dx) > wv + 0.15) continue;
      const e = Math.abs(dx) / Math.max(0.6, wv);
      const sh = e < 0.42 && v < 0.5 ? 0 : e < 0.72 && v < 0.75 ? 1 : 2;
      const ci = Math.min(4, h0 + sh);
      const kk = key(cx + x, cy - j);
      const old = cells.get(kk);
      if (!old || old[3] > ci) cells.set(kk, [cx + x, cy - j, RAMP[ci], ci]);
    }
  }
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const ks = clamp(r / 60, 0.75, 1.5);                         // 크기 비례(불꽃 · 띠 두께)
  const cells = new Map();                                      // 먹 테를 두를 불 덩어리
  const setc = (x, y, ci) => {
    const kk = key(x, y), old = cells.get(kk);
    if (!old || old[3] > ci) cells.set(kk, [x, y, RAMP[ci], ci]);
  };

  // ① 불의 띠: 앞면 rf(f0 0.34r → f1 0.68r → f2 0.9r → f3 r), 바깥 가장자리는 바깥을 향한 불 혀
  const FRONT = [0.3, 0.68, 0.9, 1.0, 1.0];
  if (f <= 4) {
    const rf = r * FRONT[f];
    const NT = Math.max(10, Math.round(r / 4.2));               // 혀 수
    const Wb = clamp(r * 0.17, 6, 15) * [1.4, 1.0, 0.85, 0.6, 0.38][f];  // 띠 두께(테에 닿으면 얇아진다)
    const tongueA = clamp(r * 0.12, 4.5, 11) * [0.4, 1.0, 1.0, 0.8, 0.55][f];
    const hot = [0, 0, 0, 1, 2][f];                              // 앞면 껍질 시작 온도
    const R1 = Math.ceil(rf + tongueA + 2);
    for (let y = -R1; y <= R1; y++) for (let x = -R1; x <= R1; x++) {
      const d = Math.hypot(x, y);
      if (d > R1) continue;
      const ang = Math.atan2(y, x);
      const ph = ((ang + Math.PI) / TAU) * NT + rand(seed, 3) * 7;
      const tq = Math.pow(Math.abs(Math.sin(Math.PI * ph)), 4) * lerp(0.55, 1, rand(seed, Math.floor(ph), 4));  // 0 골 → 1 뾰족한 혀 꼭지(혀마다 길이가 다르다)
      const wob = Math.sin(ang * 5 + seed) * 0.8;
      const edge = rf + wob + tongueA * tq;                          // 바깥 가장자리
      const s = edge - d;                                            // 0 = 가장자리, + 안쪽
      if (s < 0) continue;
      const seg = Math.floor(((ang + Math.PI) / TAU) * NT * 2);
      const inner = Wb * lerp(0.55, 1.05, rand(seed, seg, 5)) + tongueA * tq;   // 안쪽 가장자리는 토막토막 들쭉날쭉
      if (f >= 1 && s > inner) continue;                             // 띠 안쪽은 비어 간다(f0 는 꽉 찬 불덩이)
      // 껍질: 가장자리 1px → hot, 혀 안쪽 → hot+1 …(혀 꼭지는 한 단 식는다)
      const u = s / Math.max(1, inner);
      let ci = hot + (u < 0.2 ? 0 : u < 0.42 ? 1 : u < 0.7 ? 2 : 3);
      if (f === 0) { const q = s / Math.max(1, rf); ci = q > 0.62 ? 0 : q > 0.3 ? 1 : q > 0.1 ? 2 : 1; }  // f0 불덩이: 흰 심 → 금 → 주홍, 혀 가장자리는 금(동심 껍질)
      if (tq > 0.7 && s < tongueA * (tq - 0.7) * 2) ci = Math.max(ci, hot + 1);
      setc(x, y, Math.min(4, ci));
    }
  }

  // ①' 가운데 불덩이(f1~f7): f0 의 흰 심이 줄며 위로 솟는 불꽃 다발로 바뀌어 식는다 — 폭발의 초점
  if (f >= 1 && f <= 7) {
    const k = (f - 1) / 7;
    const NCf = 5;
    for (let i = 0; i < NCf; i++) {
      const a = (i / NCf) * TAU + 0.4, dd = i === 0 ? 0 : r * 0.1 * (1 + 0.6 * k);
      const cx = i === 0 ? 0 : Math.cos(a) * dd, cy = (i === 0 ? 0 : Math.sin(a) * dd * 0.7) + 3 - ease.outQuad(k) * 8 * ks;
      const h = (i === 0 ? 17 : 11) * ks * (1 - 0.6 * k) * ((f + i) % 2 ? 1 : 0.85);
      const w = (i === 0 ? 5.5 : 3.6) * Math.sqrt(ks) * (1 - 0.45 * k);
      if (h < 2.5) continue;
      flame(cells, cx, cy, h, w, Math.min(3, Math.floor(k * 3.6) + (i === 0 ? 0 : 1)), (i % 2 ? 1 : -1) * 1.2 * k);
    }
  }

  // ② 판정 테 섬광(f0~f2): f0 흰-금 2px 실선 · f1 금 긴 점선 · f2 주홍 짧은 점선 — 앞면보다 바깥 부분만
  if (f <= 2) {
    const per = Math.max(28, Math.round(r * 0.85));
    const rf = r * FRONT[f];
    for (let y = -r - 2; y <= r + 2; y++) for (let x = -r - 2; x <= r + 2; x++) {
      const d = Math.hypot(x, y);
      if (d > r + 0.5 || d < r - 2) continue;
      if (d < rf + 3 && f > 0) continue;
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (f === 0) { setc(x, y, d >= r - 1 ? 1 : 0); continue; }
      if (f === 1) { if (g % 4 === 3 || d < r - 1) continue; setc(x, y, 1); continue; }
      if (g % 4 >= 2 || d < r - 1) continue;
      setc(x, y, 2);
    }
  }

  // ③ 테의 불꽃 무리(f3~f10): 띠가 부서진 자리에서 위로 피어오르며 식는다. 뒤(위쪽 반)는 한 단 더 식어 깊이를 준다.
  if (f >= 3 && f <= 10) {
    const NP = Math.max(14, Math.round(r / 3));
    for (let i = 0; i < NP; i++) {
      const t0 = 3 + (rand(seed, i, 21) < 0.4 ? 1 : 0), life = 5 + Math.floor(rand(seed, i, 22) * 3);
      const k = (f - t0) / life;
      if (k < 0 || k >= 1) continue;
      const a = (i / NP) * TAU + (rand(seed, i, 23) - 0.5) * (TAU / NP) * 0.7;
      const dist = r * lerp(0.84, 0.97, rand(seed, i, 24)) + k * 2;
      const big = rand(seed, i, 25);
      const h = (lerp(8, 15, big) * ks) * (1 - 0.6 * k) * ((f + i) % 2 ? 1 : 0.86);
      const w = lerp(2.6, 4.2, big) * Math.sqrt(ks) * (1 - 0.4 * k);
      const back = Math.sin(a) < -0.2 ? 1 : 0;
      const h0 = Math.min(3, Math.floor(k * 3.2) + back + (big < 0.3 ? 1 : 0));
      const lean = (rand(seed, i, 26) - 0.5) * 3;
      flame(cells, Math.cos(a) * dist, Math.sin(a) * dist + 2 - ease.outQuad(k) * 7 * ks, h, w, h0, lean);
    }
  }

  // ④ 안쪽 땅 화상 불씨(f2~f11): 작은 불꽃이 너울대며(높이 들쭉날쭉) 식는다 — 화공 화상 3초의 예고
  if (f >= 2 && f <= 11) {
    const NG = Math.max(6, Math.round(r / 7));
    for (let i = 0; i < NG; i++) {
      const t0 = 2 + Math.floor(rand(seed, i, 31) * 3), life = 6 + Math.floor(rand(seed, i, 32) * 3);
      const k = (f - t0) / life;
      if (k < 0 || k >= 1) continue;
      const a = rand(seed, i, 33) * TAU, dd = r * lerp(0.25, 0.72, Math.sqrt(rand(seed, i, 34)));
      const flick = (f + i) % 2 ? 1 : 0.72;
      const h = Math.max(4.5, lerp(5, 8, rand(seed, i, 35)) * flick * (1 - 0.4 * k) * Math.sqrt(ks));
      flame(cells, Math.cos(a) * dd, Math.sin(a) * dd, h, 2, Math.min(3, 1 + Math.floor(k * 3)), (f % 2 ? 1 : -1) * 0.8);
    }
  }

  // 덩어리 먹 테 → 불 칠
  for (const [x, y] of cells.values()) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]])
    if (!cells.has(key(x + ex, y + ey))) p.px(x + ex, y + ey, C.OUT);
  for (const [x, y, c] of cells.values()) p.px(x, y, c);

  // ⑤ 금 빛살(f0~f1): 열두 갈래, 길고 짧은 것이 번갈아(f0 0.3r→0.78r, f1 바깥으로 밀리며 짧아진다)
  if (f <= 1) {
    for (let k = 0; k < 12; k++) {
      const a = (k / 12) * TAU + rand(seed, 5) * 0.5, ca = Math.cos(a), sa = Math.sin(a);
      const long = k % 2 === 0;
      const r0 = r * (f === 0 ? 0.4 : 0.78), r1 = r * (f === 0 ? (long ? 0.8 : 0.62) : long ? 0.95 : 0.88);
      p.line(ca * (r0 + 1), sa * (r0 + 1), ca * r1, sa * r1, f === 0 ? C.Y : C.RH);
      if (f === 0) p.line(ca * r0, sa * r0, ca * lerp(r0, r1, 0.4), sa * lerp(r0, r1, 0.4), C.W);
    }
  }

  // ⑥ 판정 테 기억(f6~f12): 짙은 적 점선, 끝 무렵 성겨진다
  if (f >= 6 && f <= 12) {
    const per = Math.max(28, Math.round(r * 0.85));
    const thin = f >= 10 ? 6 : 4;
    p.shade(-r - 1, -r - 1, r + 1, r + 1, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > r + 0.5 || d < r - 0.5) return;
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (g % thin >= 2) return;
      return C.RD;
    });
  }

  // ⑦ 불티: 앞면에서 바깥으로 튀어(끌림 · 중력) 떨어지며 식는 2~3px 획(외톨이 점 없이 획인 채 끝난다)
  const NE = Math.max(14, Math.round(r / 2.6));
  for (let i = 0; i < NE; i++) {
    const t0 = 1 + (i % 3 === 0 ? 1 : 0), life = 6 + Math.floor(rand(seed, i, 41) * 6);
    const k = (f - t0) / life;
    if (k < 0 || k >= 1) continue;
    const a = (i / NE) * TAU + rand(seed, i, 42) * (TAU / NE);
    const d0 = r * FRONT[Math.min(4, t0)] + lerp(1, 5, rand(seed, i, 43));
    const dist = d0 + ease.outCubic(k) * lerp(10, 26, rand(seed, i, 44)) * ks;
    const drop = 12 * k * k * ks - Math.sin(Math.PI * Math.min(1, k * 1.6)) * 4;
    const hx = Math.cos(a) * dist, hy = Math.sin(a) * dist + drop;
    const sp = 1 - k;
    const len = 1 + Math.round(2 * sp);
    const tx = hx - Math.cos(a) * len, ty = hy - Math.sin(a) * len - (k > 0.5 ? 1 : 0);
    const ci = Math.min(4, Math.floor(k * 4.2));
    p.line(tx, ty, hx, hy, RAMP[Math.min(4, ci + 1)]);
    p.px(hx, hy, RAMP[ci]);
  }
}
