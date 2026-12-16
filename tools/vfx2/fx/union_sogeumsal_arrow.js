// 소금살 화살(결합 union_sogeumsal, feel fx): 각궁 화살(M7)의 더 큰 형 — 붉은 옻칠 살 + 금 고리 + '굵은 소금 결정 촉' + 흰 소금 깃 3겹,
// 꼬리는 금 혜성 심 + 양옆으로 흩어져 뒤로 흐르는 소금 알갱이(2px 결정). 16 방향을 1배로 따로 그린다(회전 그리기 금지).
// 피벗 = 투사체 중심(판정 원 중심). 촉 끝 +11px, 오늬 −20px, 꼬리는 그 뒤 22px.
// 4프레임 루프(20fps): 깃 바깥 줄이 번갈아 떨고, 촉 윗면에 금빛 반짝임이 지나가고, 꼬리 금 마디·소금 알갱이가 뒤로 흐른다.
// 6색: 먹 #1a1a1a · 적 #c8322d(살) · 황 #e8b931(고리·꼬리) · 황백 #fff1b8(촉 등줄·꼬리 심) · 백 #d6cfc1(그늘 면) · 백 #f2ece0(결정 밝은 면·깃).
import { K, F, axis, side, dirInfo, xf, dirOf, paintOutlined, putCell } from "./union_sogeumsal_lib.js";

const FPS = 20, N = 4;
const HALF = 44;
const TIP = 13.0, NOCK = -20.4;

export const meta = {
  name: "Sogeumsal salt arrow (union, M7)",
  desc: "The grand horn-bow arrow: red lacquered shaft, gold collar, a faceted coarse-salt crystal head, triple white salt fletching and a gold comet tail shedding salt grains; 16 hand-built directions, 4-frame loop.",
  tags: ["nk2", "projectile", "union", "arrow", "loop"], size: [HALF * 2, HALF * 2], origin: [HALF, HALF],
  duration: N / FPS, loop: true, fps: FPS, bg: "dark", options: { seed: 3 },
};

/** 바탕 각 b 의 몸통 좌표(al: 화살 길이 방향, ac: 옆, ac < 0 = s −1 쪽)로 다각형을 래스터한다 → 방향마다 같은 모양. */
function raster(b, x0, x1, y0, y1, fn) {
  const th = (b * Math.PI) / 8, ct = Math.cos(th), st = Math.sin(th);
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) fn(x, y, x * ct + y * st, -x * st + y * ct);
}

/** 화살 몸(외곽 전). lit: 빛을 받는 옆(−1|+1, ac 부호). */
function body(b, f, lit, cells) {
  const fx = F[b];
  const put = (xy, c) => putCell(cells, xy[0], xy[1], c);
  // 살·고리·오늬: 정수 축 픽셀
  const i0 = Math.round(NOCK * fx), i1 = Math.round(3.4 * fx);
  for (let i = i0; i <= i1; i++) {
    const u = i / fx;
    if (u >= 1.0) { put(axis(b, i), K.Y); continue; }                       // 금 고리
    if (u <= NOCK + 1.4) { put(axis(b, i), K.Y); continue; }                // 금 오늬
    if (u > -12.2 && u <= -11.0) { put(axis(b, i), K.Y); continue; }      // 깃 감은 금실
    put(axis(b, i), K.R);                                                   // 붉게 옻칠한 살
  }
  // 소금 결정 촉: 뒤 미늘이 넓은 다면체(al 2.2 → 끝 12). 면: 빛 면 백 · 등줄 황백 · 그늘 면 회백. 고리 턱(al 1.6~2.6, 폭 1.6) 금.
  raster(b, -8, 16, -8, 16, (x, y, al, ac) => {
    if (al < 1.5 || al > TIP + 0.5) return;
    const a = Math.abs(ac);
    if (al < 2.7) { if (a <= 1.6) put([x, y], K.Y); return; }
    // 폭: 미늘(2.7~4.4) 3.7 → 끝으로 줄어든다. 미늘 뒤쪽 안으로 파인 홈(al < 3.6 에서 0.9~2.4 빈칸)으로 결정 날개가 갈린다
    const hw = al < 4.6 ? 4.2 : 4.2 * (TIP + 0.5 - al) / (TIP + 0.5 - 4.6);
    if (a > hw) return;
    if (al < 3.8 && a > 1.0 && a < 2.6) return;
    let c;
    if (a < 0.55) c = al > 4.6 ? K.GL : K.WH;                               // 등줄
    else if (Math.sign(ac) === lit) c = a > hw - 1.0 && al > 5 ? K.GL : K.WH; // 빛 면(바깥 날이 황백으로 빛남)
    else c = K.LT;
    // 반짝임: 빛 면을 따라 끝으로 지나간다
    if (Math.sign(ac) === lit && a >= 0.55 && Math.abs(al - (5.0 + f * 1.7)) < 0.7 && a < 2.2) c = K.GL;
    put([x, y], c);
  });
  // 흰 소금 깃(양옆): 뒤로 쓸린 날개 꼴. 바깥 끝이 한 프레임씩 번갈아 1px 떤다.
  raster(b, -26, 0, -26, 12, (x, y, al, ac) => {
    const a = Math.abs(ac), s = Math.sign(ac);
    if (a < 0.6 || al > -11.6 || al < -21.2) return;
    const fl = (f + (s > 0 ? 1 : 0)) % 2;
    const edge = Math.min(4.2, 1.4 + (-11.6 - al) * 0.42) + (al < -16 ? fl * 0.6 : 0);
    if (a > edge) return;
    if (al < -19.6 - a * 0.55 - fl * 0.8) return;                            // 뒤 끝이 비스듬히 잘린 깃
    // 빛 쪽 백(가운데 깃대 줄 회백 = 깃털 결), 그늘 쪽 회백
    const vane = false;
    const band = al <= -14.9 && al > -16.9 && a > 1.2 && s === lit;                    // 붉게 물들인 깃 띠(결합: 붉은 살 + 흰 소금)
    put([x, y], band ? K.R : s === lit ? (vane ? K.LT : K.WH) : K.LT);
  });
}

