// 작두 날(M7 재제작, 소품): 작두타기 — 무당 발밑에 쌍 작두날이 날을 세우고 '척' 박힌다. 무당이 날 위에 선 동안(무적) 날이 붉게 달궈져
// 빛나고 날끝에서 불티가 몸 양옆으로 피어오른다 → 무적이 끝날 무렵 날이 강철빛으로 식으며 땅속으로 가라앉는다.
// 프레임 배치(20fps): f0~f4 선딜(땅의 작두틀 틈이 붉게 달아오름) · f5 내리침(흰 불빛 날 + 불꽃) · f6~f15 무적 0.5초(달군 날 + 반짝임 + 불티)
// · f16~f18 식어 가라앉음. 32×32 이하(무당 몸 구멍 규칙에 잘리지 않게), 피벗 = 발(판정 중심).
// 6색: 외곽 #1a1a1a · 먹 #544a6b(강철·틀) · 한지 #e9dcc0(날빛) · 적 #c8322d · 적 밝음 #f4a183 · 황백 #fff1b8.
import { hex, clamp, rand, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), ST: hex("#544a6b"), ED: hex("#e9dcc0"), R: hex("#c8322d"), RP: hex("#f4a183"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 19, SLAM = 5, COOL = 16;

export const meta = {
  name: "Jakdu blades (M7)",
  desc: "Jakdu-tagi: twin straw-cutter blades bite into the ground edge-up under the shaman's feet, white-hot on the slam, glowing red-hot with a running glint and sparks rising beside the body while invulnerable, then cooling to steel and sinking away.",
  tags: ["nk2", "weapon_red", "ground", "blade", "prop", "one-shot"], size: [32, 32], origin: [16, 23], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

/**
 * 작두날 하나(정면, 날이 위): cx 가운데, by 틀(땅) 줄, len 길이, fh 날 높이, rise 0..1(땅 위로 나온 정도).
 * look: "slit" 틈만 · "white" 흰 불빛 · "hot" 달군 날 · "steel" 식은 날. glint: 반짝이는 날 위치(x, 없으면 null).
 */
function blade(p, cx, by, len, fh, rise, look, glint) {
  const half = Math.floor(len / 2);
  const x0 = cx - half, x1 = cx + half;
  // 작두틀(땅에 박힌 나무): 윗줄 먹빛(선딜·달굼이면 틈이 붉다), 아랫줄 외곽
  const slit = look === "slit" || look === "glow";
  for (let x = x0 - 2; x <= x1 + 2; x++) {
    p.px(x, by, slit ? (look === "slit" && x % 3 === 0 ? C.ST : C.R) : C.ST);
    p.px(x, by + 1, C.OUT);
  }
  p.px(x0 - 3, by, C.OUT); p.px(x1 + 3, by, C.OUT);
  if (slit || rise <= 0) return;
  // 날 옆모습: 위 날빛은 곧고 길며, 오른쪽 끝은 날이 앞으로 뻗은 비스듬한 코(위 줄이 가장 길다), 왼쪽은 자루 소켓(곧게)
  const h = Math.max(1, Math.round(fh * rise));
  const ty = by - h;
  const rowEnd = (y) => x1 - (y - ty);               // 위 줄일수록 오른쪽으로 길다
  // 외곽
  for (let x = x0 - 1; x <= x1 + 1; x++) p.px(x, ty - 1, C.OUT);
  for (let y = ty; y < by; y++) { p.px(x0 - 1, y, C.OUT); p.px(rowEnd(y) + 1, y, C.OUT); }
  // 날 몸: 날빛(맨 윗줄) · 둘째 줄 · 몸 · 아랫줄(틀에 박힌 그림자) + 비스듬한 빛 줄(강철 광택)
  for (let y = ty; y < by; y++) {
    const k = y - ty;
    for (let x = x0; x <= rowEnd(y); x++) {
      const sheen = ((x - x0) + k) % 11 === 3 || ((x - x0) + k) % 11 === 4;
      let c;
      if (look === "white") c = k === 0 ? C.YH : k === 1 ? C.RP : C.R;
      else if (look === "hot") c = k === 0 ? C.RP : k === 1 ? C.R : y === by - 1 ? C.OUT : sheen && k > 0 ? C.R : C.ST;
      else c = k === 0 ? C.ED : y === by - 1 ? C.OUT : sheen && k > 0 ? C.ED : C.ST;
      if (k === 0 && glint !== null && Math.abs(x - glint) <= 1) c = C.YH;
      p.px(x, y, c);
    }
  }
  // 자루(왼쪽 위로 비스듬히 솟은 지렛대 + 붉은 감개)
  const hx = x0 - 1, hy = ty + 1;
  for (let i = 1; i <= 4; i++) {
    const x = hx - i, y = hy - i;
    p.px(x, y, i === 2 ? C.R : C.ST); p.px(x + 1, y, C.OUT); p.px(x - 1, y, C.OUT); p.px(x, y - 1, C.OUT);
  }
  // 반짝임 십자(날 위)
  if (glint !== null && glint >= x0 && glint <= x1) {
    p.px(glint, ty - 1, C.YH); p.px(glint, ty - 2, C.RP); p.px(glint - 1, ty - 1, C.RP); p.px(glint + 1, ty - 1, C.RP);
  }
}

export function draw(p, t, o) {
  const seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;

  // 쌍 날: 뒤 날(위·짧게, 무당 발 뒤) / 앞 날(아래·길게, 발 앞으로 드러남)
  const BACK = { cx: 2, by: -1, len: 22, fh: 5 }, FRONT = { cx: 1, by: 6, len: 24, fh: 5 };

  if (f < SLAM) {
    // 선딜: 작두틀 틈이 달아오른다(f0 점선 → f1 실선 → 불씨)
    for (const B of [BACK, FRONT]) blade(p, B.cx, B.by, B.len, B.fh, 0, f === 0 ? "slit" : "glow", null);
    if (f >= 1) for (const B of [BACK, FRONT]) for (let x = -10; x <= 10; x += 5) p.px(B.cx + x + (f % 2), B.by, C.RP);
    if (f >= 2) for (let i = 0; i < 4; i++) {
      const x = Math.round(-13 + rand(seed, i, 1) * 26), y = FRONT.by - 1 - ((f - 2 + i) % 3);
      p.px(x, y, C.RP);
    }
    return;
  }

  let look, rise, glint = null, glintB = null;
  if (f === SLAM) { look = "white"; rise = 1.25; }
  else if (f < COOL) {
    look = f >= COOL - 2 && f % 2 === 1 ? "steel" : "hot";   // 끝 무렵 깜빡이며 식음(무적이 곧 끝난다)
    rise = f === SLAM + 1 ? 1.1 : 1;
    // 반짝임: 앞 날 왼→오른 쪽으로 한 번, 뒤 날 오른→왼으로 한 번
    const g = f - (SLAM + 1);
    if (g >= 0 && g < 5) glint = -12 + g * 6;
    if (g >= 4 && g < 9) glintB = 11 - (g - 4) * 6;
  } else { look = "steel"; rise = [0.75, 0.5, 0.25][f - COOL]; }

  blade(p, BACK.cx, BACK.by, BACK.len, BACK.fh, rise, look, glintB);
  blade(p, FRONT.cx, FRONT.by, FRONT.len, FRONT.fh, rise, look, glint);

  // 내리침 불꽃(f5~f7): 날끝에서 위·바깥으로 튀는 짧은 획
  if (f >= SLAM && f <= SLAM + 2) {
    const u = (f - SLAM) / 3;
    for (let i = 0; i < 8; i++) {
      const side = i % 2 ? 1 : -1, bx = side * (9 + (i >> 1) * 2), by = i < 4 ? FRONT.by - 4 : BACK.by - 4;
      const L = 2 + Math.round(rand(seed, i, 3) * 2);
      const d = 1 + u * 7 + rand(seed, i, 4) * 2;
      const ax = side * (0.5 + rand(seed, i, 5) * 0.5), ay = -1;
      const hx = bx + ax * d, hy = by + ay * d;
      if (Math.abs(hx) > 15 || hy < -23) continue;
      p.line(hx - ax * L, hy - ay * L, hx, hy, f === SLAM ? C.RP : C.R);
      p.px(hx, hy, f === SLAM ? C.YH : C.RP);
    }
  }

  // 무적 동안 불티: 날 양끝(몸 바깥 |x| ≥ 10)에서 몸 옆으로 피어오른다(2px 꼬리, 오르며 식음)
  if (f > SLAM && f < COOL + 1) {
    for (let i = 0; i < 16; i++) {
      const born = SLAM + 1 + Math.floor(rand(seed, i, 7) * 9), age = f - born;
      if (age < 0 || age > 5) continue;
      const side = i % 2 ? 1 : -1;
      const x = side * (10 + Math.floor(rand(seed, i, 8) * 5)) + (age >= 3 ? side : 0);
      const y = (i % 4 < 2 ? FRONT.by - 3 : BACK.by - 4) - age * 3;
      if (y < -23) continue;
      p.px(x, y, age < 2 ? C.YH : age < 4 ? C.RP : C.R);
      if (age < 4) p.px(x, y + 1, age < 2 ? C.RP : C.R);
      if (age === 1) { p.px(x - 1, y, C.RP); p.px(x + 1, y, C.RP); p.px(x, y - 1, C.RP); }   // 갓 튄 불티는 작은 십자
    }
  }
}
