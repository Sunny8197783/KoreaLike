// 작두다리 날(결합 M7, 소품): 작두타기 + 길베 — 무당 발밑에 흰 길베가 좌우로 펼쳐지고 그 위에 쌍 작두날이 '척' 박힌다.
// 무당이 날 위에 선 1초(무적 invuln 1.0) 동안 날은 금빛 머리로 달궈져 빛나고 반짝임이 두 번 달리며, 몸 양옆으로 금·흰 넋빛이 오른다.
// 무적이 끝날 무렵 강철빛으로 깜빡이며 식고 가라앉고, 길베는 가운데로 말려 들어간다. 바탕 작두날(jakdu_blades.js)의 쌍날 집안 모양 +
// 금빛 달굼 · 흰 길베 · 넋빛으로 '큰' 판.
// 프레임(20fps): f0~f4 선딜(길베가 가운데서 좌우로 풀림 · 틀 틈 달굼) · f5 내리침(흰 불빛 날) · f6~f25 무적 1.0초 · f24~25 깜빡 · f26~f28 식어 가라앉음.
// 32×32(무당 몸 구멍 규칙에 잘리지 않게), 피벗 = 발(판정 중심) (16, 19). 6색: 먹 #221c2e · 강철 #544a6b · 적 · 금 · 옅은 금 · 백.
import { hex, clamp, rand } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  INK: hex("#221c2e"), ST: hex("#544a6b"), R: hex("#c8322d"), G: hex("#e8b931"), LG: hex("#f5d66b"), W: hex("#f2ece0"),
};
const FPS = 20, N = 29, SLAM = 5, COOL = 26;

export const meta = {
  name: "Union jakdu-dari blades (M7)",
  desc: "Jakdu-dari: a white gilbe cloth unrolls left and right under the shaman's feet and twin straw-cutter blades bite into it edge-up, white-hot on the slam, gold-hot with running glints and rising gold and white soul sparks for the one second of invulnerability, then blink to steel, sink, and the cloth rolls back in.",
  tags: ["nk2", "weapon_red", "union", "ground", "blade", "prop", "one-shot"], size: [32, 32], origin: [16, 19], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 9 },
};

/** 작두날 하나(옆모습, 날이 위) — 리뷰 2차: 6줄 꽉 찬 붉은 판이 1배에서 '상자·받침대'로 읽혀, 칼 모양으로 다시 그렸다.
 *  자루 쪽 4줄 → 끝 쪽으로 위 날선이 내려와 1줄 뾰족 끝(쐐기 = 칼), 맨 윗줄 = 1px 날선(백열/금/한지), 아래 = 먹 등줄.
 *  dir +1: 자루 왼쪽·끝 오른쪽, −1: 거꾸로. 자루는 끝 반대쪽에서 위·바깥으로 비스듬히 솟은 지렛대(금 고리 + 흰 길베 술) — 작두 표지.
 *  look: slit·glow(땅 틈) · white(내리침) · hot(무적) · steel(식음). rise 0..1.25 = 날 높이 배율. */
