// Makes the cat: node tools/make_cat.js   ->  cat_model.lua
//
// The cat is sculpted from soft balls and tubes that melt together (signed distance fields), turned into triangles and
// painted. Every part that moves on its own has its own pivot; pose.lua moves them. Centimetres, x forward, y right,
// z up, 0 = the middle of the body, the floor is at -26. Colours are linear.
const fs = require('fs'), path = require('path');

const COLORS = {
  orange: [0.80, 0.30, 0.045], dark: [0.36, 0.095, 0.015], cream: [0.88, 0.74, 0.55], pink: [0.80, 0.30, 0.28],
  green: [0.28, 0.62, 0.10], black: [0.012, 0.010, 0.010], white: [0.95, 0.95, 0.95],
};

// Shapes --------------------------------------------------------------------------
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const smooth = (a, b, v) => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const ball = (c, r) => p => Math.hypot(p[0] - c[0], p[1] - c[1], p[2] - c[2]) - r;
const egg = (c, r) => p => {
  const x = (p[0] - c[0]) / r[0], y = (p[1] - c[1]) / r[1], z = (p[2] - c[2]) / r[2];
  const k0 = Math.hypot(x, y, z), k1 = Math.hypot(x / r[0], y / r[1], z / r[2]);
  return k1 < 1e-6 ? -Math.min(...r) : k0 * (k0 - 1) / k1;
};
// A tube from a to b whose thickness goes from ra to rb.
const tube = (a, b, ra, rb) => p => {
  const d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], q = [p[0] - a[0], p[1] - a[1], p[2] - a[2]];
  const t = clamp((q[0] * d[0] + q[1] * d[1] + q[2] * d[2]) / (d[0] ** 2 + d[1] ** 2 + d[2] ** 2), 0, 1);
  return Math.hypot(q[0] - d[0] * t, q[1] - d[1] * t, q[2] - d[2] * t) - (ra + (rb - ra) * t);
};
const melt = (k, ...f) => p => f.map(g => g(p)).reduce((a, b) => {
  const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k / 4;
});
const cut = (k, f, g) => p => { const a = f(p), b = -g(p), h = Math.max(k - Math.abs(a - b), 0) / k; return Math.max(a, b) + h * h * k / 4; };
const move = (c, f) => p => f([p[0] - c[0], p[1] - c[1], p[2] - c[2]]);
const both = f => p => f([p[0], Math.abs(p[1]), p[2]]);          // the same on the left and the right
const any = (...f) => p => Math.max(...f.map(g => g(p)));        // paint: positive is inside

// Triangles -----------------------------------------------------------------------
const slope = (f, p) => {
  const e = 0.02, n = [0, 1, 2].map(i => { const a = [...p], b = [...p]; a[i] += e; b[i] -= e; return f(a) - f(b); });
  const l = Math.hypot(...n) || 1; return n.map(v => v / l);
};
// Surface nets: one point per cell the surface runs through, pulled onto the surface.
function skin(f, lo, hi, h) {
  const n = [0, 1, 2].map(i => Math.ceil((hi[i] - lo[i]) / h) + 1), at = (i, j, k) => i + n[0] * (j + n[1] * k);
  const v = new Float64Array(n[0] * n[1] * n[2]);
  for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++)
    v[at(i, j, k)] = f([lo[0] + i * h, lo[1] + j * h, lo[2] + k * h]);
  const id = new Int32Array(v.length).fill(-1), pts = [], tris = [];
  for (let k = 0; k < n[2] - 1; k++) for (let j = 0; j < n[1] - 1; j++) for (let i = 0; i < n[0] - 1; i++) {
    let s = [0, 0, 0], c = 0;
    const val = (a, b, d) => v[at(i + a, j + b, k + d)];
    for (const [a, b] of EDGES) {
      const x = val(...a), y = val(...b);
      if (x < 0 === y < 0) continue;
      const t = x / (x - y); c++;
      for (let q = 0; q < 3; q++) s[q] += a[q] + (b[q] - a[q]) * t;
    }
    if (!c) continue;
    let p = [lo[0] + (i + s[0] / c) * h, lo[1] + (j + s[1] / c) * h, lo[2] + (k + s[2] / c) * h];
    for (let r = 0; r < 3; r++) { const g = slope(f, p), d = clamp(f(p), -h / 2, h / 2); p = p.map((x, q) => x - g[q] * d); }
    id[at(i, j, k)] = pts.length; pts.push({ p, n: slope(f, p) });
  }
  for (let k = 1; k < n[2] - 1; k++) for (let j = 1; j < n[1] - 1; j++) for (let i = 1; i < n[0] - 1; i++) {
    const a = v[at(i, j, k)] < 0;
    for (const [d, q] of [[[1, 0, 0], [[0, -1, -1], [0, 0, -1], [0, 0, 0], [0, -1, 0]]], [[0, 1, 0], [[-1, 0, -1], [0, 0, -1], [0, 0, 0], [-1, 0, 0]]],
      [[0, 0, 1], [[-1, -1, 0], [0, -1, 0], [0, 0, 0], [-1, 0, 0]]]]) {
      if (a === v[at(i + d[0], j + d[1], k + d[2])] < 0) continue;
      const c = q.map(o => pts[id[at(i + o[0], j + o[1], k + o[2])]]);
      tris.push([c[0], c[1], c[2]], [c[0], c[2], c[3]]);
    }
  }
  return tris;
}
const EDGES = [];
for (let a = 0; a < 8; a++) for (const b of [1, 2, 4]) if (!(a & b)) EDGES.push([[a & 1, a >> 1 & 1, a >> 2 & 1], [(a | b) & 1, (a | b) >> 1 & 1, (a | b) >> 2 & 1]]);

