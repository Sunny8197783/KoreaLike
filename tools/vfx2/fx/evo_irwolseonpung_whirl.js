// 일월선풍 회오리(진화 M7, 루프): 무당 둘레를 공전하는 해(日)·달(月) 회오리 — 판정 원(반경 o.r = whirl_r × 도량·단계) 크기.
//   · 판정 끝 = 바깥 1px 먹 + 도는 빛 고리(조각 6개가 돈다) → 어디까지 깎는지 늘 보인다
//   · 안쪽 = 부채 돌풍과 같은 바람결이 세 갈래 나선 팔로 감겨 돈다(앞날 흰 · 몸 한지 · 꼬리 먹) — 부채 바람이 회오리가 된 것
//   · 가운데 = 해(금 원판 + 도는 빛살) 또는 달(밤빛 원판 위 흰 초승달) 문장. 쓸려 들어오는 종이 조각·금 부스러기가 나선으로 빨려 든다
// o.kind: "sun"(금 강조) | "moon"(흰·은 강조). 원점 = 회오리 중심 = 판정 원 중심. 루프 12프레임(16fps) = 팔 세 갈래가 120° 돈다.
import { hex, clamp, lerp, rand } from "../../vendor/pixelfx/src/core/index.js";
import { sun, moon } from "./evo_irwolseonpung_lib.js";

const FPS = 16, N = 12, ARMS = 3, SECT = (Math.PI * 2) / ARMS;

// 6색씩. 해: 먹 · 한지 그늘 · 한지 · 금 · 옅은 금 · 흰 / 달: 먹 · 밤(먹 5) · 한지 그늘 · 백 그늘 · 한지 밝음 · 흰
const PAL = {
  sun: { OUT: hex("#1a1a1a"), D: hex("#857154"), M: hex("#d2c19c"), A: hex("#e8b931"), H: hex("#fff1b8"), W: hex("#f2ece0") },
  moon: { OUT: hex("#1a1a1a"), N: hex("#3f3654"), D: hex("#857154"), M: hex("#d6cfc1"), H: hex("#e9dcc0"), W: hex("#f2ece0") },
};

