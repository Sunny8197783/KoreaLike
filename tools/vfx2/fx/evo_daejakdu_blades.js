// 대작두 날(진화, M7 소품): 작두 날(jakdu_blades)의 '큰 판' — 쌍 대작두날이 하늘에서 떨어져 무당 양옆 땅에 '쾅' 박혀 문처럼 선다.
// 무적(1.0초) 동안 날이 붉게 달궈지고 날 끝선은 금·백열로 빛나며 반짝임이 날을 타고 오르고 불티가 피어오른다 → 무적이 끝날 무렵
// 강철빛으로 깜빡이며 식어 땅속으로 가라앉는다. 작두 날과 같은 가족(강철 몸·한지 날빛·적 달굼·외곽 #1a1a1a)에 금 날·금 고리를 더했다.
// 프레임 배치(20fps, 게임은 선딜에 f0, 발사 뒤 since_fire+0.25 로 f5 부터): f0 선딜(땅의 두 날 틈이 달아오르고 위에 금 반짝임)
// · f1~f4 낙하 · f5 내리침(백열 날 + 금 테 + 땅 터짐) · f6~f24 무적(달군 날, f21~24 깜빡임) · f25~f29 식어 가라앉음.
// 날은 무당 몸 구멍(발 기준 x −30..29) 바깥 |x| ≥ 32 에만 선다 — 큰 시트(>32px)는 몸 상자+16 을 비우고 그리므로.
// 피벗 = 발(시트 원점, 게임은 발 + (0, 2)). 6색: 외곽 #1a1a1a · 강철 #544a6b · 한지 #e9dcc0 · 적 #c8322d · 황 #e8b931 · 황백 #fff1b8.
import { hex, clamp, rand, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), ST: hex("#544a6b"), ED: hex("#e9dcc0"), R: hex("#c8322d"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 30, SLAM = 5, BLINK = 21, COOL = 25;
const XI = 33;      // 날 안쪽(등) 외곽 열 — 오른쪽 날. 왼쪽은 x' = −1 − x
const BW = 11;      // 날 폭(외곽 포함)
const YS = -33;     // 등 꼭대기(안쪽 열) — 바깥(날) 쪽으로 갈수록 1px 씩 높아져 비스듬한 코
const YB = -4;      // 날 몸 아랫줄(그 아래 금 고리 2줄, 땅 0)

export const meta = {
  name: "Daejakdu blades (evolution, M7)",
  desc: "Evolved jakdu: two great straw-cutter blades drop from the sky and slam edge-out into the ground on both sides of the shaman like a gate, white-hot on impact with a ground burst, then glow red-hot with gold-white edges, a glint running up each edge and embers rising for the whole 1 s invulnerability; they blink to steel as it ends and sink into the ground.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "blade", "prop", "one-shot"], size: [128, 80], origin: [64, 66], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 9 },
};

/** 날 하나를 px 맵(key → 색)에 그린다. side ±1, look: white|hot|steel, lift: +아래(가라앉음)/−위(낙하), glint: 날 끝선 반짝임 y(없으면 null). */
function blade(M, side, look, lift, glint, f) {
  const X = (c) => (side > 0 ? XI + c : -1 - XI - c);
  const put = (c, y, col) => M.set(X(c) + "," + y, col);
  const top = (c) => YS - c + lift - (c === BW - 2 ? 2 : c === BW - 3 ? 1 : 0);   // 비스듬한 코, 날 끝 열은 2px 더 솟은 뾰족 끝
  const bot = YB + lift;
  const H = bot - top(0);
  // 날 배(바깥 날이 가운데쯤 1px 불룩): 날 끝선·외곽 열이 그 줄에서 한 칸 바깥으로
  const belly = (y) => { const u = (bot - y) / H; return u > 0.28 && u < 0.72 ? 1 : 0; };
  for (let c = 0; c < BW + 1; c++) {
    const t0 = top(Math.min(c, BW - 1));
    for (let y = t0 - 1; y <= bot; y++) {
      const b = belly(y);
      const last = BW - 1 + b;                    // 이 줄의 바깥 외곽 열
      if (c > last) continue;
      // 열 역할: 0 등 외곽 · 1~2 등 · … · last-2 벼림 · last-1 날 끝선 · last 외곽
      const cc = c === last ? BW - 1 : c === last - 1 ? BW - 2 : c === last - 2 ? BW - 3 : Math.min(c, BW - 4);
      const tt = top(cc);
      if (y < tt - 1) continue;
      if (y === tt - 1) { put(c, y, C.OUT); continue; }
      const k = y - tt;
      const ry = y - lift;                       // 날 기준 y(무늬가 날과 함께 움직이게)
      const sheen = ((ry + c * 2) % 14 + 14) % 14 < 2 && cc > 2 && cc < BW - 3;
      let col;
      if (cc === 0 || cc === BW - 1) col = C.OUT;
      else if (look === "white") col = cc >= BW - 3 || k === 0 || sheen ? C.YH : C.Y;
      else if (look === "hot") {
        if (cc === BW - 2) col = C.YH;                    // 날 끝선: 백열
        else if (cc === BW - 3) col = C.Y;                // 벼림: 금
        else if (k === 0) col = C.Y;                      // 비스듬한 코 윗선
        else if (cc <= 2) col = C.ST;                     // 등: 강철(날만 달궈진다)
        else col = sheen ? C.Y : C.R;
      } else {
        if (cc === BW - 2 || k === 0) col = C.ED;
        else if (cc === BW - 3) col = sheen ? C.ED : C.ST;
        else if (cc <= 2) col = C.OUT;
        else col = sheen ? C.ED : C.ST;
      }
      put(c, y, col);
    }
  }
  // 등 꼭대기 한지 술(부적 띠): 등 안쪽(c −1, −2)으로 늘어져 흔들린다 — 무당 몸 구멍(x ≤ 29) 밖
  {
    const y0 = top(0) + 1, L = 11;
    put(-1, y0 - 1, C.R); put(0, y0 - 1, C.R);                 // 묶은 붉은 끈
    for (let k = 0; k < L; k++) {
      const sw = k > 5 ? ((f >> 1) + (k > 8 ? 1 : 0)) % 3 === 0 ? -1 : 0 : 0;   // 아래 끝만 살랑
      const y = y0 + k;
      if (k === L - 1) { put(-2 + sw, y, C.ED); continue; }      // 찢긴 끝
      put(-1 + sw, y, C.ED);
      put(-2 + sw, y, k === 2 || k === 6 ? C.R : C.ED);
      put(-3 + sw, y, C.OUT);
    }
  }
  // 등 쪽 굵은 외곽(등이 두껍다) — 맨 위 1px 은 코가 이어지게 비운다
  // 리벳(작두 축 구멍): 날 아래쪽 가운데, 금 + 외곽
  const rc = 5, ry0 = bot - 5;
  put(rc, ry0, look === "steel" ? C.ED : C.YH); put(rc - 1, ry0, C.OUT); put(rc + 1, ry0, C.OUT); put(rc, ry0 - 1, C.OUT); put(rc, ry0 + 1, C.OUT);
  // 금 고리(날목) 2줄: 날보다 1px 씩 넓다. 윗줄 금, 아랫줄 붉은 감개(먹 교차)
  for (let c = -1; c <= BW; c++) {
    const edge = c === -1 || c === BW;
    put(c, bot + 1, edge ? C.OUT : look === "steel" ? (c % 3 === 1 ? C.ED : C.ST) : c % 3 === 1 ? C.YH : C.Y);
    put(c, bot + 2, edge ? C.OUT : (c + (f >> 1)) % 2 === 0 ? C.R : C.OUT);
  }
  put(-1, bot, C.OUT); put(BW, bot, C.OUT);
  // 반짝임: 날 끝선 위 3px 백열 + 바깥으로 십자
  if (glint !== null) {
    const gy = glint + lift;
    if (gy >= top(BW - 2) && gy <= bot) {
      for (let d = -2; d <= 2; d++) if (gy + d >= top(BW - 2) && gy + d <= bot) put(BW - 2, gy + d, C.YH);
      put(BW - 3, gy, C.YH);
      put(BW, gy, C.YH); put(BW + 1, gy, C.Y); put(BW + 2, gy, C.Y);
      put(BW, gy - 1, C.Y); put(BW, gy + 1, C.Y);
    }
  }
}

/** 땅의 날 틈(고정): 날 자리 아래 먹 틈 + 옆으로 뻗는 균열. heat 0 식음 · 1 붉음 · 2 금 · 3 백열. */
function socket(p, side, heat, f, seed) {
  const X = (x) => (side > 0 ? x : -1 - x);
  const x0 = XI - 2, x1 = XI + BW + 1;
  for (let x = x0; x <= x1; x++) { p.px(X(x), 0, C.OUT); p.px(X(x), 1, C.OUT); }
  const glow = heat >= 3 ? C.YH : heat === 2 ? C.Y : heat === 1 ? C.R : null;
  if (glow) for (let x = x0 + 1; x <= x1 - 1; x++) if (heat >= 2 || (x + (f >> 1)) % 3 !== 0) p.px(X(x), 0, glow);
  // 균열 네 갈래(안·바깥, 앞쪽으로 비스듬히)
  const cr = [[x0, 1, -1, 7], [x1, 1, 1, 9], [x0 + 3, 2, -0.5, 5], [x1 - 2, 2, 0.6, 6]];
  cr.forEach(([cx, cy, dx, L], i) => {
    let x = cx, y = cy;
    for (let s = 1; s <= L; s++) {
      x += dx; if (s % 3 === 0) y += 1;
      const xx = Math.round(x);
      if (side > 0 && xx < 30) break;                 // 몸 구멍 쪽으로는 뻗지 않는다
      p.px(X(xx), y + 1, C.OUT);
      const hc = heat >= 3 ? (s < L * 0.6 ? C.YH : C.Y) : heat === 2 ? (s < L * 0.5 ? C.Y : C.R) : heat === 1 ? (s < L * 0.45 + rand(seed, i, f >> 2) * 2 ? C.R : null) : null;
      p.px(X(xx), y, hc || C.OUT);
    }
  });
}

/** px 맵 → 그리기(가라앉으면 땅 아래 줄은 잘라낸다). halo 면 바깥 1px 금 테. */
function flush(p, M, clipY, halo) {
  if (halo) {
    const H = new Map();
    for (const k of M.keys()) {
      const [x, y] = k.split(",").map(Number);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const kk = (x + dx) + "," + (y + dy);
        if (!M.has(kk)) H.set(kk, halo);
      }
    }
    for (const [k, c] of H) { const [x, y] = k.split(",").map(Number); if (y <= clipY) p.px(x, y, c); }
  }
  for (const [k, c] of M) { const [x, y] = k.split(",").map(Number); if (y <= clipY) p.px(x, y, c); }
}

