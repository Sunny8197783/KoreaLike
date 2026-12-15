// 부채 끌어오기(M7 신규): 부채 바람이 '풀릴 기색' 귀신을 무당 쪽으로 감아 끌어온다.
// 귀신 뒤에서 시작한 바람 띠가 귀신 몸을 반 바퀴 감고, 무당 쪽(+x)으로 휘어 뻗어 끝이 갈고리로 말린다.
// 귀신 뒤로는 무당 쪽을 가리키는 짧은 속도선 세 줄. "바람이 저 귀신을 당긴다"를 설명 없이 보이게.
// 원점 = 귀신 몸 가운데(발 + (0, −몸높이/2)). +x = 무당 쪽. 16 방향은 내보내기가 o.angle 로 다시 그린다.
// 6색: 먹 #1a1a1a · 한지 #857154 #b29d76 #d2c19c #e9dcc0 · 예약 백 #f2ece0.
import { hex, clamp, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), D: hex("#857154"), M: hex("#b29d76"), L: hex("#d2c19c"), H: hex("#e9dcc0"), W: hex("#f2ece0"),
};
const FPS = 18, N = 5, RW = 11;   // RW = 몸을 감는 반경(잡귀 14×18 을 한 px 띄워 감싼다)

export const meta = {
  name: "Buchae pull (M7)",
  desc: "A fan-wind ribbon wraps half around a pulled ghost and whips toward the shaman, ending in a curl; three speed lines behind the ghost point the way.",
  tags: ["nk2", "weapon_white", "wind", "pull", "status", "one-shot"], size: [72, 72], origin: [36, 36],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark", options: { seed: 2 },
};

// 감는 길: s = 0..1 → 뒤(각 200°)에서 위쪽(−y)으로 돌아 앞(각 360°)까지 반지름 RW, 그 뒤 앞으로 곧게 뻗다가 안쪽으로 말린다.
const S_WRAP = 0.62;
function pathAt(s) {
  if (s <= S_WRAP) {
    const a = lerp((200 * Math.PI) / 180, 2 * Math.PI, s / S_WRAP);
    const r = RW + Math.sin((Math.PI * s) / S_WRAP) * 1.5;   // 가운데서 살짝 부푼다
    return [Math.cos(a) * r, Math.sin(a) * r];
  }
  const u = (s - S_WRAP) / (1 - S_WRAP);
  if (u < 0.6) {                                           // 앞으로 곧게(조금 아래로 처지며)
    const k = u / 0.6;
    return [RW + k * 12, -0 + k * k * 2];
  }
  const k = (u - 0.6) / 0.4;                               // 끝 갈고리: 아래(+y) → 뒤로 말림
  const cx = RW + 12, cy = 2 + 4, a = -Math.PI / 2 + k * Math.PI * 1.25, r = 4 * (1 - 0.35 * k);
  return [cx + Math.cos(a) * r, cy + Math.sin(a) * r];
}

function stroke(p, s0, s1, f) {
  if (s1 - s0 < 0.01) return;
  const n = Math.max(4, Math.ceil((s1 - s0) * 90));
  let prev = pathAt(s0);
  for (let i = 1; i <= n; i++) {
    const s = s0 + ((s1 - s0) * i) / n, q = pathAt(s);
    const head = (s - s0) / (s1 - s0);                      // 0 꼬리 → 1 머리
    const c = head > 0.8 ? (f <= 1 ? C.W : f <= 2 ? C.H : C.L) : head > 0.4 ? (f <= 2 ? C.H : C.L) : f <= 2 ? C.L : C.M;
    // 2px: 감는 구간은 바깥으로 한 겹 더(몸 쪽은 비운다), 먹 받침은 그 바깥
    if (s < S_WRAP + 0.05 && head > 0.25 && f <= 3) {
      const d0 = Math.hypot(prev[0], prev[1]) || 1, d1 = Math.hypot(q[0], q[1]) || 1;
      p.line(prev[0] * (1 + 2 / d0), prev[1] * (1 + 2 / d0), q[0] * (1 + 2 / d1), q[1] * (1 + 2 / d1), C.OUT);
      p.line(prev[0] * (1 + 1 / d0), prev[1] * (1 + 1 / d0), q[0] * (1 + 1 / d1), q[1] * (1 + 1 / d1), head > 0.6 ? C.L : C.M);
    }
    p.line(prev[0], prev[1], q[0], q[1], c);
    prev = q;
  }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  // ① 바람 띠: 그리는 머리(head)와 걷히는 꼬리(tail)
  const head = [0.42, 0.78, 1.0, 1.0, 1.0][f], tail = [0.0, 0.08, 0.3, 0.62, 0.84][f];
  stroke(p, tail, head, f);
  // ② 첫 프레임: 뒤쪽에 바람이 '덮치는' 짧은 흰 호 두 줄
  if (f === 0) {
    for (const r of [RW + 4, RW + 6]) {
      const a0 = (150 * Math.PI) / 180, a1 = (215 * Math.PI) / 180, n = 10;
      for (let i = 0; i < n; i++) {
        const b0 = lerp(a0, a1, i / n), b1 = lerp(a0, a1, (i + 1) / n);
        p.line(Math.cos(b0) * r, Math.sin(b0) * r, Math.cos(b1) * r, Math.sin(b1) * r, r === RW + 4 ? C.W : C.L);
      }
    }
  }
  // ③ 속도선 세 줄: 귀신 뒤(−x)에서 무당 쪽(+x)을 가리킨다. f1~3, 앞으로 밀리며 짧아진다
  if (f >= 1 && f <= 3) {
    const k = (f - 1) / 2;
    const rows = [[-6, 9], [0, 12], [6, 8]];
    for (let i = 0; i < rows.length; i++) {
      const [y, L0] = rows[i];
      const L = Math.round(L0 * (1 - k * 0.45));
      const x1 = -RW - 3 + Math.round(k * 5) - (i === 1 ? 2 : 0), x0 = x1 - L;
      p.line(x0, y, x1, y, (u) => (u > 0.75 ? (f === 1 ? C.W : C.H) : u > 0.35 ? C.L : C.M), (u) => (f === 3 && u < 0.4 ? 0 : 1));
    }
  }
  // ④ 끝 갈고리 앞으로 튀는 바람 점(f3~4): 무당 쪽으로 2~3px 짧은 획
  if (f >= 3) {
    const x = RW + 17 + (f - 3) * 3;
    p.line(x, 1, x + 3, 1, (u) => (u > 0.5 ? (f === 3 ? C.H : C.L) : C.M));
  }
}