function blade(p, x0, x1, by, dir, rise, look, glint) {
  const L = x1 - x0;
  const slit = look === "slit" || look === "glow";
  for (let x = x0 - 1; x <= x1 + 1; x++) {           // 땅 틈(날이 박힌 홈)
    p.px(x, by + 1, slit ? (look === "slit" && x % 3 === 0 ? C.ST : x % 4 === 1 ? C.LG : C.G) : C.INK);
    p.px(x, by + 2, C.INK);
  }
  if (slit || rise <= 0) return;
  const hAt = (x) => {                                 // 쐐기 높이: 자루 쪽 60% 는 4, 끝으로 1
    const u = dir > 0 ? (x - x0) / L : (x1 - x) / L;
    const h0 = u < 0.6 ? 4 : Math.round(4 - 3 * ((u - 0.6) / 0.4));
    return Math.max(1, Math.round(h0 * rise));
  };
  for (let x = x0; x <= x1; x++) {
    const h = hAt(x), ty = by - h + 1;
    p.px(x, ty - 1, C.INK);
    for (let y = ty; y <= by; y++) {
      const k = y - ty;
      // 날선에서 등으로 단계 그라데이션(점 무늬 없음 — 1배에서 잡티로 보였다): 백 → 옅은 금 → 금 → 적(달군 등)
      let c;
      if (look === "white") c = k === 0 ? C.W : C.LG;
      else if (look === "hot") c = k === 0 ? C.W : k === 1 ? C.LG : k === 2 ? C.G : C.R;
      else c = k === 0 ? C.W : C.ST;
      if (k === 0 && glint !== null && Math.abs(x - glint) <= 1) c = x === glint ? C.W : C.LG;
      p.px(x, y, c);
    }
  }
  // 끝·자루 끝 외곽
  const tip = dir > 0 ? x1 + 1 : x0 - 1, back = dir > 0 ? x0 - 1 : x1 + 1;
  p.px(tip, by, C.INK);
  for (let y = by - Math.max(1, Math.round(4 * rise)); y <= by; y++) p.px(back, y, C.INK);
  // 지렛대 자루: 날 뒤끝 윗모서리에서 바깥·위로 5칸(2px 굵기), 2번째 칸 금 고리, 끝에 흰 길베 술 2줄
  const sx = -dir, hx0 = back, hy0 = by - Math.max(1, Math.round(4 * rise)) + 1;
  for (let i = 1; i <= 4; i++) {
    const x = hx0 + sx * i, y = hy0 - i;
    const steel = look === "steel";
    const col = i === 2 ? C.W : steel ? C.ST : C.LG;            // 금 감은 자루(윗빛) · 2번째 칸 흰 고리
    p.px(x, y, col); p.px(x, y + 1, i === 2 ? C.LG : steel ? C.ST : look === "hot" && i === 1 ? C.R : C.G);
    p.px(x, y - 1, C.INK); p.px(x + sx, y, C.INK); p.px(x - sx, y + 2, C.INK);
  }
  const ex = hx0 + sx * 5, ey = hy0 - 5;
  p.px(ex, ey, C.INK); p.px(ex, ey + 1, C.INK);
  // 술: 자루 끝에서 아래로 늘어진 흰 천 두 가닥(살랑)
  for (let k = 0; k < 4; k++) {
    const sw = k >= 2 && (glint !== null ? glint & 1 : 0) ? sx : 0;
    p.px(ex + sx + sw, ey + 1 + k, k === 3 ? C.LG : C.W);
    if (k < 3) p.px(ex + sw, ey + 2 + k, C.LG);
  }
  if (glint !== null && glint >= x0 && glint <= x1) {
    const gy = by - hAt(glint) + 1;
    p.px(glint, gy - 2, C.W); p.px(glint, gy - 3, C.LG); p.px(glint - 1, gy - 2, C.LG); p.px(glint + 1, gy - 2, C.LG);
  }
}

/** 길베(흰 천 길): 발 앞 땅에 가로로 깔린 천. ext = 가운데서 양끝까지 반폭(0..15), f = 프레임(끝 펄럭임), roll = 끝에 말린 천 뭉치. */
function cloth(p, ext, f, roll) {
  if (ext < 1) return;
  const Y = 9;                                       // 천 윗줄(앞 날 틈 바로 아래)
  for (let x = -ext; x <= ext; x++) {
    const tail = Math.abs(x) > ext - 4;              // 양끝 4px 는 펄럭인다
    const dy = tail && !roll ? ((Math.floor(f / 2) + (x > 0 ? 0 : 1) + Math.abs(x)) % 2) * (Math.abs(x) > ext - 2 ? 1 : 0) : 0;
    const crease = (x + 40) % 5 === 0;
    p.px(x, Y - 1 + dy, C.INK);
    p.px(x, Y + dy, C.W);
    p.px(x, Y + 1 + dy, crease ? C.LG : C.W);
    p.px(x, Y + 2 + dy, crease ? C.G : C.LG);
    p.px(x, Y + 3 + dy, C.INK);
  }
  // 끝 처리: 말린 뭉치(펼쳐지는 중) 또는 갈라진 술 끝
  for (const sd of [-1, 1]) {
    const ex = sd * (ext + 1);
    if (roll) {
      for (let y = Y - 1; y <= Y + 3; y++) { p.px(ex, y, y === Y - 1 || y === Y + 3 ? C.INK : y === Y ? C.W : C.LG); p.px(ex + sd, y, C.INK); }
    } else {
      p.px(ex, Y + 1 + ((f >> 1) % 2), C.W); p.px(ex, Y + 2 + ((f >> 1) % 2), C.INK);
    }
  }
}