const between = (a, b, t) => {
  const n = a.n.map((v, i) => v + (b.n[i] - v) * t), l = Math.hypot(...n) || 1;
  return { p: a.p.map((v, i) => v + (b.p[i] - v) * t), n: n.map(v => v / l) };
};
// Where the paint ends on the line from a (value va) to b.
function edge(f, a, b, va) {
  let lo = 0, hi = 1;
  for (let i = 0; i < 8; i++) { const m = (lo + hi) / 2; if (f(between(a, b, m).p) > 0 === va > 0) lo = m; else hi = m; }
  return between(a, b, (lo + hi) / 2);
}
// Splits the triangles where the paint ends, so the edge of a stripe is a clean line. Long ones are cut up first.
const FINE = 1.4;
function paint(list, color, f) {
  const out = [], todo = [...list];
  while (todo.length) {
    const { t, c } = todo.pop();
    const mid = [0, 1, 2].map(i => between(t[i], t[(i + 1) % 3], 0.5));
    const long = Math.max(...[0, 1, 2].map(i => Math.hypot(...t[i].p.map((v, q) => v - t[(i + 1) % 3].p[q]))));
    const signs = [...t, ...mid].map(q => f(q.p) > 0);
    if (long > FINE && signs.some(v => v !== signs[0])) {
      todo.push({ t: [t[0], mid[0], mid[2]], c }, { t: [mid[0], t[1], mid[1]], c }, { t: [mid[2], mid[1], t[2]], c }, { t: mid, c });
      continue;
    }
    const v = t.map(q => { const s = f(q.p); return Math.abs(s) < 1e-3 ? 1e-3 : s; });
    const inside = v.filter(s => s > 0).length;
    if (inside === 0) { out.push({ t, c }); continue; }
    if (inside === 3) { out.push({ t, c: color }); continue; }
    const i = v.findIndex(s => (s > 0) === (inside === 1)), [a, b, d] = [t[i], t[(i + 1) % 3], t[(i + 2) % 3]];
    const ab = edge(f, a, b, v[i]), ad = edge(f, a, d, v[i]);
    const one = inside === 1 ? color : c, two = inside === 1 ? c : color;
    out.push({ t: [a, ab, ad], c: one }, { t: [ab, b, d], c: two }, { t: [ab, d, ad], c: two });
  }
  return out;
}
const surface = (f, lo, hi, h, base, ...paints) => {
  let list = skin(f, lo, hi, h).map(t => ({ t, c: base }));
  for (const [color, g] of paints) list = paint(list, color, g);
  return list;
};
// A thin thread through points, for whiskers and the mouth.
function thread(points, ra, rb, color, sides = 6) {
  const rings = points.map((p, i) => {
    const a = points[Math.max(i - 1, 0)], b = points[Math.min(i + 1, points.length - 1)], d = b.map((v, q) => v - a[q]);
    const l = Math.hypot(...d), w = d.map(v => v / l), up = Math.abs(w[2]) > 0.9 ? [1, 0, 0] : [0, 0, 1];
    const cr = (x, y) => [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]];
    let u = cr(w, up); const m = Math.hypot(...u); u = u.map(v => v / m); const s = cr(w, u);
    const r = ra + (rb - ra) * i / (points.length - 1);
    return Array.from({ length: sides }, (_, k) => { const g = 2 * Math.PI * k / sides, n = u.map((v, q) => v * Math.cos(g) + s[q] * Math.sin(g)); return { p: p.map((v, q) => v + n[q] * r), n }; });
  });
  const out = [];
  for (let i = 0; i + 1 < rings.length; i++) for (let k = 0; k < sides; k++) {
    const a = rings[i][k], b = rings[i][(k + 1) % sides], c = rings[i + 1][(k + 1) % sides], d = rings[i + 1][k];
    out.push({ t: [a, b, c], c: color }, { t: [a, c, d], c: color });
  }
  return out;
}

