import { CEL, type Cidade, type Via } from '../city/cidade.ts';
import { abrevia } from '../city/placas.ts';

const LARGURA: Partial<Record<Via['tipo'], number>> = { local: 0, servico: 0, alca: 1, rua: 1, serra: 1, avenida: 2, tunel: 2, expressa: 3, rodovia: 3, ponte: 3 };
const MAR = [38, 104, 138], RASO = [92, 170, 180], LAGOA = [24, 72, 66], AREIA = [231, 213, 168], MATO = [104, 140, 82], MATA = [44, 86, 52], CASAS = [150, 148, 128], PEDRA = [128, 122, 110], FIM = [22, 58, 74];
interface Caixa { a: number; b: number; c: number; d: number }

/**
 * O mapa grande visto de perto, desenhado na hora como uma foto aérea: relevo com luz, mar, lagoa, areia, telhados, ruas na largura delas e nomes.
 * O mapinha do canto segue na imagem pronta de tela.ts, que é mais barata.
 */
export class Atlas {
  private cid: Cidade; private tela = document.createElement('canvas');
  private vias: { v: Via; q: Caixa; r: number }[]; private cheio: Uint8Array | null = null; private chao: Uint8Array; private sol: Uint8Array | null = null;
  constructor(cid: Cidade) {
    this.cid = cid; this.chao = new Uint8Array(cid.tnx * cid.tnz);
    this.vias = cid.vias.map((v) => ({ v, r: LARGURA[v.tipo] ?? 1, q: { a: Math.min(...v.px), b: Math.max(...v.px), c: Math.min(...v.pz), d: Math.max(...v.pz) } })).sort((a, b) => Number(!!a.v.alto) - Number(!!b.v.alto) || a.r - b.r);
  }
  /** O que cobre um quadrado do terreno: 1 areia, 2 mato, 3 casas. Só é calculado quando aparece. */
  private tipo(i: number, j: number) {
    const c = this.cid, k = j * c.tnx + i; if (this.chao[k]) return this.chao[k];
    if (!this.cheio) { const m = (this.cheio = new Uint8Array(c.tnx * c.tnz)); for (const p of c.predios) { const a = Math.floor((p.x - c.tx0) / CEL), b = Math.floor((p.z - c.tz0) / CEL); for (let e = -1; e <= 1; e++) for (let f = -1; f <= 1; f++) if (a + e >= 0 && b + f >= 0 && a + e < c.tnx && b + f < c.tnz) m[(b + f) * c.tnx + a + e] = 1; } }
    const x = c.tx0 + (i + 0.5) * CEL, z = c.tz0 + (j + 0.5) * CEL; return (this.chao[k] = c.areia(x, z) ? 1 : c.ehVerde(i, j) ? 2 : this.cheio[k] ? 3 : c.ehAreia(x, z) ? 1 : 2);
  }
  /** Luz (0,5 a 1,45) e pedra à vista (0 a 1) em cada canto do terreno, para o morro não sair quadriculado. */
  private relevo() {
    if (this.sol) return this.sol; const c = this.cid, n = c.tnx + 1, A = c.alturas, S = (this.sol = new Uint8Array(A.length * 2));
    for (let j = 0; j <= c.tnz; j++) for (let i = 0; i <= c.tnx; i++) { const m = j * n + i, gx = (A[j * n + Math.min(c.tnx, i + 1)] - A[j * n + Math.max(0, i - 1)]) / (2 * CEL), gz = (A[Math.min(c.tnz, j + 1) * n + i] - A[Math.max(0, j - 1) * n + i]) / (2 * CEL); S[m * 2] = Math.max(0.5, Math.min(1.45, 1 - gx * 0.75 - gz * 0.75)) * 170; S[m * 2 + 1] = Math.min(1, Math.max(0, (Math.hypot(gx, gz) - 0.7) * 1.6)) * 255; }
    return S;
  }
  /** Pinta o fundo de `g`, com (x, z) no meio e `k` pontos por metro. `rapido`: enquanto se arrasta. */
  pinta(g: CanvasRenderingContext2D, x: number, z: number, k: number, rapido: boolean) {
    const c = this.cid, w = g.canvas.width, h = g.canvas.height, P = rapido ? 7 : 2, T = this.tela, tw = (T.width = Math.ceil(w / P)), th = (T.height = Math.ceil(h / P)), gt = T.getContext('2d')!, im = gt.createImageData(tw, th), D = im.data, W = c.aguas(), e = P / k, A = c.alturas, n1 = c.tnx + 1, S = this.relevo(), CORES = [AREIA, AREIA, MATO, CASAS];
    for (let j = 0, q = 0; j < th; j++) for (let i = 0; i < tw; i++, q += 4) {
      const X = x + (i * P - w / 2) / k, Z = z + (j * P - h / 2) / k, u0 = (X - c.tx0) / CEL, v0 = (Z - c.tz0) / CEL, u = Math.max(0, Math.min(c.tnx - 0.01, u0)), v = Math.max(0, Math.min(c.tnz - 0.01, v0)), fora = Math.min(1, Math.max(Math.abs(u - u0), Math.abs(v - v0)) / 26), a = Math.floor(u), b = Math.floor(v); let r = MAR[0], s = MAR[1], t = MAR[2];
      if (fora < 1) {
        const f = u - a, o = v - b, m = b * n1 + a, A0 = A[m], A1 = A[m + 1], A2 = A[m + n1], A3 = A[m + n1 + 1], y = (A0 * (1 - f) + A1 * f) * (1 - o) + (A2 * (1 - f) + A3 * f) * o;
        if (y < 0.35) { // água: rasa perto da margem
          let lago = W[b * c.tnx + a] === 2; if (!W[b * c.tnx + a]) for (const [d0, d1] of [[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0], [0, 2], [0, -2]]) if (W[Math.max(0, Math.min(c.tnz - 1, b + d1)) * c.tnx + Math.max(0, Math.min(c.tnx - 1, a + d0))] === 2) lago = true;
          const F = lago ? LAGOA : MAR, R = lago ? MATO : RASO, l = Math.max(0, 1 + (y - 0.35) / (lago ? 2.5 : 6)) * (lago ? 0.5 : 0.85); r = F[0] + (R[0] - F[0]) * l; s = F[1] + (R[1] - F[1]) * l; t = F[2] + (R[2] - F[2]) * l;
        } else {
          // A cor vem dos quatro quadrados em volta, misturada: a beira da areia e da mata sai macia.
          const u2 = u - 0.5, v2 = v - 0.5, a2 = Math.max(0, Math.min(c.tnx - 2, Math.floor(u2))), b2 = Math.max(0, Math.min(c.tnz - 2, Math.floor(v2))), f2 = Math.max(0, Math.min(1, u2 - a2)), o2 = Math.max(0, Math.min(1, v2 - b2));
          let K0 = 0, K1 = 0, K2 = 0, mato = 0, casa = 0, seco = 0;
          for (let t = 0; t < 4; t++) { const p = (t & 1 ? f2 : 1 - f2) * (t > 1 ? o2 : 1 - o2), K = this.tipo(a2 + (t & 1), b2 + (t >> 1)), F = CORES[K]; K0 += F[0] * p; K1 += F[1] * p; K2 += F[2] * p; if (K === 2) mato += p; else if (K === 3) casa += p; else seco += p; }
          const alto = Math.min(1, Math.max(0, (y - 9) / 22)) * (mato + casa * 0.35), L = (d: number) => (S[m * 2 + d] * (1 - f) + S[m * 2 + 2 + d] * f) * (1 - o) + (S[(m + n1) * 2 + d] * (1 - f) + S[(m + n1) * 2 + 2 + d] * f) * o, luz = L(0) / 170, inc = L(1) / 255 * (1 - seco);
          // Grão miúdo que não muda quando o mapa anda: copa de árvore na mata, nada na areia.
          const G = luz * (1 + ((((Math.floor(X / Math.max(4, e)) * 73856093) ^ (Math.floor(Z / Math.max(4, e)) * 19349663)) >>> 3) % 29 / 28 - 0.5) * 0.17 * mato);
          r = K0 + (MATA[0] - K0) * alto; s = K1 + (MATA[1] - K1) * alto; t = K2 + (MATA[2] - K2) * alto; r = (r + (PEDRA[0] - r) * inc) * G; s = (s + (PEDRA[1] - s) * inc) * G; t = (t + (PEDRA[2] - t) * inc) * G;
        }
      }
      // Fora do mapa a cor da beira vai sumindo, em vez de um corte reto.
      if (fora) { r += (FIM[0] - r) * fora; s += (FIM[1] - s) * fora; t += (FIM[2] - t) * fora; }
      D[q] = r; D[q + 1] = s; D[q + 2] = t; D[q + 3] = 255;
    }
    gt.putImageData(im, 0, 0); g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.imageSmoothingEnabled = true; g.drawImage(T, 0, 0, tw * P, th * P);
    const X = (v: number) => (v - x) * k + w / 2, Z = (v: number) => (v - z) * k + h / 2, x0 = x - w / 2 / k, x1 = x + w / 2 / k, z0 = z - h / 2 / k, z1 = z + h / 2 / k, ve = (q: Caixa) => q.b > x0 - 20 && q.a < x1 + 20 && q.d > z0 - 20 && q.c < z1 + 20, l = this.vias.filter((q) => ve(q.q) && (q.r || k > 0.07));
    if (k > 0.26 && !rapido) this.telhados(g, X, Z, k, x0, x1, z0, z1);
    g.lineCap = g.lineJoin = 'round';
    for (const p of [0, 1]) for (const { v, r } of l) {
      const larg = Math.max([1.1, 1.8, 2.6, 3.4][r], v.meia * 2 * k), tunel = v.tipo === 'tunel'; if (!p && !r && k < 0.16) continue;
      g.strokeStyle = p ? (tunel ? '#9fb0bd' : r > 2 ? '#ffe7a3' : r === 2 ? '#fff6dc' : r ? '#f6f1e4' : '#d9d5cb') : 'rgba(20,28,30,.62)'; g.lineWidth = p ? larg : larg + (r ? 2.6 : 1.6); g.setLineDash(tunel ? [6, 5] : []);
      g.beginPath(); const N = v.px.length, salta = Math.max(1, Math.floor(2.5 / (9 * k))); for (let i = 0; i < N; i += i + salta < N || i === N - 1 ? salta : N - 1 - i) { if (i) g.lineTo(X(v.px[i]), Z(v.pz[i])); else g.moveTo(X(v.px[0]), Z(v.pz[0])); if (i === N - 1) break; } g.stroke();
    }
    g.setLineDash([]); if (k > 0.2 && !rapido) this.nomes(g, l.map((q) => q.v), X, Z, k); g.restore();
  }
  private telhados(g: CanvasRenderingContext2D, X: (v: number) => number, Z: (v: number) => number, k: number, x0: number, x1: number, z0: number, z1: number) {
    const c = this.cid; g.fillStyle = 'rgba(30,54,28,.85)';
    if (k > 0.42) for (const o of c.objetos) if (o.x > x0 && o.x < x1 && o.z > z0 && o.z < z1 && (o.tipo === 'arvore' || o.tipo === 'sombreiro' || o.tipo === 'palmeira' || o.tipo === 'ipe')) { g.beginPath(); g.arc(X(o.x), Z(o.z), Math.max(1.1, (o.tipo === 'sombreiro' ? 3 : 2.1) * k * (o.esc ?? 1)), 0, 7); g.fill(); }
    // Um caminho por cor: dezenas de milhares de telhados em poucas pinturas.
    const cores = ['#c96f4c', '#b9603f', '#d8835c', '#cfc8b8', '#b3aca0'], cam = cores.map(() => new Path2D()), sombra = new Path2D();
    for (const p of c.predios) {
      if (p.x < x0 - 30 || p.x > x1 + 30 || p.z < z0 - 30 || p.z > z1 + 30) continue;
      const q = cam[p.casa && p.estilo !== 7 ? (p.cor % 5 ? p.cor % 3 : 4) : 3 + (p.cor & 1)], s = Math.sin(p.yaw), e = Math.cos(p.yaw), F = p.forma ?? [-1, -1, 1, -1, 1, 1, -1, 1].map((u, i, l) => (i % 2 ? (-l[i - 1] * p.w * s + u * p.d * e) / 2 : (u * p.w * e + l[i + 1] * p.d * s) / 2)), D = Math.min(5, p.h * 0.28) * k;
      for (const [cx, d] of k > 0.42 ? ([[sombra, D], [q, 0]] as const) : ([[q, 0]] as const)) { for (let i = 0; i < F.length; i += 2) { const a = X(p.x + F[i]) + d, b = Z(p.z + F[i + 1]) + d; if (i) cx.lineTo(a, b); else cx.moveTo(a, b); } cx.closePath(); }
    }
    g.fillStyle = 'rgba(18,24,26,.34)'; g.fill(sombra); cam.forEach((q, i) => { g.fillStyle = cores[i]; g.fill(q); });
    if (k > 0.5) { g.fillStyle = '#3fc0de'; for (const [x, , z, yaw] of c.piscinas) if (x > x0 && x < x1 && z > z0 && z < z1) { g.save(); g.translate(X(x), Z(z)); g.rotate(-yaw); g.fillRect(-1.5 * k, -2.5 * k, 3 * k, 5 * k); g.restore(); } }
  }
  /** Nome de cada rua ao longo dela, uma vez a cada tanto. */
  private nomes(g: CanvasRenderingContext2D, l: Via[], X: (v: number) => number, Z: (v: number) => number, k: number) {
    const postos: { nome: string; x: number; z: number; p: [number, number][] }[] = []; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';
    const soma = new Map<string, number>(); for (const v of l) soma.set(v.nome, (soma.get(v.nome) ?? 0) + v.len);
    for (const v of [...l].sort((a, b) => (LARGURA[b.tipo] ?? 1) - (LARGURA[a.tipo] ?? 1) || b.len - a.len)) {
      const r = LARGURA[v.tipo] ?? 1; if (/sem nome|Alça|Retorno/.test(v.nome) || (!r && k < 0.42)) continue; const total = soma.get(v.nome)! * k; if (total < 40) continue;
      const n = v.px.length, i = n >> 1, x = X(v.px[i]), z = Z(v.pz[i]); if (x < 30 || z < 30 || x > g.canvas.width - 30 || z > g.canvas.height - 30) continue;
      const t = r > 1 ? 17 : r ? 15 : 13, txt = abrevia(v.nome, r ? 34 : 26); g.font = `700 ${t}px "Barlow Condensed"`; const m = g.measureText(txt).width / 2;
      if (total < m * (r ? 1.1 : 2.15) || postos.some((q) => q.nome === v.nome && Math.hypot(q.x - x, q.z - z) < 420)) continue;
      const a = Math.max(0, i - 2), b = Math.min(n - 1, i + 2); let ang = Math.atan2(v.pz[b] - v.pz[a], v.px[b] - v.px[a]); if (ang > 1.6) ang -= Math.PI; if (ang < -1.55) ang += Math.PI;
      const p: [number, number][] = []; for (let d = -m; d <= m; d += 9) p.push([x + Math.cos(ang) * d, z + Math.sin(ang) * d]);
      if (postos.some((q) => Math.hypot(q.x - x, q.z - z) < 260 && q.p.some(([u, w]) => p.some(([e, f]) => Math.abs(u - e) < 14 && Math.abs(w - f) < 14)))) continue;
      postos.push({ nome: v.nome, x, z, p }); g.save(); g.translate(x, z); g.rotate(ang); g.strokeStyle = 'rgba(16,22,24,.85)'; g.lineWidth = 3.6; g.strokeText(txt, 0, 0.5); g.fillStyle = '#fffaf0'; g.fillText(txt, 0, 0.5); g.restore();
    }
  }
}
