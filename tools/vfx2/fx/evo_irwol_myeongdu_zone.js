// 일월명두 광명 구역(M7 진화): 거울마다 반경 light_r(2u = 64px) 바닥 빛 웅덩이 — 어둑시니가 자라지 못하는 자리. 루프, 1배, 피벗 = 거울 바닥 자리(구역 중심).
// 바닥 층(draw_ground)이라 가볍게: 판정 원 위 금 점선 테(천천히 돈다) + 테 위 해 · 달 표지 둘(맞은편) + 안쪽 아주 옅은 둘째 점선 테
// + 안에서 빛 티끌이 하나씩 피어올라 사라진다(어둠을 태운다). 면을 칠하지 않는다(귀신·바닥이 그대로 보인다).
// 2초 루프(24f @12fps): 점선은 한 주기(1/16 바퀴)만큼 돌아 처음과 이어진다.
// 6색: #6a4a12 #a97c1b #e8b931 #f5d66b #fff1b8 #c8322d.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./evo_irwol_myeongdu_lib.js";

const FPS = 12, N = 24;
export const meta = {
  name: "Irwol Myeongdu light zone (M7 evolution)",
  desc: "A light-ward circle on the ground around each evolved mirror at its true radius: a slowly turning dashed gold rim with a small red sun mark and a pale moon mark opposite each other on it, a faint inner dotted ring, and light motes rising one by one inside and fading out. No filled area.",
  tags: ["nk2", "zone", "weapon_white", "light", "loop", "evolution", "ground"], size: [136, 136], origin: [68, 68], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 64, seed: 2 },
};

export function frame(o) {
  const R = Math.ceil((o.r || 64) + 4);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const r = o.r || 64, seed = o.seed || 2;
  const DASH = 16;                                         // 점선 마디 수
  const rot = (f / N) / DASH;                              // 한 루프에 한 마디만큼 돈다 → 이음매 없음
  const marks = [0, 0.5].map((q, i) => ({ a: (q + 0.125) * TAU, sun: i === 0 }));
  const R = p.w / 2;
  p.shade(-R, -R, R, R, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5;
    const d = Math.hypot(x, y);
    const g = Math.atan2(y, x) / TAU;
    // 바깥 테: 판정 원(반경 r) 위 1px, 마디의 앞 60% 만
    if (Math.abs(d - (r - 0.5)) < 0.55) {
      const u = ((g - rot) * DASH % 1 + 1) % 1;
      if (u < 0.08) return C.YL;                            // 마디 머리 반짝
      if (u < 0.6) return C.Y;
      return;
    }
    if (Math.abs(d - (r + 0.5)) < 0.55) {                   // 테 바깥 그늘 받침(밝은 바닥 위에서도 선이 산다)
      const u = ((g - rot) * DASH % 1 + 1) % 1;
      if (u < 0.6) return C.D;
      return;
    }
    // 안쪽 둘째 테: 거꾸로 도는 짧은 점선
    if (Math.abs(d - (r - 5.5)) < 0.55) {
      const u = ((g + rot) * DASH * 2 % 1 + 1) % 1;
      if (u < 0.18) return C.GD;
    }
  });
  // 테 위 해 · 달 표지
  for (const m of marks) {
    const cx = Math.round(Math.cos(m.a) * (r - 0.5)), cy = Math.round(Math.sin(m.a) * (r - 0.5));
    for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) {
      const dd = Math.hypot(dx, dy);
      if (dd > 3.2) continue;
      if (m.sun) p.px(cx + dx, cy + dy, dd < 1.8 ? C.R : dd < 2.6 ? C.Y : C.D);
      else {
        const inner = Math.hypot(dx - 1.2, dy + 1) < 1.9;
        if (dd < 2.6) p.px(cx + dx, cy + dy, inner ? C.D : C.YH);
        else p.px(cx + dx, cy + dy, C.D);
      }
    }
  }
  // 피어오르는 빛 티끌(6개, 각자 다른 때)
  for (let i = 0; i < 6; i++) {
    const life = 10;                                        // 프레임
    const st = Math.floor(rand(seed, i, 1) * N);
    const age = ((f - st) % N + N) % N;
    if (age >= life) continue;
    const a = rand(seed, i, 2) * TAU, rr = (0.25 + rand(seed, i, 3) * 0.6) * r;
    const x = Math.round(Math.cos(a) * rr), y = Math.round(Math.sin(a) * rr * 0.8 - age * 1.2);
    const c = age < 2 ? C.YH : age < 5 ? C.YL : age < 8 ? C.Y : C.GD;
    p.px(x, y, c);
    if (age < 3) { p.px(x, y + 1, C.Y); if (age === 1) { p.px(x - 1, y, C.Y); p.px(x + 1, y, C.Y); } }
  }
}
