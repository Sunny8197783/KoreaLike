// 넋신칼 꽃잎(결합 fx_petal, M7 재제작): 칼이 지나간 길에 0.3초 뒤 피는 백 꽃잎 타격(반경 petal_r = o.r px).
// 0f 판정 원 = 꽃잎 8장 테두리(바깥으로 둥근 꽃잎, 안으로 오목한 홈) 황백 번쩍 + 가운데 붉은 꽃술 겹꽃 →
// 1~2f 꽃잎 테가 한지로 식으며 조금 벌어지고 → 3f 부터 꽃잎마다 끊겨 바깥으로 날리고 오린 종이꽃이 떨어지며 진다.
// 방향 없음(1줄). 원점 = 타격 중심 = 판정 중심. 9프레임 24fps.
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘.
import { clamp, lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, star, chip, flower } from "./union_neoksinkal_lib.js";

const FPS = 24, N = 9, LOBES = 8;

export const meta = {
  name: "Neoksinkal petal strike (M7)",
  desc: "White petal strike left on the knife path: the true hit circle flashes as an eight-petal flower outline with a red-hearted bloom at the centre, cools to hanji, then breaks petal by petal and flutters away as cut-paper flowers.",
  tags: ["nk2", "hit", "union", "one-shot"], size: [80, 80], origin: [40, 40], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 32, seed: 11 },
};

export function frame(o) {
  const H = Math.ceil(o.r + 12);
  return { size: [H * 2, H * 2], origin: [H, H] };
}

// 꽃잎 테 반경: 꽃잎 끝(둥근 쪽) = R, 꽃잎 사이 홈 = R − dep
const petalR = (th, R, dep) => R - dep * (1 - Math.abs(Math.cos((LOBES * th) / 2)));

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, seed = o.seed;
  const g = new Grid();
  const dep = clamp(r * 0.17, 4.5, 8);
  const rot = 0.18 * f;                                   // 꽃이 지며 살짝 돈다
  // ① 꽃잎 테: 0~2f 이어진 테(0f 두 겹 황백·금), 3f~ 꽃잎마다 가운데 토막만 남아 바깥으로 밀려나며 짧아진다
  const grow = [0, 0.5, 1.2, 2.2, 3.4, 4.6, 5.8, 7, 8][f];
  const keep = [1, 1, 1, 0.62, 0.46, 0.32, 0.2, 0, 0][f];   // 꽃잎 하나에서 남는 몫(가운데부터)
  if (keep > 0) {
    const M = Math.ceil(TAU * r * 1.6);
    for (let i = 0; i < M; i++) {
      const th = (i / M) * TAU;
      const ph = ((LOBES * th) / TAU + 0.5) % 1;          // 0..1: 꽃잎 하나 안의 위치(0.5 = 꽃잎 끝, 0·1 = 홈)
      if (Math.abs(ph - 0.5) > keep * 0.5) continue;
      const lobe = Math.floor((LOBES * th) / TAU + 0.5) % LOBES;
      const out = grow * (0.7 + 0.6 * rand(seed, lobe, 1));
      const fall = f >= 3 ? (f - 2) * (f - 2) * 0.25 : 0; // 끊긴 꽃잎은 아래로 처진다
      const R = petalR(th, r - 0.5, dep) + out;
      const ang = th + rot * (f >= 3 ? 1 : 0);
      const x = Math.cos(ang) * R, y = Math.sin(ang) * R + fall;
      const tipness = 1 - Math.abs(ph - 0.5) * 2;         // 1 = 꽃잎 끝
      let c;
      if (f === 0) c = C.YH;
      else if (f === 1) c = tipness > 0.5 ? C.YH : C.H;
      else if (f <= 3) c = tipness > 0.4 ? C.H : C.HD;
      else c = tipness > 0.6 && f <= 5 ? C.H : C.HD;
      g.set(x, y, c, false);
      // 0f 만: 안쪽 한 칸 두 겹(금) — 첫 프레임에 판정 원 전체가 굵게 보인다.
      // 리뷰 2(무리 속 꽃잎 32개 겹침): 1f 부터는 한 줄 테만 — 겹친 꽃 여러 송이가 황백 구름이 되지 않고 꽃 테두리끼리 읽힌다.
      // 0f 도 금 두 겹은 꽃잎 끝 쪽만(홈은 한 줄) — 칼 네 자루가 같은 길에 꽃 서른두 송이를 거의 같은 틱에 피우면 두 겹 테 + 안쪽 테가
      // 황금 구름 한 덩이가 됐다(리뷰 2). 꽃잎 여덟 장 모양은 홈의 오목한 선과 끝의 두 겹으로 읽힌다.
      if (f === 0 && tipness > 0.35) {
        const R2 = R - 1;
        g.under(Math.cos(ang) * R2, Math.sin(ang) * R2, C.Y, false);
      }
    }
  }
  // ② 꽃잎 홈마다 0f 붉은 점(꽃잎 갈래 표시) → 1f 금
  if (f <= 1) {
    for (let k = 0; k < LOBES; k++) {
      const th = ((k + 0.5) / LOBES) * TAU;
      const R = r - 0.5 - dep - 1.5;
      g.set(Math.cos(th) * R, Math.sin(th) * R, f === 0 ? C.R : C.Y, false);
    }
  }
  // ③ 가운데 겹꽃: 0f 번쩍 별 + 꽃, 1~4f 꽃(빛·그늘 번갈아), 5f~ 작은 꽃으로 지고 사라짐
  if (f === 0) star(g, 0, 0, 4, C.YH, C.Y);
  if (f >= 1 && f <= 4) flower(g, 0, 0, 2 + (f % 2));
  if (f >= 5 && f <= 6) flower(g, 0, f - 5, f % 2);
  // ④ 오린 종이꽃: 꽃잎 끝에서 떨어져 나와 바깥으로 날리며 아래로(3f~)
  for (let k = 0; k < LOBES; k++) {
    const t0 = 3 + (k % 3 === 0 ? 0 : 1), life = 4 + (k % 2);
    const kk = f - t0;
    if (kk < 0 || kk >= life) continue;
    const th = (k / LOBES) * TAU + rot;
    const e = ease.outQuad((kk + 1) / (life + 1));
    const R = r + 1 + e * lerp(4, 8, rand(seed, k, 3));
    const x = Math.cos(th) * R, y = Math.sin(th) * R + kk * kk * 0.5;
    if (k % 2 === 0) flower(g, x, y, (kk + k) % 2);
    else chip(g, x, y, kk < 2, C.H, C.HD, (kk + k) % 2 === 1);
  }
  g.outline(C.OUT);
  g.despeckle();
  g.flush(p);
}
