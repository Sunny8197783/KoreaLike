// 사인참사검 검기(M7 재제작, 투사체 몸통): 진행 방향에 수직으로 선 곧은 칼날 바람. 날 길이 = 판정 지름(o.r = 판정 반경, 크기 사다리).
// 앞날은 금빛으로 달군 1px 심, 몸은 적 3단, 뒤로 짧은 속도 줄이 흩날린다. 날 위에 북두 일곱 별 — 별 반짝임이 날을 따라 한 칸씩 흐른다.
// 16 방향: o.angle 로 방향마다 화면 격자에서 새로 그린다(회전 그리기 없음). 6색: 외곽 #1a1a1a · 적 3단 · 황 · 황백.
import { hex, clamp, rand } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 14, N = 7;

export const meta = {
  name: "Sainsageom blade wave (M7)", desc: "Straight red sword-wind blade, crossing the flight line at the true hit width, gold-hot front edge, seven Big Dipper stars twinkling along it, short speed streaks behind.",
  tags: ["nk2", "projectile", "weapon_red", "loop"], size: [80, 80], origin: [40, 40], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 16, seed: 7 },
};

const dims = (r) => {
  const T = clamp(Math.round(3 + r * 0.17), 5, 8);           // 날 두께(진행 방향)
  const B = clamp(Math.round(r * 0.07), 1, 3);           // 가운데가 조금 앞서는 휨(곧은 날 — 초승달 아님)
  const S = Math.round(clamp(r * 0.75, 8, 24));          // 뒤 잔상 간격 기준
  return { T, B, S };
};

export function frame(o) {
  const { T, B, S } = dims(o.r);
  const E = Math.ceil(Math.max(o.r + 3, T + 1.4 * (8 + Math.round(S * 0.2)) + 3));
  return { size: [E * 2 + 1, E * 2 + 1], origin: [E, E] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed, A = o.angle || 0;
  const cs = Math.cos(A), sn = Math.sin(A);
  p.place(p.tx, p.ty, false, 0);                         // 회전은 여기서 직접(화면 격자 기준) — 반짝임 십자는 늘 화면에 바로 선다
  const toS = (x, y) => [x * cs - y * sn, x * sn + y * cs];
  const f = Math.floor(t * FPS + 1e-6) % N;
  const { T, B, S } = dims(r);
  const xf = (v) => B * (1 - v * v);                     // 앞날 x(local)
  const th = (v) => Math.max(1.2, T * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(v), 2.2)), 1.0));

  const fuller = (v) => Math.max(2.5, Math.round(2 + (th(v) - 2) * 0.45));

  // ① 뒤 잔상 줄: 날 뒷면을 따라 휜 두 겹 메아리 선(가까운 것 적, 먼 것 적 어둠 점선) + 가운데 짧은 바람 줄.
  //    프레임마다 간격·길이가 1px 씩 떨려 바람을 가르는 느낌. 다리처럼 보이는 곧은 꼬리 줄은 쓰지 않는다.
  const echo = (gap, span, col, dash, i) => {
    const pts = [];
    const n = Math.max(8, Math.round(r * span));
    for (let j = 0; j <= n; j++) {
      const v = -span + (2 * span * j) / n;
      pts.push(toS(xf(v) - th(v) - gap - (1 - v * v / (span * span)) * gap * 0.35, v * r));
    }
    for (let j = 1; j < pts.length; j++) {
      if (dash && (j + f + i) % 3 === 0) continue;
      p.line(pts[j - 1][0], pts[j - 1][1], pts[j][0], pts[j][1], col);
    }
  };
  const jit = (i) => Math.floor(rand(seed, i, 41 + f) * 2);
  echo(3 + jit(1), 0.8 - 0.06 * jit(2), C.R, false, 0);
  echo(6 + Math.round(S * 0.2) + jit(3), 0.55 - 0.06 * jit(4), C.RD, true, 1);

  // ② 날 몸: 화면 픽셀마다 local 로 되돌려 깊이로 칠한다(외곽 1px 먹 → 앞날 황백 → 황 → 적 밝음 → 적 → 적 어둠)
  const E = r + T + B + 2;
  p.shade(-E, -E, E, E, (x, y) => {
    const lx = x * cs + y * sn, ly = -x * sn + y * cs;
    const v = ly / r;
    if (Math.abs(v) > 1 + 1.2 / r) return;
    const vc = clamp(v, -1, 1);
    const front = xf(vc), w = th(vc), back = front - w;
    const inBody = Math.abs(v) <= 1 && lx <= front && lx >= back;
    if (!inBody) {
      // 외곽: 몸에서 1px 안쪽 이웃이면 먹
      if (lx > front + 1.05 || lx < back - 1.05) return;
      return C.OUT;
    }
    const d = front - lx;                                // 앞날에서의 깊이(px)
    if (Math.abs(v) > 0.93) return d < 1 ? C.Y : C.R;    // 날 끝은 가늘게
    if (d < 1) return C.YH;
    if (d < 2) return C.Y;
    const fu = fuller(vc);                               // 칼등 홈(혈조): 별이 박히는 1px 어두운 줄
    if (w >= 5 && Math.abs(v) < 0.86 && d >= fu - 0.5 && d < fu + 0.5) return C.RD;
    if (d < fu) return C.RH;
    if (back - lx > -1.01) return C.RD;
    return C.R;
  });

  // ③ 북두 일곱 별: 날 몸 가운데 줄에 국자 모양으로 살짝 지그재그. 반짝임이 한 프레임에 한 별씩 날을 따라 흐른다.
  const ZIG = [0, -1, -1, 0, 1, 1, 0];
  for (let k = 0; k < 7; k++) {
    const v = -0.74 + (1.48 * k) / 6;
    const w = th(v);
    const lx = xf(v) - fuller(v) - 0.5;
    void w; void ZIG;
    const [sx, sy] = toS(lx, v * r);
    const X = Math.round(sx), Y = Math.round(sy);
    if (k === f) {
      p.px(X, Y, C.YH);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) p.px(X + dx, Y + dy, C.YH);
      for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2]]) p.px(X + dx, Y + dy, C.Y);
    } else if (k === (f + 6) % 7) {
      p.px(X, Y, C.YH);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) p.px(X + dx, Y + dy, C.Y);
    } else {
      p.px(X, Y, C.YH);
    }
  }
}