export function draw(p, t, o) {
  const seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const BACK = { x0: -9, x1: 8, by: -1, dir: -1 }, FRONT = { x0: -9, x1: 11, by: 6, dir: 1 };

  // 길베: 선딜 동안 가운데서 풀려 나와(말린 뭉치) f4 에 양끝까지 → 식을 때 다시 말려 들어감
  let ext, roll = false;
  if (f < SLAM) { ext = [3, 6, 9, 12, 14][f]; roll = f < 4; }
  else if (f < COOL) ext = 14;
  else { ext = [10, 6, 3][f - COOL]; roll = true; }

  if (f < SLAM) {
    for (const B of [BACK, FRONT]) blade(p, B.x0, B.x1, B.by, B.dir, 0, f === 0 ? "slit" : "glow", null);
    cloth(p, ext, f, roll);
    if (f >= 2) for (let i = 0; i < 4; i++) {
      const x = Math.round(-12 + rand(seed, i, 1) * 24), y = FRONT.by - 1 - ((f - 2 + i) % 3);
      p.px(x, y, i % 2 ? C.LG : C.G);
    }
    return;
  }

  let look, rise, glint = null, glintB = null;
  if (f === SLAM) { look = "white"; rise = 1.25; }
  else if (f < COOL) {
    look = f >= COOL - 2 && f % 2 === 1 ? "steel" : "hot";
    rise = f === SLAM + 1 ? 1.1 : 1;
    // 반짝임 두 바퀴(무적 1초 동안): 앞 날 왼→오른, 뒤 날 오른→왼
    const g = (f - (SLAM + 1)) % 10;
    if (g < 5) glint = -12 + g * 6;
    if (g >= 4 && g < 9) glintB = 11 - (g - 4) * 6;
  } else { look = "steel"; rise = [0.75, 0.5, 0.25][f - COOL]; }

  blade(p, BACK.x0, BACK.x1, BACK.by, BACK.dir, rise, look, glintB);
  cloth(p, ext, f, roll);
  blade(p, FRONT.x0, FRONT.x1, FRONT.by, FRONT.dir, rise, look, glint);

  // 내리침 불꽃(f5~f7): 날끝에서 위·바깥으로 튀는 짧은 획
  if (f >= SLAM && f <= SLAM + 2) {
    const u = (f - SLAM) / 3;
    for (let i = 0; i < 10; i++) {
      const side = i % 2 ? 1 : -1, bx = side * (9 + (i >> 1) * 2), by = i < 5 ? FRONT.by - 5 : BACK.by - 4;
      const L = 2 + Math.round(rand(seed, i, 3) * 2);
      const d = 1 + u * 7 + rand(seed, i, 4) * 2;
      const ax = side * (0.5 + rand(seed, i, 5) * 0.5), ay = -1;
      const hx = bx + ax * d, hy = by + ay * d;
      if (Math.abs(hx) > 15 || hy < -19) continue;
      p.line(hx - ax * L, hy - ay * L, hx, hy, f === SLAM ? C.LG : C.G);
      p.px(hx, hy, f === SLAM ? C.W : C.LG);
    }
  }

  // 무적 동안 넋빛·불티: 날 양끝(몸 바깥 |x| ≥ 10)에서 몸 옆으로 피어오른다. 금 불티와 흰 넋빛(작은 별)이 섞인다.
  if (f > SLAM && f < COOL + 1) {
    for (let i = 0; i < 30; i++) {
      const born = SLAM + 1 + Math.floor(rand(seed, i, 7) * 19), age = f - born;
      if (age < 0 || age > 5) continue;
      const side = i % 2 ? 1 : -1;
      const x = side * (10 + Math.floor(rand(seed, i, 8) * 5)) + (age >= 3 ? side : 0);
      const y = (i % 4 < 2 ? FRONT.by - 4 : BACK.by - 5) - age * 3;
      if (y < -18) continue;
      const soul = i % 3 === 0;
      if (soul) {
        p.px(x, y, age < 3 ? C.W : C.LG);
        if (age < 2) { p.px(x - 1, y, C.LG); p.px(x + 1, y, C.LG); p.px(x, y - 1, C.LG); p.px(x, y + 1, C.LG); }
        else if (age < 4) p.px(x, y + 1, C.G);
      } else {
        p.px(x, y, age < 2 ? C.W : age < 4 ? C.LG : C.G);
        if (age < 4) p.px(x, y + 1, age < 2 ? C.LG : C.G);
      }
    }
  }
}
