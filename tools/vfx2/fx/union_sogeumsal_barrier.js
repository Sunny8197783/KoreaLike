// 소금살 약화 결계 루프(결합 union_sogeumsal 의 sub_barrier, 새 id vfx_union_sogeumsal_barrier — feel fx_zone 으로 가리킨다).
// 소금 결계(sogeum_barrier)의 결정 울타리를 그대로 세우되, 둘레 곳곳에 '꽂힌 소금살'(붉은 살 · 흰 소금 깃 · 황백 오늬)이 말뚝으로 선다
// → 활과 소금이 합쳐진 결합 무구라는 것이 한눈에. 그림 중심 = 결계 중심, 소금 줄 = 판정 경계(o.r, 크기 사다리).
//  · 흩은 소금 1px 줄 + 바깥 먹 받침 = 판정 끝(이 시트는 백·회백 두 단만: 결합 색 6개 안에 붉은 살을 넣으려고).
//  · 결정 말뚝(각기둥)·알갱이(정육면체)는 부정가심/소금과 같은 결정 그리기(sogeum_common)를 쓴다.
//  · 꽂힌 살: 6번째 자리마다(반경이 크면 더 많이). 바깥으로 살짝 기울어 '밀어내는 울타리'.
//  · 빛 물결 두 줄기가 둘레를 시계 방향으로 돌며 결정을 하얗게, 살 깃을 황백으로 비추고 머리의 살 위에 십자 반짝.
//  · 알갱이 튐: 울타리 바깥으로 소금 알이 톡 튀어 나갔다 사라진다(밀어내기).
// 6색: 먹 #1a1a1a · 그늘 #544a6b · 적 #c8322d · 회백 #d6cfc1 · 백 #f2ece0 · 황백 #fff1b8.
import { clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { A0, pad, crystals, drawCrystal, tipOf, glintOf, star } from "./sogeum_common.js";
import { K, paintOutlined, putCell } from "./union_sogeumsal_lib.js";

const FPS = 10, N = 12, DUR = N / FPS;

export const meta = {
  name: "Sogeumsal barrier loop (union, M7)",
  desc: "The union's weakening barrier: the salt-crystal fence on the true radius with salt arrows planted as posts (red shafts, white salt fletching), two glint waves running clockwise that light crystals and fletching, and grains popping outward.",
  tags: ["nk2", "union", "barrier", "zone", "loop"], size: [200, 200], origin: [100, 100], duration: DUR, loop: true, fps: FPS, bg: "dark",
  options: { r: 83, seed: 17 },
};

export function frame(o) {
  const R = Math.round(o.r) + pad(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const angDist = (a, b) => {
  let d = (a - b) % TAU;
  if (d < -Math.PI) d += TAU;
  if (d > Math.PI) d -= TAU;
  return d;
};

/** 판정 경계 소금 줄(백·회백 마디 + 바깥 먹 받침). */
function saltLine(p, r, seed, lit) {
  const n = Math.ceil(TAU * r * 1.6);
  const seen = new Set(), pts = [];
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (seen.has(key)) continue;
    seen.add(key);
    pts.push([x, y, a]);
  }
  const arc = (a) => ((a - A0 + TAU) % TAU) * r;
  const skip = (a) => {
    const s = Math.floor(arc(a) / 4.5);
    return arc(a) - s * 4.5 < 1 && rand(seed, s, 31) < 0.4;
  };
  for (const [x, y, a] of pts) {
    if (skip(a)) continue;
    const ox = Math.round(Math.cos(a) * (r + 1)), oy = Math.round(Math.sin(a) * (r + 1));
    if (!seen.has(ox + "," + oy)) p.px(ox, oy, K.OUT);
  }
  for (const [x, y, a] of pts) {
    if (skip(a)) continue;
    const L = lit(a);
    const s = Math.floor(arc(a) / 4.5);
    p.px(x, y, L >= 2 ? K.GL : L === 1 ? K.WH : rand(seed, s, 32) < 0.45 ? K.WH : K.LT);
  }
}

/** 꽂힌 소금살(촉은 땅속, 깃이 위). (x, y) = 꽂힌 자리, lean = 기울기(px, 꼭대기에서), H = 키. L = 빛 물결(0·1·2). */
function plantedArrow(p, x0, y0, H, lean, L) {
  const cells = new Map();
  const at = (y) => x0 + Math.round((lean * -y) / H);
  for (let y = 0; y >= -H; y--) {
    const x = at(y);
    let c = K.R;
    if (y >= -1) c = K.SH;                         // 꽂힌 자리 그늘(흙에 묻힘)
    else if (y <= -H + 1) c = K.GL;                // 황백 오늬
    else if (y === -H + 7) c = K.GL;               // 깃 감은 실
    putCell(cells, x, y0 + y, c);
    // 깃: 꼭대기 3줄은 양옆 2칸(부채처럼 벌어진 깃 끝 = 꽂힌 살의 꼬리), 그 아래 3줄은 1칸. 빛 쪽(왼쪽) 백, 그늘 쪽 회백.
    if (y >= -H + 1 && y <= -H + 6) {
      const wide = y <= -H + 3;
      const lc = L >= 1 ? K.GL : K.WH, rc = L >= 2 ? K.WH : K.LT;
      putCell(cells, x - 1, y0 + y, lc);
      putCell(cells, x + 1, y0 + y, rc);
      if (wide) {
        putCell(cells, x - 2, y0 + y, y === -H + 2 && L < 1 ? K.R : lc);   // 붉게 물들인 깃 띠 한 칸
        putCell(cells, x + 2, y0 + y, rc);
      }
    }
  }
  paintOutlined(p, cells);
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const u = f / N;
  const heads = [A0 + TAU * u, A0 + TAU * (u + 0.5)];
  const litAt = (a) => {
    let best = 0;
    for (const h of heads) {
      const d = angDist(h, a);
      if (d >= -0.05 && d < 0.14) best = Math.max(best, 2);
      else if (d >= 0.14 && d < 0.85) best = Math.max(best, 1);
    }
    return best;
  };

  saltLine(p, r, seed, litAt);

  const list = crystals(r, seed);
  const every = r >= 120 ? 4 : 6;
  const H = r >= 120 ? 20 : r >= 90 ? 18 : 17;
  for (const cr of list) {
    const L = litAt(cr.a);
    if (cr.i % every === 3) {
      // 살 말뚝: 둘레 좌우에선 바깥으로 기운다(밀어내는 울타리)
      const lean = Math.round(Math.cos(cr.a) * 3);
      drawCrystal(p, { ...cr, kind: "cube", s: 2 }, L);          // 살이 꽂힌 소금 무더기
      plantedArrow(p, cr.x, cr.y, H, lean, L);
      continue;
    }
    drawCrystal(p, cr, L, L === 2 && cr.kind === "prism" ? (cr.h + 1) / cr.h : 1);
  }

  // 반짝임: 빛 물결 머리의 살·결정 위 십자, 그 밖엔 결정마다 제 박자
  for (const cr of list) {
    const L = litAt(cr.a);
    const isArrow = cr.i % every === 3;
    if (L === 2) {
      if (isArrow) {
        const lean = Math.round(Math.cos(cr.a) * 3);
        star(p, cr.x + lean + 3, cr.y - H - 2, 2, K.WH, K.LT, K.GL);
      } else {
        const [tx, ty] = tipOf(cr);
        star(p, tx + 2, ty - 2, cr.kind === "prism" ? 2 : 1, K.WH, K.LT, K.GL);
      }
      continue;
    }
    if (isArrow) continue;
    const ph = Math.floor(rand(seed, cr.i, 41) * N);
    const on = (f - ph + N) % N;
    if (rand(seed, cr.i, 42) < 0.3 && on < 2) {
      const [tx, ty] = tipOf(cr);
      const [gx, gy] = glintOf(cr);
      if (on === 0) star(p, tx + 2, ty - 1, 1, K.WH, K.LT, K.GL);
      else p.px(gx, gy, K.GL);
    }
  }

  // 알갱이 튐(바깥으로)
  const NG = Math.round(clamp(r / 9, 6, 18));
  for (let i = 0; i < NG; i++) {
    const ph = Math.floor(rand(seed, i, 51) * N);
    const q = (f - ph + N) % N;
    if (q > 3) continue;
    const a = A0 + TAU * ((i + rand(seed, i, 52) * 0.6) / NG);
    const d = r + 2 + q * 2;
    const hop = [0, -2, -2, -1][q];
    const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d) + hop;
    p.px(x, y, q === 0 ? K.WH : q < 3 ? K.LT : K.SH);
    if (q < 2) p.px(x, y + 1, K.OUT);
  }
}