export const meta = {
  name: "Irwolseonpung whirl (M7 evo)",
  desc: "A sun (or moon) whirlwind the size of its true hit circle: three spiral wind arms with white leading edges turn inside a rotating ring of light, paper flecks spiral in, and a gold sun / white crescent moon sits in the eye.",
  tags: ["nk2", "weapon_white", "evolution", "whirl", "wind", "loop"], size: [120, 120], origin: [60, 60],
  duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 56, kind: "sun", seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const wrap = (a) => ((a % SECT) + SECT) % SECT;

export function draw(p, t, o) {
  const C = PAL[o.kind === "moon" ? "moon" : "sun"], isSun = o.kind !== "moon";
  const R = Math.round(o.r), f = Math.floor(t * FPS + 1e-6) % N, seed = o.seed;
  const rot = (f / N) * SECT;                          // 팔·고리 회전(시계 방향 = 공전 방향)
  const s = clamp(R / 56, 0.8, 1.3);
  const rc = Math.round(clamp(R * 0.2, 10, 13));       // 눈(문장) 둘레
  const TW = 2.5;                                      // 나선 비틀림(안쪽이 앞선다 → 팔이 바깥으로 끌린다)
  const ACC = isSun ? C.A : C.W;                       // 강조: 해 = 금, 달 = 흰

  // ① 나선 팔(세 갈래 큰 팔 + 사이사이 가는 팔 셋): 앞날 1px 흰 → 강조 2px → 몸(밝음→한지) → 그늘 → 먹 1px.
  //    바깥으로 갈수록 가늘어져 판정 끝 고리에 녹아든다. 가는 팔은 그늘 몸에 밝은 앞날만(층이 겹쳐 회오리의 부피가 보이게).
  const rOut = R - 3;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y);
    if (d < rc + 1.5 || d > rOut) return;
    const k = (d - rc) / (rOut - rc);                  // 0 안 → 1 바깥
    const g = Math.atan2(y, x);
    const lead = rot + TW * (1 - k);                   // 이 반경에서 큰 팔 앞날의 각
    const sb = wrap(lead - g) * d;                     // 큰 팔 앞날 뒤로 몇 px
    const w = lerp(9, 2.6, Math.pow(k, 0.75)) * s;     // 큰 팔 폭(px)
    if (sb < 1) return k > 0.93 ? C.M : C.W;
    if (sb < 3 && sb < w - 1) return k < 0.8 ? ACC : C.H;
    if (sb < w * 0.6) return C.H;
    if (sb < w - 1) return C.M;
    if (sb < w) return C.D;
    if (sb < w + 1) return k < 0.9 ? C.OUT : undefined;
  });

  // ①' 가는 팔 셋(큰 팔 사이, 반 칸 뒤): 이어진 1px 나선 두 줄 — 앞 밝음 · 뒤 그늘. 반경 0.15~0.9, 끝은 그늘로 사라진다.
  for (let c = 0; c < ARMS; c++) {
    const pts = [], pts2 = [];
    for (let i = 0; i <= 40; i++) {
      const k = lerp(0.14, 0.9, i / 40), d = rc + k * (rOut - rc);
      const a = rot + SECT * (c + 0.5) + TW * 1.1 * (1 - k);
      pts.push([Math.cos(a) * d, Math.sin(a) * d]);
      const a2 = a - 1.15 / d;
      pts2.push([Math.cos(a2) * d, Math.sin(a2) * d]);
    }
    for (let i = 1; i < pts.length; i++) {
      const u = i / (pts.length - 1);
      if (u < 0.75) p.line(pts2[i - 1][0], pts2[i - 1][1], pts2[i][0], pts2[i][1], C.D);
      p.line(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], u < 0.2 ? C.M : u < 0.55 ? C.H : u < 0.8 ? C.M : C.D);
    }
  }

  // ② 판정 끝: 2px 빛 고리(조각 6개가 돈다 · 머리 흰 · 몸 강조 · 꼬리 한지) + 바깥 먹 1px, 안 먹 1px(조각 머리 쪽).
  //    틈은 1px 그늘만 — 원 전체가 늘 읽힌다.
  const NSEG = 6, segA = (Math.PI * 2) / NSEG;
  p.shade(-R - 2, -R - 2, R + 2, R + 2, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > R + 1.5 || d < R - 2.5) return;
    const g = Math.atan2(y, x);
    const u = ((((g - rot * 0.5) % segA) + segA) % segA) / segA;   // 조각 안 위치(0 꼬리 → 1 머리)
    const on = u > 0.3;
    if (d > R + 0.5) return C.OUT;
    if (d > R - 0.5) return !on ? C.D : u > 0.94 ? C.W : u > 0.8 ? C.H : u > 0.45 ? ACC : C.M;
    if (d > R - 1.5) return !on ? undefined : u > 0.94 ? C.H : u > 0.6 ? ACC : u > 0.45 ? C.M : C.D;
    if (on && u > 0.45) return C.OUT;
  });

  // ③ 빨려 드는 종이 조각: 3겹 대칭 2벌 — 바깥에서 나선으로 눈까지(한 루프에 한 번). 2px 조각 + 지나온 자리 3px 그늘 꼬리.
  for (let i = 0; i < 2; i++) {
    const ph0 = rand(seed, i, 1), a0 = rand(seed, i, 2) * SECT;
    for (let c = 0; c < ARMS; c++) {
      const ph = (f / N + ph0 + c * 0.37) % 1;
      const rr = lerp(R - 6, rc + 3, Math.pow(ph, 0.9));
      if (rr < rc + 4) continue;
      const a = a0 + c * SECT + ph * 2.6;           // 회전(rot)을 빼야 루프 이음매가 없다(위상이 한 바퀴 돌면 제자리)
      const hx = Math.round(Math.cos(a) * rr), hy = Math.round(Math.sin(a) * rr);
      const a1 = a - 4.5 / rr, r1 = rr + 1.5;
      const tx = Math.cos(a1) * r1, ty = Math.sin(a1) * r1;
      p.line(tx, ty, hx, hy, (u) => (u > 0.6 ? C.M : C.D));
      p.px(hx, hy, C.W); p.px(hx + 1, hy, ACC); p.px(hx, hy + 1, ACC); p.px(hx + 1, hy + 1, C.D);
    }
  }

  // ④ 눈: 먹 고리(팔이 시작하는 자리) + 문장
  p.shade(-rc - 2, -rc - 2, rc + 2, rc + 2, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > rc + 1.5 || d < rc - 0.5) return;
    return d > rc + 0.5 ? C.OUT : C.D;
  });
  const rs = Math.round(clamp(R * 0.1, 5, 7));
  if (isSun) {
    sun(p, 0, 0, rs, rot * 1.5, { OUT: C.OUT, G: C.A, P: C.H, W: C.W, ray: C.A, rayTip: C.H }, 8);
  } else {
    // 밤빛 원판 위 흰 초승달 + 깜박이는 별 두 점
    moon(p, 0, 0, rs + 2, -0.6 + Math.sin((f / N) * Math.PI * 2) * 0.12, { OUT: C.OUT, body: C.W, shade: C.H, back: C.N }, 0.78, 0.76);
    const tw = f % 4;
    for (const [sx, sy, ph] of [[-rs - 3, -2, 0], [2, rs + 3, 2]]) {
      if ((tw + ph) % 4 < 2) { p.px(sx, sy, C.W); p.px(sx - 1, sy, C.M); p.px(sx + 1, sy, C.M); p.px(sx, sy - 1, C.M); p.px(sx, sy + 1, C.M); }
      else p.px(sx, sy, C.M);
    }
  }
}
