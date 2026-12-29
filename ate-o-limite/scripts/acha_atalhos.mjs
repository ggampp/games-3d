// Procura atalhos: retas por terreno livre que ligam duas ruas e poupam caminho. Grava src/city/atalhos.json.
// Refazer sempre que o mapa ou os prédios mudarem: node --no-warnings scripts/acha_atalhos.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { Grid } from '../src/core/util.ts';
import { Cidade } from '../src/city/cidade.ts';
const cid = new Cidade({ ...JSON.parse(readFileSync('src/city/niteroi.json', 'utf8')), ...JSON.parse(readFileSync('src/city/predios.json', 'utf8')) }), LARG = 4.2, QUER = 26, LONGE = 420;
const RUAS = new Set(['avenida', 'rua', 'expressa']), serve = (v) => RUAS.has(v.tipo) && !v.alto && v.len > 60;
const parede = (x, z, y) => { for (const p of cid.gradePar.at(x, z)) { if (y + 1.5 < p.y0 || y > p.y1) continue; const ex = p.bx - p.ax, ez = p.bz - p.az, t = Math.max(0, Math.min(1, ((x - p.ax) * ex + (z - p.az) * ez) / (ex * ex + ez * ez))); if (Math.hypot(x - p.ax - ex * t, z - p.az - ez * t) < 2) return true; } return false; };
const dentro = (x, z) => { for (const p of grade.at(x, z)) { const dx = x - p.x, dz = z - p.z, s = Math.sin(p.yaw), c = Math.cos(p.yaw); if (Math.abs(dx * c - dz * s) < p.w / 2 + 1.5 && Math.abs(dx * s + dz * c) < p.d / 2 + 1.5) return true; } return false; };
const grade = new Grid(40); for (const p of cid.predios) { const r = Math.hypot(p.w, p.d) / 2 + 3; grade.add(p.x - r, p.z - r, p.x + r, p.z + r, p); }
const cand = [];
for (const v of cid.vias) if (serve(v)) for (let s = cid.raioNo[v.a] + 16; s < v.len - cid.raioNo[v.b] - 16; s += 18) for (const lado of [-1, 1]) for (const g of [0, 0.5, -0.5]) {
  const p = cid.ponto(v, s, lado * (v.meia + 1)), a0 = Math.atan2(-p.dz * lado, p.dx * lado) + g, sx = Math.sin(a0), sz = Math.cos(a0); let y = p.y, fim = null; if ([-LARG, 0, LARG].some((l) => parede(p.x - sx + sz * l, p.z - sz - sx * l, y))) continue;
  for (let d = 3; d < 150; d += 3) {
    const x = p.x + sx * d, z = p.z + sz * d, c = cid.chao(x, z, y + 1), h = c.y; if (c.tipo === 'agua' || c.tipo === 'rampa' || h < 2.2 || Math.abs(h - y) > 0.75) break;
    if (c.tipo === 'pista') { if ([-LARG, 0, LARG].some((l) => parede(x + sz * l, z - sx * l, h))) break; const o = cid.vias[c.via]; if (o !== v && serve(o) && o.nome !== v.nome && d > 38) { const q = cid.viaPerto(x, z, h, 30); if (q && q.via === o && q.s > 14 && q.s < o.len - 14) fim = { x, z, d, o, s: q.s }; } break; }
    if ([-LARG, 0, LARG].some((l) => { const X = x + sz * l, Z = z - sx * l; return parede(X, Z, h) || dentro(X, Z) || Math.abs(cid.terreno(X, Z) - cid.terreno(x, z)) > 1; })) break;
    y = h;
  }
  if (!fim) continue;
  const soma = (a, b) => (a === b ? 0 : cid.rota(a, b).reduce((k, t) => k + cid.vias[t.via].len, 0) || 1e9), o = fim.o;
  const reta = Math.min(...[[v.a, s], [v.b, v.len - s]].flatMap(([n, k]) => [[o.a, fim.s], [o.b, o.len - fim.s]].map(([m, q]) => k + q + soma(n, m)))), poupa = reta - fim.d;
  if (poupa > 90 && reta > fim.d * 2.2) cand.push({ p: [p.x, p.z, fim.x, fim.z], poupa, d: fim.d, de: v.nome, para: o.nome, reta });
}
cand.sort((a, b) => Math.min(b.poupa, 400) / b.d ** 0.5 - Math.min(a.poupa, 400) / a.d ** 0.5); const l = [];
for (const c of cand) { const mx = (c.p[0] + c.p[2]) / 2, mz = (c.p[1] + c.p[3]) / 2; if (l.length < QUER && l.every((q) => Math.hypot((q.p[0] + q.p[2]) / 2 - mx, (q.p[1] + q.p[3]) / 2 - mz) > LONGE)) l.push(c); }
for (const c of l) console.log(`${c.de} → ${c.para}: ${c.d} m em vez de ${c.reta.toFixed(0)}  (${c.p.map((q) => q.toFixed(0))})`);
console.log(cand.length, 'candidatos,', l.length, 'escolhidos'); writeFileSync('src/city/atalhos.json', '[\n' + l.map((c) => '  ' + JSON.stringify(c.p.map((q) => Math.round(q * 10) / 10))).join(',\n') + '\n]\n');