// The cat -------------------------------------------------------------------------
const parts = [];
const part = (name, parent, pivot, ...lists) => parts.push({ name, parent, pivot, list: lists.flat() });

// Body
const torso = melt(6, ball([-12.5, 0, 0], 8.9), ball([-3, 0, -1], 8.1), ball([8.5, 0, -0.2], 8.6),
  tube([10, 0, 2.5], [17.5, 0, 8.5], 7, 4.8), both(egg([9.5, 5.2, -3], [4.6, 3.4, 6])), tube([-17, 0, 3], [-21, 0, 5], 4, 2.6));
const body_stripes = both(p => {
  let f = -1;
  for (const [x, w] of [[-17.2, 1.1], [-11.8, 1.35], [-6, 1.35], [-0.2, 1.3], [5.6, 1.1]]) {
    const z = p[2] + 0.5, wide = w * smooth(-4.5, 5, z), bend = 1.6 * Math.sin(z * 0.35 + x) * 0.4 - 0.12 * (z - 8);
    f = Math.max(f, wide - 0.12 - Math.abs(p[0] - x - bend));
  }
  return f;
});
const spine = p => p[2] > 3 && p[0] < 12 ? 0.9 * smooth(13, 6, p[0]) - Math.abs(p[1]) : -1;
part('body', null, [0, 0, 0], surface(torso, [-26, -12, -13], [26, 12, 18], 1.7, 'orange', ['dark', any(body_stripes, spine)],
  ['cream', p => -melt(5, q => q[2] + 5.9, egg([17, 0, -1], [7.5, 5.4, 9.5]))(p)]));

// Head. Counted from the middle of the skull, C from the pivot in the neck.
const C = [8, 0, 6.5], EYE = [5.45, 3.0, 1.15], EYE_R = 4.2;
const ear = melt(1.5, p => {
  const q = [(p[0] + 0.6) * 1.35, p[1], p[2]]; return tube([0, 6.1, 5.2], [-0.4, 8.2, 12.6], 3.9, 1.25)(q) * 0.8;
});
const skull = melt(1.6, melt(3, egg([0, 0, 0], [9.2, 10.2, 8.7]), both(egg([2.2, 4.9, -3.1], [5.6, 5.4, 4.6]))),
  both(ball([7.9, 1.75, -3.2], 2.75)), egg([7.4, 0, -0.7], [2.4, 1.9, 2.4]), ball([7.4, 0, -5.5], 1.9));
const head = melt(1.4, skull, both(cut(0.6, ear, egg([3.2, 7.1, 8.6], [2.6, 2.0, 3.8]))));
const head_marks = any(
  p => p[0] > -6 && p[2] > 4.6 ? 0.85 * smooth(-6, 0, p[0]) * smooth(4.6, 6.6, p[2]) - Math.abs(p[1]) : -1,
  both(p => p[0] > -5 && p[2] > 4.4 ? 0.8 * smooth(-5, 0, p[0]) * smooth(4.4, 6.2, p[2]) - Math.abs(p[1] - 3 - 0.12 * (p[0] - 4)) : -1),
  both(p => p[1] > 6 ? 0.65 * smooth(6, 8, p[1]) * smooth(-5, 0, p[0]) - Math.abs(p[2] + 0.3 + 0.22 * (3 - p[0])) : -1),
  both(p => p[1] > 6 ? 0.65 * smooth(6, 8, p[1]) * smooth(-5, 0, p[0]) - Math.abs(p[2] + 3.2 + 0.3 * (3 - p[0])) : -1));
