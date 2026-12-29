/** Prédios especiais (scripts/prepara_predios.py diz onde) e pontos famosos, modelados no Sculta em modelos/predios. */
export type Especial = 'igreja' | 'capela' | 'escola' | 'hospital' | 'posto' | 'terminal' | 'estacao' | 'delegacia' | 'hotel' | 'teatro' | 'museu' | 'palacete' | 'shopping';
/** Largura, fundo e altura do modelo. `inteiro`: o modelo é o prédio todo; sem isso, é só a frente, colada no contorno real. `placa`: altura, largura e distância do centro até a frente do letreiro. */
export const MOLDES: Record<Especial, { w: number; d: number; h: number; inteiro?: boolean; placa?: [number, number, number]; cor?: number }> = {
  igreja: { w: 14, d: 28, h: 18, inteiro: true, placa: [5.75, 5.6, 14.28] }, capela: { w: 8, d: 14, h: 9, inteiro: true, placa: [4.55, 4.4, 7.2] },
  posto: { w: 18, d: 16, h: 6.5, inteiro: true }, terminal: { w: 34, d: 16, h: 7, inteiro: true, placa: [5.25, 9, 8.3] }, estacao: { w: 28, d: 18, h: 12, inteiro: true, placa: [8.6, 7.4, 9.36] },
  delegacia: { w: 18, d: 12, h: 8, inteiro: true, placa: [4.35, 7, 6.25] }, teatro: { w: 20, d: 24, h: 12, inteiro: true, placa: [8.8, 12, 10.5] }, museu: { w: 24, d: 18, h: 10.6, inteiro: true, placa: [9.4, 13, 7.9] }, palacete: { w: 24, d: 18, h: 11.6, inteiro: true, placa: [5.4, 6.6, 9.2] },
  escola: { w: 30, d: 5, h: 8.8, placa: [4.35, 9, 6.35], cor: 0xd8d6cf }, hospital: { w: 24, d: 6, h: 15.4, placa: [3.9, 8, 7.9], cor: 0xf2efe6 }, hotel: { w: 20, d: 6, h: 9.4, cor: 0xead6a8 }, shopping: { w: 32, d: 7, h: 11, cor: 0xf0ece0 },
};

/** Pontos famosos: modelo, nome, centro de verdade, para onde olha a frente (graus, do sul para o leste; lista: a que der para a rua mais perto), largura, fundo e altura do corpo. */
export const FAMOSOS: { m: string; nome: string; x: number; z: number; frente: number | number[]; w: number; d: number; h: number; mar?: boolean }[] = [
  { m: 'f_theatro', nome: 'Theatro Municipal', x: -6499, z: 2748, frente: 22, w: 42, d: 70, h: 17 },
  { m: 'f_biblioteca', nome: 'Biblioteca Nacional', x: -6367, z: 2817, frente: 290, w: 80, d: 44, h: 18 },
  { m: 'f_belasartes', nome: 'Museu Nacional de Belas Artes', x: -6410, z: 2712, frente: 290, w: 65, d: 44, h: 16 },
  { m: 'f_capanema', nome: 'Palácio Gustavo Capanema', x: -6200, z: 2767, frente: [18, 198], w: 70, d: 30, h: 56 },
  { m: 'f_tiradentes', nome: 'Palácio Tiradentes', x: -6213, z: 2179, frente: 305, w: 39, d: 50, h: 18 },
  { m: 'f_ccbb', nome: 'Centro Cultural Banco do Brasil', x: -6459, z: 1864, frente: [23, 113, 203, 293], w: 61, d: 43, h: 26 },
  { m: 'f_candelaria', nome: 'Igreja da Candelária', x: -6614, z: 1841, frente: 110, w: 36, d: 62, h: 18 },
  { m: 'f_gabinete', nome: 'Real Gabinete Português de Leitura', x: -7070, z: 2336, frente: [30, 210], w: 23, d: 32, h: 16 },
  { m: 'f_itamaraty', nome: 'Palácio do Itamaraty', x: -7663, z: 2056, frente: [20, 200], w: 43, d: 40, h: 13 },
  { m: 'f_saobento', nome: 'Mosteiro de São Bento', x: -6626, z: 1397, frente: [12, 102, 192, 282], w: 62, d: 50, h: 14 },
  { m: 'f_mar', nome: 'Museu de Arte do Rio', x: -7027, z: 1349, frente: [69, 249], w: 54, d: 24, h: 20 },
  { m: 'f_ilhafiscal', nome: 'Ilha Fiscal', x: -5442, z: 1405, frente: 197, w: 46, d: 15, h: 12, mar: true },
  { m: 'f_barcas', nome: 'Estação das Barcas, Praça XV', x: -6047, z: 2080, frente: 317, w: 64, d: 24, h: 11 },
  { m: 'f_central', nome: 'Central do Brasil', x: -8026, z: 2173, frente: 20, w: 60, d: 40, h: 60 },
  { m: 'f_novorio', nome: 'Rodoviária Novo Rio', x: -9816, z: 1680, frente: [59, 149, 239, 329], w: 119, d: 70, h: 12 },
  { m: 'f_leopoldina', nome: 'Estação da Leopoldina', x: -9982, z: 2605, frente: 93, w: 91, d: 50, h: 19 },
  { m: 'f_catete', nome: 'Palácio do Catete', x: -6450, z: 4610, frente: 275, w: 34, d: 28, h: 19 },
  { m: 'f_arariboia', nome: 'Estação Arariboia', x: -1136, z: 1046, frente: 83, w: 72, d: 34, h: 10 },
  { m: 'f_goulart', nome: 'Terminal João Goulart', x: -1237, z: 778, frente: [178, 358], w: 148, d: 24, h: 7 },
  { m: 'f_popular', nome: 'Teatro Popular de Niterói', x: -1541, z: 639, frente: [0, 180], w: 54, d: 32, h: 12 },
  { m: 'f_mac', nome: 'Museu de Arte Contemporânea', x: -1289, z: 2624, frente: 30, w: 22, d: 22, h: 12 },
  { m: 'f_catedralnit', nome: 'Catedral São João Batista', x: -727, z: 808, frente: [95, 275], w: 21, d: 44, h: 13 },
];