/** 꼬리: 오늬 뒤 축을 따라 22px. 앞 5px 황백 심 + 황 옆, 다음 6px 황 심, 그 뒤 황 마디가 뒤로 흐른다.
 *  양옆(2~3칸)에는 소금 알갱이(백 머리 + 회백 꼬리 2px)가 번갈아 흩어져 뒤로 흐른다(외톨이 점 없음). */
function tail(b, f, lit, out) {
  const fx = F[b];
  const iN = Math.round(NOCK * fx);
  const len = Math.round(22 * fx);
  for (let j = 1; j <= len; j++) {
    const i = iN - j, dist = j / fx;
    let c = 0;
    if (dist <= 5.2) c = K.GL;
    else if (dist <= 11.5) c = K.Y;
    else {
      const ph = (j + f) % 3;
      c = ph === 0 ? 0 : dist <= 17 ? K.Y : (ph === 1 ? K.Y : 0);
    }
    if (c) out.push({ xy: axis(b, i), c });
    if (dist <= 3.6) for (const s of [-1, 1]) out.push({ xy: side(b, i, s, 1), c: K.Y });
  }
  // 소금 알갱이: 프레임마다 2칸씩 뒤로, 주기 8칸. 옆 2칸(빛 쪽)·3칸(그늘 쪽) 번갈아.
  for (let g = 0; g < 3; g++) {
    const d = 5 + ((g * 8 + f * 2) % 24);
    if (d > 22) continue;
    const s = g % 2 === 0 ? lit : -lit;
    const k = g % 2 === 0 ? 2 : 3;
    const j = Math.round(d * fx);
    out.push({ xy: side(b, iN - j, s, k), c: d < 16 ? K.WH : K.LT });
    out.push({ xy: side(b, iN - j - 1, s, k), c: K.LT });
  }
}

export function draw(p, t, o) {
  p.place(p.tx, p.ty, false, 0);                     // 회전은 픽셀 규칙으로 한다
  const d = dirOf(o.angle);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const info = dirInfo(d);
  // 빛(왼쪽 위)을 받는 옆: 바탕 그림의 s = −1 옆 칸이 화면에서 향하는 쪽으로 고른다
  const [nx, ny] = xf(info, ...side(info.b, 0, -1, 1));
  const lit = -nx - ny > 0 || (-nx - ny === 0 && ny < 0) ? -1 : 1;
  const local = new Map();
  body(info.b, f, lit, local);
  const scr = new Map();
  for (const v of local.values()) {
    const [x, y] = xf(info, v.x, v.y);
    putCell(scr, x, y, v.c);
  }
  // 꼬리를 먼저(외곽 아래), 몸통 외곽·몸통은 그 위
  const tl = [];
  tail(info.b, f, lit, tl);
  for (const tc of tl) {
    const [x, y] = xf(info, tc.xy[0], tc.xy[1]);
    if (!scr.has(x + "," + y)) p.px(x, y, tc.c);
  }
  paintOutlined(p, scr);
  // 촉 끝 번쩍(f0 십자 · f2 점): 소금 결정이 빛을 튕긴다 — 끝 앞 1px 에 황백 심, 백 팔
  if (f === 0 || f === 2) {
    const tipI = Math.round((TIP + 1.6) * F[info.b]);
    const [tx, ty] = xf(info, ...axis(info.b, tipI));
    p.px(tx, ty, K.GL);
    if (f === 0) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!scr.has(tx + dx + "," + (ty + dy))) p.px(tx + dx, ty + dy, K.WH);
  }
}