// Runs from outside towards the head until it meets the surface, for lines drawn on the face.
const on_face = (y, z, out) => { let x = 16; while (x > 0 && skull([x, y, z]) > 0.01) x -= Math.max(skull([x, y, z]) * 0.8, 0.005); return [x + out, y, z]; };
const mouth = s => [[0, -3.0], [0.15, -4.1], [0.75, -4.75], [1.6, -4.85], [2.5, -4.4], [3.1, -3.7]].map(([y, z]) => on_face(s * y, z, 0));
const whisker = (s, z, rise) => [0, 1, 2, 3, 4].map(i => [9.1 - 0.35 * i * i, s * (2.8 + 2.4 * i), z + rise * i - 0.09 * i * i]);
const at_head = l => l.map(({ t, c }) => ({ c, t: t.map(v => ({ p: v.p.map((x, i) => x + C[i]), n: v.n })) }));
part('head', 'body', [17, 0, 8], at_head([
  ...surface(head, [-11, -13, -11], [13, 13, 17], 1.25, 'orange', ['dark', head_marks],
    ['cream', any(p => p[0] > 4 ? 0.2 - both(melt(1, ball([7.9, 1.75, -3.2], 3.1), ball([7.2, 0, -5.4], 2.6)))(p) : -1,
      p => -5.6 - p[2] + 0.25 * (p[0] - 4))],
    ['pink', both(p => p[0] > -0.4 ? 0.1 - egg([2.2, 7.2, 8.9], [3.4, 1.9, 3.2])(p) : -1)]),
  ...surface(egg([10.15, 0, -1.5], [1.15, 1.5, 0.95]), [8, -2.5, -3.2], [12.2, 2.5, 0.4], 0.7, 'pink'),
  ...[-1, 1].flatMap(s => thread(mouth(s), 0.2, 0.14, 'dark')),
  ...[-1, 1].flatMap(s => [[-2.3, 0.35], [-3.1, 0], [-3.9, -0.35]].flatMap(([z, r]) => thread(whisker(s, z, r), 0.13, 0.04, 'white', 4))),
]));

// Eyes: looking ahead a little, big pupils. The lids cover them for a blink.
const N = (() => { const n = [0.917, 0.377, 0.12], l = Math.hypot(...n); return n.map(v => v / l); })();
const U = (() => { const l = Math.hypot(N[0], N[1]); return [-N[1] / l, N[0] / l, 0]; })();
const on_eye = (f, s) => p => {
  const q = [p[0] - EYE[0], p[1] * s - EYE[1], p[2] - EYE[2]], d = q[0] * N[0] + q[1] * N[1] + q[2] * N[2];
  return d < 0 ? -1 : f(q[0] * U[0] + q[1] * U[1], q[2] - N[2] * d);
};
const front = s => [[3.5, s > 0 ? -0.5 : -8.5, -4], [11, s > 0 ? 8.5 : 0.5, 6]];
const eyeball = (s, r) => ball([EYE[0], s * EYE[1], EYE[2]], r);
part('eyes', 'head', [0, 0, 0], ...[-1, 1].map(s => at_head(surface(eyeball(s, EYE_R), ...front(s), 0.95, 'green', ['dark', p => 0.36 - skull(p)],
  ['black', on_eye((u, v) => 1 - Math.hypot((u + 0.35) / 1.25, v / 2.05), s)], ['white', on_eye((u, v) => 0.62 - Math.hypot(u * s + 0.15, v - 1.0), s)]))));
part('lids', 'head', [0, 0, 0], ...[-1, 1].map(s => at_head([...surface(eyeball(s, EYE_R + 0.12), ...front(s), 0.95, 'orange'),
  ...thread([-2, -1.2, -0.4, 0.4, 1.2, 2].map(u => { const v = -0.75 + 0.17 * u * u, d = Math.sqrt((EYE_R + 0.12) ** 2 - u * u - v * v);
    return [EYE[0] + N[0] * d + U[0] * u, s * (EYE[1] + N[1] * d + U[1] * u), EYE[2] + N[2] * d + v]; }), 0.2, 0.2, 'dark')])));