export function draw(p, t, o) {
  const seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;

  // ── 선딜·낙하(f0~f4) ──
  if (f < SLAM) {
    for (const side of [-1, 1]) {
      socket(p, side, f === 0 ? 1 : 2, f, seed);
      // 하늘의 날끝 반짝임(떨어질 자리 바로 위): f0 은 높이 작은 금 십자
      const X = (x) => (side > 0 ? x : -1 - x);
      if (f === 0) {
        const gx = X(XI + BW - 2), gy = -58;
        p.px(gx, gy, C.YH); p.px(gx - 1, gy, C.Y); p.px(gx + 1, gy, C.Y); p.px(gx, gy - 1, C.Y); p.px(gx, gy + 1, C.Y);
        // 떨어질 길 점선(금, 위에서 아래로)
        for (let y = -52; y <= -12; y += 5) p.px(X(XI + BW - 2), y, C.Y);
      } else {
        const lift = [0, -30, -14, -4, 0][f];
        const M = new Map();
        blade(M, side, "steel", lift, null, f);
        flush(p, M, 0, null);
        // 속도선: 날 코 위로 금·백 줄
        for (const c of [2, 5, BW - 2]) {
          const x = X(XI + c), y0 = YS - c + lift - 2;
          for (let k = 0; k < 10 - f * 2; k++) p.px(x, y0 - k, k < 3 ? C.YH : C.Y);
        }
      }
    }
    return;
  }

  // ── 내리침 이후 ──
  let look, lift = 0, halo = null;
  if (f === SLAM) { look = "white"; lift = 2; halo = C.Y; }
  else if (f < BLINK) { look = "hot"; lift = f === SLAM + 1 ? -1 : 0; }
  else if (f < COOL) look = f % 2 === 1 ? "steel" : "hot";
  else { look = "steel"; lift = [3, 9, 17, 27, 38][f - COOL]; }

  const heat = f === SLAM ? 3 : f <= SLAM + 2 ? 2 : f < COOL ? (look === "hot" ? 1 : 0) : 0;
  for (const side of [-1, 1]) socket(p, side, heat, f, seed);

  // 날 반짝임: 두 날이 번갈아(오른쪽 f8~, 왼쪽 f13~), 날 끝선을 아래에서 위로 4프레임에 걸쳐 오른다
  const glintOf = (side) => {
    if (look !== "hot") return null;
    const ph = (f - 8 - (side < 0 ? 5 : 0) + 20) % 10;
    if (f < 8 || ph > 3) return null;
    return lerp(YB - 2, YS - (BW - 2) + 3, ph / 3);
  };
  for (const side of [-1, 1]) {
    const M = new Map();
    blade(M, side, look, lift, glintOf(side), f);
    flush(p, M, 0, halo);
  }

  // 내리침 땅 터짐(f5~f9): 날 밑동에서 바깥·위로 튀는 불꽃(머리 밝음, 중력) + 흙먼지 덩이
  if (f >= SLAM && f <= SLAM + 5) {
    const u = (t - SLAM / FPS);
    for (const side of [-1, 1]) {
      const X = (x) => (side > 0 ? x : -1 - x);
      for (let i = 0; i < 12; i++) {
        const out = i % 3 !== 0;                                         // 2/3 바깥으로, 1/3 날을 따라 위로
        const bx = out ? XI + BW + 1 : XI + 4 + (i % 4);
        const vx = out ? lerp(40, 110, rand(seed, side, i, 1)) : lerp(-20, 30, rand(seed, side, i, 2));
        const vy = out ? -lerp(40, 120, rand(seed, side, i, 3)) : -lerp(140, 220, rand(seed, side, i, 4));
        const life = lerp(0.14, 0.26, rand(seed, side, i, 5));
        if (u > life) continue;
        const x = bx + vx * u, y = -1 + vy * u + 380 * u * u;
        const px = x - vx * 0.02, py = y - (vy + 760 * u) * 0.02;
        const xs = X(Math.round(x)), xp = X(Math.round(px));
        if (Math.abs(xs) < 31 && y > -56) continue;
        const a = u / life;
        p.line(xp, Math.round(py), xs, Math.round(y), a < 0.4 ? C.Y : C.R);
        p.px(xs, Math.round(y), a < 0.5 ? C.YH : C.Y);
      }
      // 흙먼지: 밑동 양옆으로 밀리는 2×2 덩이(한지 윗면 + 강철 아랫면) → 강철만 → 사라짐
      if (f <= SLAM + 3) {
        const k = f - SLAM;
        for (const [bx, dir] of [[XI - 3, -1], [XI + BW + 2, 1]]) {
          for (let j = 0; j < 2; j++) {
            const x = bx + dir * (2 + k * (3 + j * 2)), y = -1 - j * 2 - (k > 1 ? 1 : 0);
            if (side > 0 && x < 31) continue;
            if (k < 2) { p.px(X(x), y, C.ED); p.px(X(x + dir), y, C.ED); }
            p.px(X(x), y + 1, C.ST); p.px(X(x + dir), y + 1, C.ST);
          }
        }
      }
    }
  }

  // 무적 동안 불티: 날 끝선·코에서 피어올라(금 → 적) 흔들리며 식는다
  if (f > SLAM && f < COOL) {
    for (const side of [-1, 1]) {
      const X = (x) => (side > 0 ? x : -1 - x);
      for (let i = 0; i < 14; i++) {
        const born = SLAM + 1 + Math.floor(rand(seed, side, i, 7) * (COOL - SLAM - 4)), age = f - born;
        if (age < 0 || age > 5) continue;
        const c = Math.floor(rand(seed, side, i, 8) * BW);
        const onNose = i % 3 === 0;
        const bx = onNose ? XI + c : XI + BW - 1 + (i % 2);
        const by = onNose ? YS - c - 2 : lerp(YB - 2, YS - BW, rand(seed, side, i, 9));
        const x = bx + Math.round(Math.sin(age * 1.3 + i) * 1.2) + (onNose ? 0 : 1);
        const y = Math.round(by - age * 3);
        if (y < -64) continue;
        p.px(X(x), y, age < 2 ? C.YH : age < 4 ? C.Y : C.R);
        if (age < 3) p.px(X(x), y + 1, age < 1 ? C.Y : C.R);
      }
    }
  }
}
