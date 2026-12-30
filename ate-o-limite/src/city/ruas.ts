/**
 * Tipos das ruas e o formato do mapa: Niterói, a ponte, o Centro e a Zona Sul do Rio de verdade.
 * x cresce para leste, z cresce para o sul, y é a altura. Tudo em metros.
 * O mapa vem pronto de scripts/prepara_mapa.py. Dele saem a malha, a colisão, o trânsito, os caminhos e o minimapa.
 */
export type Tipo = 'expressa' | 'avenida' | 'rua' | 'ponte' | 'servico' | 'tunel' | 'serra' | 'rodovia' | 'alca' | /** Rua residencial, de scripts/prepara_bairros.py: estreita e sem pintura. */ 'local';
export type Regiao = 'ponte' | 'niteroi' | 'rio';

/** Faixas por sentido e meia largura da pista. */
export const TIPOS: Record<Tipo, { faixas: number; meia: number; limite: number }> = {
  expressa: { faixas: 3, meia: 13, limite: 26 },
  avenida: { faixas: 2, meia: 9.5, limite: 19 },
  rua: { faixas: 1, meia: 6.5, limite: 14 },
  ponte: { faixas: 4, meia: 17, limite: 27 },
  servico: { faixas: 1, meia: 5, limite: 14 },
  tunel: { faixas: 2, meia: 9.5, limite: 24 },
  serra: { faixas: 1, meia: 7, limite: 17 },
  rodovia: { faixas: 3, meia: 7.5, limite: 27 },
  alca: { faixas: 1, meia: 5, limite: 17 },
  local: { faixas: 1, meia: 4.4, limite: 10 },
};

/** Um lugar de verdade, preparado por scripts/prepara_mapa.py a partir do OpenStreetMap. */
export interface Planta {
  nome: string; credito: string; nos: number[][];
  /** Canto (x, z) e número de quadrados de 12 m do terreno. */
  grade: number[];
  /** Cruzamentos com nome, para as missões. */
  lugares: Record<string, number>;
  trechos: { a: number; b: number; tipo: Tipo; nome: string; faixas: number; meia: number; mao: number; alto: number; pts: number[][]; /** Pedaço de uma avenida partida pelas ruas de bairro: o resto dela vem antes na lista. */ corte?: number }[];
  /** Onde todas as ruas residenciais entraram: x de, x até, z de, z até, e 1 se há prédios e não só casas. */
  bairros?: number[][];
  /** Terreno na grade do jogo, em 1/20 de metro, e um bit por quadrado de área verde. */
  alturas: string; verde: string;
  /** De scripts/prepara_predios.py: x, z, largura, fundo, giro, altura (0: não informada) e contorno em decímetros a partir do centro (vazio: retângulo). Os especiais trazem ainda o tipo e o nome. */
  predios: (number | number[] | string)[][];
  /** Um bit por quadrado do terreno: onde o jogo ainda pode inventar prédio. */
  inventa?: string;
  /** Morros vistos de longe, até o Cristo e o Pão de Açúcar: lado do quadrado, contagem e alturas em metros. */
  longe: { cel: number; nx: number; nz: number; h: string };
  /** Cortes por terreno livre, de uma rua a outra: x e z da entrada e da saída. Achados por scripts/acha_atalhos.mjs. */
  atalhos?: number[][];
  /**
   * De scripts/prepara_epoca.py: o que há na rua de verdade. `arvores`: três números de 16 bits por árvore (x e z em meios metros, espécie e altura em decímetros).
   * `casas` de favela: quatro números de 16 bits (x e z a 0,3 m do canto do mapa, largura, fundo, giro e altura). `favela`: um bit por quadrado. Pontos de ônibus e bancas: x, z e giro.
   */
  epoca?: { credito: string; arvores: string; casas: string; favela: string; ponto: number[][]; banca: number[][] };
}

/** A cidade já foi montada: solta o que só servia para isso. */
export function gasto(m: Planta) { m.trechos = []; m.predios = []; m.alturas = m.verde = ''; delete m.inventa; if (m.epoca) m.epoca = { ...m.epoca, arvores: '', casas: '', favela: '' }; }

export interface No { x: number; z: number; y: number; r: Regiao }