// Legs: from the hip or shoulder to the knee, from there to the ankle, and the paw.
const LEGS = { front: { hip: [10, 5, -4], knee: [8, 5.2, -13], ankle: [10, 5.2, -23.2] }, back: { hip: [-12.5, 5.2, -2], knee: [-8.5, 5.8, -12], ankle: [-13.5, 5.6, -23.2] } };
const minus = (a, b) => a.map((v, i) => v - b[i]);
const bands = (list, w) => p => Math.max(...list.map(z => w * smooth(-3.2, 1.5, p[1] * p.side) - Math.abs(p[2] - z - 0.15 * p[0])));
for (const [end, l] of Object.entries(LEGS)) for (const s of [-1, 1]) {
  const m = v => [v[0], v[1] * s, v[2]], name = (end === 'front' ? 'f' : 'b') + (s < 0 ? 'l' : 'r');
  const k = m(minus(l.knee, l.hip)), a = m(minus(l.ankle, l.knee)), sided = f => p => { const q = [...p]; q.side = s; return f(q); };
  const upper = end === 'front' ? tube([0, 0, 0], k, 3.7, 2.5) : melt(3, egg([0.8, 0.4 * s, -3], [6, 3.7, 7]), tube([1, 0, -3], k, 3.6, 2.6));
  const lower = end === 'front' ? tube([0, 0, 0], a, 2.5, 2.1) : melt(1.5, tube([0, 0, 0], [-6.4, 0, -5.8], 2.6, 1.9), tube([-6.4, 0, -5.8], a, 1.9, 2.05));
  part(name + '_upper', 'body', m(l.hip), surface(upper, [-8, -6, -14], [9, 6, 6], 1.5, 'orange',
    ['dark', sided(bands(end === 'front' ? [-5.5] : [-2, -6.5], 0.75))]));
  part(name + '_lower', name + '_upper', k, surface(lower, [-10, -4, -14], [6, 4, 4], 1.25, 'orange',
    ['dark', sided(bands(end === 'front' ? [-2, -5.2] : [-8], 0.65))], ['cream', p => a[2] + 2.2 - p[2]]));
  const toe = y => egg([3.1 - 0.25 * y * y, 1.45 * y, -1.05], [1.6, 1.05, 1.55]);
  part(name + '_paw', name + '_lower', a, surface(melt(0.8, melt(1.5, ball([0, 0, 0], 2.1), egg([1.4, 0, -0.85], [2.9, 2.6, 1.85])), toe(-1), toe(0), toe(1)),
    [-4, -4.5, -4], [6, 4.5, 4], 0.95, 'cream'));
}

// Tail: six pieces that point backwards
const TAIL = 5.6, thick = i => 2.55 - 0.13 * i;
for (let i = 0; i < 6; i++) {
  const f = tube([0, 0, 0], [-TAIL, 0, 0], thick(i), thick(i + 1));
  part('tail' + (i + 1), i ? 'tail' + i : 'body', i ? [-TAIL, 0, 0] : [-20.2, 0, 4.6], surface(f, [-10, -4, -4], [4, 4, 4], 1.25, i === 5 ? 'dark' : 'orange',
    ...(i < 5 ? [['dark', p => 1.0 - Math.abs(p[0] + TAIL / 2)]] : [])));
}

// Writing -------------------------------------------------------------------------
let triangles = 0, points = 0;
const num = v => String(+v.toFixed(2));
const text = parts.map(q => {
  const by = {};
  for (const { t, c } of q.list) (by[c] = by[c] || []).push(t);
  const sections = Object.entries(by).map(([c, list]) => {
    const ids = new Map(), v = [], t = [];
    const id = w => { const key = [...w.p, ...w.n].map(num).join(); if (!ids.has(key)) { ids.set(key, ids.size); v.push(key); } return ids.get(key); };
    for (const [a, b, d] of list) {
      // Unreal sees the side from which the corners go round counterclockwise.
      const u = b.p.map((x, i) => x - a.p[i]), w = d.p.map((x, i) => x - a.p[i]);
      const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]];
      const tri = n.reduce((m, x, i) => m + x * (a.n[i] + b.n[i] + d.n[i]), 0) > 0 ? [a, d, b] : [a, b, d], i = tri.map(id);
      if (i[0] !== i[1] && i[1] !== i[2] && i[0] !== i[2]) t.push(...i);
    }
    triangles += t.length / 3; points += v.length;
    return `      { color = "${c}", v = { ${v.join(',')} },\n        t = { ${t.join(',')} } },`;
  });
  return `    { name = "${q.name}", ${q.parent ? `parent = "${q.parent}", ` : ''}pivot = { ${q.pivot.map(num).join(', ')} }, sections = {\n${sections.join('\n')}\n    } },`;
});
const out = path.join(__dirname, '..', 'cat_model.lua');
fs.writeFileSync(out, `-- Made by tools/make_cat.js: change the cat there, not here.
-- v: x, y, z and normal of every point; t: the three points of every triangle, counted from 0.
return {
  colors = { ${Object.entries(COLORS).map(([k, c]) => `${k} = { ${c.join(', ')} }`).join(', ')} },
  legs = { front = { knee = { ${minus(LEGS.front.knee, LEGS.front.hip).join(', ')} }, ankle = { ${minus(LEGS.front.ankle, LEGS.front.knee).map(num).join(', ')} } },
    back = { knee = { ${minus(LEGS.back.knee, LEGS.back.hip).map(num).join(', ')} }, ankle = { ${minus(LEGS.back.ankle, LEGS.back.knee).map(num).join(', ')} } } },
  parts = {
${text.join('\n')}
  },
}
`);
console.log(`${parts.length} parts, ${triangles} triangles, ${points} points, ${(fs.statSync(out).size / 1024).toFixed(0)} KB`);
