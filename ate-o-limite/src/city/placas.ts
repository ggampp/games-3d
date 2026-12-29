import type { Cidade } from './cidade.ts';
import { entrada, giro, saida } from './guia.ts';

export interface Placas { rua: string; esq: string; dir: string; /** Metros até a esquina das transversais. */ dist: number }

const CURTO: [RegExp, string][] = [[/^Avenida /, 'Av. '], [/^Rua /, 'R. '], [/^Estrada /, 'Estr. '], [/^Rodovia /, 'Rod. '], [/^Alameda /, 'Al. '], [/^Travessa /, 'Tv. '], [/^Praça /, 'Pça. '], [/^Viaduto /, 'Vd. '], [/^Ladeira /, 'Lad. '],
  [/ Presidente /, ' Pres. '], [/ Professora? /, ' Prof. '], [/ Engenheiro /, ' Eng. '], [/ Doutora? /, ' Dr. '], [/ General /, ' Gen. '], [/ Marechal /, ' Mal. '], [/ Almirante /, ' Alm. '], [/ Desembargador /, ' Des. '], [/ Jornalista /, ' Jorn. '], [/ Prefeito /, ' Pref. '], [/ Governador /, ' Gov. '], [/ Senador /, ' Sen. '], [/ Coronel /, ' Cel. '], [/ Capitão /, ' Cap. '], [/ Visconde /, ' Visc. '], [/ Repórter /, ' Rep. '], [/ Nossa Senhora /, ' N. Sra. ']];
/** Nome como numa placa: títulos abreviados e, se ainda for comprido, sem os nomes do meio. */
export function abrevia(nome: string, max = 26) {
  let s = nome; for (const [a, b] of CURTO) s = s.replace(a, b);
  if (s.length > max) { const p = s.split(' '), fim = p[p.length - 1]; let i = p.length - 1; while (i > 2 && [...p.slice(0, i), fim].join(' ').length > max) i--; s = [...p.slice(0, i).filter((q, k, l) => k < l.length - 1 || !/^(d[aeo]s?|e)$/.test(q)), fim].join(' '); }
  return s;
}

/** A rua em que se está e as transversais da próxima esquina, seguindo em frente. Só entram ruas em que a mão deixa entrar. */
export function placas(cid: Cidade, x: number, z: number, y: number, rumo: number, alcance = 420): Placas | null {
  const q = cid.viaPerto(x, z, y, 30); if (!q) return null;
  let v = q.via; const a = cid.ponto(v, q.s); let direto = a.dx * Math.sin(rumo) + a.dz * Math.cos(rumo) >= 0, dist = direto ? v.len - q.s : q.s;
  const r: Placas = { rua: v.nome, esq: '', dir: '', dist: 0 }; let nome = v.nome;
  for (let n = 0; n < 14 && dist < alcance; n++) {
    const no = direto ? v.b : v.a, sai = saida(cid, v, direto); let segue: { via: typeof v; direto: boolean; g: number } | null = null, le = 0, ld = 0;
    for (const l of cid.ligacoes[no]) {
      const w = cid.vias[l.via]; if (w === v) continue; const d = w.a === no; if (w.mao && !d) continue;
      const g = giro(sai, entrada(cid, w, d)), m = Math.abs(g);
      if (m < 0.75 && (!segue || (w.nome === nome ? m - 0.6 : m) < (segue.via.nome === nome ? Math.abs(segue.g) - 0.6 : Math.abs(segue.g)))) segue = { via: w, direto: d, g };
      if (m > 0.5 && m < 2.7 && w.nome !== nome && w.nome !== r.rua) { if (g > 0) { if (w.meia > le) { le = w.meia; r.esq = w.nome; } } else if (w.meia > ld) { ld = w.meia; r.dir = w.nome; } }
    }
    // Quem segue em frente não é transversal.
    if (segue) { const s = segue.via.nome; if (r.esq === s && giro(sai, entrada(cid, segue.via, segue.direto)) > 0) r.esq = ''; if (r.dir === s && giro(sai, entrada(cid, segue.via, segue.direto)) < 0) r.dir = ''; }
    if (r.esq || r.dir) { r.dist = dist; return r; }
    if (!segue) break;
    v = segue.via; direto = segue.direto; nome = v.nome; dist += v.len;
  }
  r.dist = dist; return r;
}
