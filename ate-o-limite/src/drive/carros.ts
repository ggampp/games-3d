/** Fichas dos carros. A mesma ficha gera a forma (malha com peças), o jeito de dirigir e o som. */
export type Classe = 'velocidade' | 'agressao' | 'manobra';
export type Forma = 'cupe' | 'sedan' | 'hatch' | 'picape' | 'van' | 'onibus' | 'caminhao' | 'tanque' | 'fusca' | 'buggy' | 'moto';

export interface Ficha {
  id: string; nome: string; forma: Forma; classe: Classe;
  comp: number; larg: number; alt: number; roda: number; eixo: number;
  massa: number; vmax: number; vturbo: number; acel: number; curva: number; deriva: number; forca: number;
  cores: number[]; frase: string; como: string;
  /** Cor do aro da roda de liga. Sem ela, prata. */
  aro?: number;
  /** Usa a malha de outro carro. */
  modelo?: string;
  /** Pintura sobre o mesmo modelo: cor de cada material que muda. As peças opcionais (op_...) só aparecem se citadas aqui. */
  pele?: Record<string, number>;
  /** Roda no trânsito: calota de plástico ou liga raiada. Sem isso, aço com calota pequena. */
  aros?: 'calota' | 'raiada';
}

const base = { comp: 4.4, larg: 1.95, alt: 1.35, roda: 0.36, eixo: 1.35, massa: 1300, vmax: 58, vturbo: 86, acel: 20, curva: 1, deriva: 1, forca: 1 };
const V = (f: Partial<Ficha> & Pick<Ficha, 'id' | 'nome' | 'forma' | 'classe' | 'cores' | 'frase' | 'como'>): Ficha => ({ ...base, ...f });

/** Carros do jogador: 4 de cada tipo. */
export const CARROS: Ficha[] = [
  V({ id: 'fubica', nome: 'Fubica', forma: 'fusca', classe: 'velocidade', comp: 4.1, larg: 1.74, alt: 1.52, roda: 0.35, eixo: 1.24, vmax: 56, vturbo: 82, acel: 19, cores: [0x1f6b48, 0xf2b632, 0x2f8f9d, 0xe4572e, 0xf0ead8], frase: 'Velha de guerra, mas não nega fogo.', como: 'inicio' }),
  V({ id: 'relampago', nome: 'Relâmpago', forma: 'cupe', classe: 'velocidade', vmax: 60, vturbo: 88, acel: 21, cores: [0xe8332a, 0x1f6feb, 0xf5f5f0], frase: 'Chega antes do barulho.', como: 'rua' }),
  V({ id: 'garoa', nome: 'Garoa', forma: 'cupe', classe: 'velocidade', alt: 1.22, vmax: 62, vturbo: 91, acel: 22, curva: 1.05, cores: [0x8fa3ad, 0x5b2a86, 0x111418], frase: 'Fina, fria e constante.', como: 'rival', aro: 0x3a3e45 }),
  V({ id: 'cometa', nome: 'Cometa', forma: 'cupe', classe: 'velocidade', comp: 4.6, larg: 2.02, alt: 1.14, vmax: 65, vturbo: 96, acel: 24, curva: 1.05, massa: 1200, cores: [0x12c2a9, 0xff7a00, 0xf5f5f0], frase: 'Passa uma vez na vida. Pisque e perca.', como: 'elite', aro: 0xf5f5f0 }),
  V({ id: 'marreta', nome: 'Marreta', forma: 'sedan', classe: 'agressao', comp: 4.9, larg: 2.05, alt: 1.45, massa: 1900, vmax: 55, vturbo: 80, acel: 18, curva: 0.95, forca: 1.35, cores: [0x3a3f47, 0xb3202a, 0xe3c15b], frase: 'Pede licença com o para-choque.', como: 'inicio', aro: 0x34373d }),
  V({ id: 'jamanta', nome: 'Jamanta', forma: 'picape', classe: 'agressao', comp: 5.4, larg: 2.15, alt: 1.85, roda: 0.46, eixo: 1.7, massa: 2600, vmax: 53, vturbo: 77, acel: 17, curva: 0.9, forca: 1.7, cores: [0x2e6b3f, 0xf08a24, 0x20242b], frase: 'Não freia. Empurra.', como: 'pista', aro: 0x2c2f34 }),
  V({ id: 'touro', nome: 'Touro', forma: 'cupe', classe: 'agressao', comp: 4.8, larg: 2.08, alt: 1.36, massa: 1950, vmax: 58, vturbo: 84, acel: 20, forca: 1.5, cores: [0x7d1020, 0x1b1b1f, 0xf2b632], frase: 'Vermelho por fora, bravo por dentro.', como: 'rival', aro: 0xf2efe6 }),
  V({ id: 'britadeira', nome: 'Britadeira', forma: 'van', classe: 'agressao', comp: 5.0, larg: 2.15, alt: 2.0, roda: 0.42, eixo: 1.55, massa: 3000, vmax: 55, vturbo: 80, acel: 18, curva: 0.9, forca: 1.95, cores: [0xffb000, 0x5d6970, 0x24304a], frase: 'Abre estrada onde não tem.', como: 'rival', aro: 0xff8a2a }),
  V({ id: 'pipa', nome: 'Pipa', forma: 'hatch', classe: 'manobra', comp: 3.9, larg: 1.85, alt: 1.48, eixo: 1.24, massa: 1050, vmax: 55, vturbo: 79, acel: 20, curva: 1.18, deriva: 1.25, cores: [0x31b7e8, 0xff4d8d, 0xf4e04d], frase: 'Solta no vento, presa por um fio.', como: 'rua', aro: 0xf7f3e6 }),
  V({ id: 'moleque', nome: 'Moleque', forma: 'hatch', classe: 'manobra', comp: 3.7, larg: 1.82, alt: 1.45, eixo: 1.16, massa: 980, vmax: 56, vturbo: 80, acel: 21, curva: 1.22, deriva: 1.3, cores: [0x7ac943, 0xff5a36, 0x2b2d42], frase: 'Faz arte e sai correndo.', como: 'rival', aro: 0xffffff }),
  V({ id: 'capoeira', nome: 'Capoeira', forma: 'buggy', classe: 'manobra', comp: 3.8, larg: 2.0, alt: 1.5, roda: 0.46, massa: 900, vmax: 56, vturbo: 80, acel: 22, curva: 1.2, deriva: 1.4, cores: [0xf5f5f0, 0xe8332a, 0x2f8f9d], frase: 'Roda, gira e cai em pé.', como: 'rival', aro: 0xf2c14a }),
  V({ id: 'bodoque', nome: 'Bodoque', forma: 'cupe', classe: 'manobra', comp: 4.1, larg: 1.92, alt: 1.25, eixo: 1.27, massa: 1100, vmax: 60, vturbo: 87, acel: 23, curva: 1.2, deriva: 1.3, cores: [0xb14aed, 0x20c997, 0xffd43b], frase: 'Estica, mira e solta.', como: 'rival', aro: 0xe6b84a }),
];
/** Prêmios fora da conta dos 12. */
export const EXTRAS: Ficha[] = [
  V({ id: 'limite', nome: 'Até o Limite', forma: 'cupe', classe: 'velocidade', comp: 4.6, larg: 2.05, alt: 1.12, vmax: 67, vturbo: 100, acel: 26, curva: 1.12, forca: 1.4, deriva: 1.2, cores: [0xffc400, 0xffffff, 0x111111], frase: 'Para quem fez as 120 estrelas.', como: 'final', aro: 0xe8b32e }),
  V({ id: 'cinquentinha', nome: 'Cinquentinha', forma: 'moto', classe: 'manobra', comp: 2.2, larg: 0.8, alt: 1.5, roda: 0.33, eixo: 0.72, massa: 420, vmax: 58, vturbo: 82, acel: 25, curva: 1.3, deriva: 1.1, forca: 0.5, cores: [0xe8332a, 0x1f6feb, 0xf2b632], frase: 'Cabe em qualquer lugar. Menos embaixo de ônibus.', como: 'moto' }),
  V({ id: 'trovoada', nome: 'Trovoada', forma: 'moto', classe: 'velocidade', comp: 2.35, larg: 0.85, alt: 1.45, roda: 0.35, eixo: 0.78, massa: 480, vmax: 66, vturbo: 98, acel: 30, curva: 1.2, deriva: 0.9, forca: 0.5, cores: [0x111418, 0x12c2a9, 0xff7a00], frase: 'O barulho avisa. A curva não.', como: 'moto' }),
];
/** Carros do tráfego: a rua brasileira dos anos 80 e 90, do catálogo em rio-80-90. A ordem é guardada nas fitas do álbum: novos entram no fim. */
export const TRAFEGO: Ficha[] = [
  V({ id: 't_gol', nome: 'Gol', forma: 'hatch', classe: 'manobra', comp: 3.85, larg: 1.72, alt: 1.38, roda: 0.31, eixo: 1.2, massa: 950, cores: [0x9c2027, 0xeceae2, 0xaeb4b8, 0x2b4a78, 0x4a4d50], frase: '', como: '' }),
  V({ id: 't_chevette', nome: 'Chevette', forma: 'sedan', classe: 'velocidade', comp: 4.19, larg: 1.7, alt: 1.37, roda: 0.31, eixo: 1.24, massa: 960, cores: [0xe8dcc0, 0x7d4a28, 0xc2571f, 0x5d7a4e, 0xf0eee6], frase: '', como: '' }),
  V({ id: 't_kombi', nome: 'Kombi', forma: 'van', classe: 'agressao', comp: 4.5, larg: 1.84, alt: 1.97, roda: 0.335, eixo: 1.2, massa: 1500, cores: [0xe6e6db, 0x4f86a8, 0x7fa08a, 0xd98a3d, 0xc9b48c], frase: '', como: '' }),
  V({ id: 't_onibus', nome: 'Ônibus', forma: 'onibus', classe: 'agressao', comp: 11, larg: 2.55, alt: 3.1, roda: 0.52, eixo: 3.2, massa: 11000, pele: { faixa: 0xf2eee0, saia: 0x3b4046, alto: 0xeeeae0 }, cores: [0x2f6fa8, 0xd9822b, 0x3f8a4a], frase: '', como: '' }),
  V({ id: 't_caminhao', nome: 'Caminhão', forma: 'caminhao', classe: 'agressao', comp: 8.6, larg: 2.5, alt: 3.2, roda: 0.52, eixo: 2.7, massa: 9000, cores: [0xd9dde1, 0xe07a5f, 0x81b29a], frase: '', como: '' }),
  V({ id: 't_tanque', nome: 'Caminhão-tanque', forma: 'tanque', classe: 'agressao', comp: 9.2, larg: 2.5, alt: 3.0, roda: 0.52, eixo: 2.9, massa: 10000, cores: [0xffd166], frase: '', como: '' }),
  V({ id: 't_uno', nome: 'Uno', forma: 'hatch', classe: 'manobra', comp: 3.64, larg: 1.68, alt: 1.45, roda: 0.3, eixo: 1.19, massa: 880, cores: [0x1f4f94, 0xb3262b, 0xf0eee6, 0x8d9296, 0x2f6b4a], frase: '', como: '' }),
  V({ id: 't_opala', aros: 'raiada', nome: 'Opala', forma: 'sedan', classe: 'velocidade', comp: 4.84, larg: 1.88, alt: 1.4, roda: 0.34, eixo: 1.335, massa: 1300, cores: [0x54202c, 0x1d1f22, 0xb9b2a0, 0x24344f, 0x8a8f93], frase: '', como: '' }),
  V({ id: 't_santana', aros: 'calota', nome: 'Santana', forma: 'sedan', classe: 'velocidade', comp: 4.57, larg: 1.82, alt: 1.42, roda: 0.325, eixo: 1.275, massa: 1150, cores: [0x9ba1a6, 0x26375a, 0xeceae2, 0x5b1f28, 0x2e3a35], frase: '', como: '' }),
  V({ id: 't_taxi', aros: 'calota', nome: 'Táxi', forma: 'sedan', classe: 'velocidade', comp: 4.57, larg: 1.82, alt: 1.42, roda: 0.325, eixo: 1.275, massa: 1150, cores: [0xf5c400], frase: '', como: '' }),
  V({ id: 't_147', nome: 'Fiat 147', forma: 'hatch', classe: 'manobra', comp: 3.63, larg: 1.68, alt: 1.39, roda: 0.285, eixo: 1.13, massa: 800, cores: [0xd9a52d, 0xf0ead8, 0x9b2d26, 0x566c3e, 0x3b698a], frase: '', como: '' }),
  V({ id: 't_passat', nome: 'Passat', forma: 'sedan', classe: 'velocidade', comp: 4.28, larg: 1.74, alt: 1.36, roda: 0.31, eixo: 1.24, massa: 950, cores: [0x285668, 0x9c2424, 0xd9cfb8, 0xa8acad, 0x3a4349], frase: '', como: '' }),
  V({ id: 't_brasilia', nome: 'Brasília', forma: 'hatch', classe: 'manobra', comp: 4.04, larg: 1.74, alt: 1.44, roda: 0.305, eixo: 1.2, massa: 890, cores: [0xd87029, 0xebe5d5, 0x356982, 0x7b9646, 0xb8382c], frase: '', como: '' }),
  V({ id: 't_corcel', nome: 'Corcel II', forma: 'cupe', classe: 'velocidade', comp: 4.47, larg: 1.8, alt: 1.35, roda: 0.31, eixo: 1.22, massa: 980, cores: [0x674337, 0xd7c7a5, 0x2f4d63, 0x872926, 0xa6a9a8], frase: '', como: '' }),
  V({ id: 't_belina', nome: 'Belina II', forma: 'sedan', classe: 'velocidade', comp: 4.52, larg: 1.8, alt: 1.35, roda: 0.31, eixo: 1.22, massa: 1060, cores: [0xc8b391, 0x674337, 0x324b5c, 0x8b2c2a, 0xaeb2b5], frase: '', como: '' }),
  V({ id: 't_monza', aros: 'calota', nome: 'Monza', forma: 'sedan', classe: 'velocidade', comp: 4.37, larg: 1.8, alt: 1.36, roda: 0.315, eixo: 1.29, massa: 1080, cores: [0x273c59, 0x7d232b, 0xaeb4b8, 0xd6cfc0, 0x2c3034], frase: '', como: '' }),
  V({ id: 't_escort', aros: 'calota', nome: 'Escort', forma: 'hatch', classe: 'manobra', comp: 4.02, larg: 1.78, alt: 1.33, roda: 0.305, eixo: 1.2, massa: 940, cores: [0xa8acad, 0x9b2429, 0x2a4a6e, 0xeae6dc, 0x4b5156], frase: '', como: '' }),
  V({ id: 't_voyage', aros: 'calota', nome: 'Voyage', forma: 'sedan', classe: 'velocidade', comp: 4.07, larg: 1.72, alt: 1.35, roda: 0.305, eixo: 1.18, massa: 940, cores: [0x555e62, 0xeceae2, 0x8c2329, 0x2e4a70, 0xb8b2a2], frase: '', como: '' }),
  V({ id: 't_parati', aros: 'calota', nome: 'Parati', forma: 'sedan', classe: 'manobra', comp: 4.08, larg: 1.76, alt: 1.37, roda: 0.305, eixo: 1.18, massa: 970, cores: [0x2b534c, 0xeceae2, 0x8e242a, 0xa4aaae, 0x3b4856], frase: '', como: '' }),
  V({ id: 't_delrey', aros: 'raiada', nome: 'Del Rey', forma: 'sedan', classe: 'velocidade', comp: 4.5, larg: 1.8, alt: 1.35, roda: 0.31, eixo: 1.22, massa: 1120, cores: [0x50545d, 0x6b222c, 0xc7bea9, 0x26384d, 0xa4a9ad], frase: '', como: '' }),
  V({ id: 't_kadett', aros: 'calota', nome: 'Kadett', forma: 'hatch', classe: 'velocidade', comp: 4.0, larg: 1.8, alt: 1.39, roda: 0.31, eixo: 1.26, massa: 1020, cores: [0xa52d35, 0xeceae2, 0x2b4b6f, 0x9aa0a6, 0x2d3238], frase: '', como: '' }),
  V({ id: 't_mille', nome: 'Uno Mille', forma: 'hatch', classe: 'manobra', comp: 3.64, larg: 1.68, alt: 1.45, roda: 0.3, eixo: 1.18, massa: 830, cores: [0xefefe6, 0xa8242b, 0x245088, 0x8f9498, 0x2f6848], frase: '', como: '' }),
  V({ id: 't_gol2', aros: 'calota', nome: 'Gol G2', forma: 'hatch', classe: 'manobra', comp: 3.81, larg: 1.78, alt: 1.41, roda: 0.305, eixo: 1.23, massa: 960, cores: [0x235f80, 0xefefe6, 0xa8242a, 0x9ba2a8, 0x2f664b], frase: '', como: '' }),
  V({ id: 't_palio', aros: 'calota', nome: 'Palio', forma: 'hatch', classe: 'manobra', comp: 3.74, larg: 1.74, alt: 1.45, roda: 0.305, eixo: 1.18, massa: 950, cores: [0x236555, 0xa8242a, 0xefefe6, 0x99a0a6, 0x2c4b75], frase: '', como: '' }),
  V({ id: 't_corsa', aros: 'calota', nome: 'Corsa', forma: 'hatch', classe: 'manobra', comp: 3.73, larg: 1.74, alt: 1.39, roda: 0.3, eixo: 1.22, massa: 920, cores: [0x237c86, 0xefefe6, 0xa8242a, 0x9ba2a8, 0x35435e], frase: '', como: '' }),
  V({ id: 't_vectra', aros: 'calota', nome: 'Vectra', forma: 'sedan', classe: 'velocidade', comp: 4.45, larg: 1.84, alt: 1.42, roda: 0.32, eixo: 1.32, massa: 1240, cores: [0xa0aeb5, 0x273b56, 0x6b222c, 0x2c3035, 0xeae8e0], frase: '', como: '' }),
  V({ id: 't_fiesta', aros: 'calota', nome: 'Fiesta', forma: 'hatch', classe: 'manobra', comp: 3.83, larg: 1.76, alt: 1.38, roda: 0.305, eixo: 1.22, massa: 960, cores: [0x50395e, 0xefefe6, 0xa42830, 0x9aa0a6, 0x275472], frase: '', como: '' }),
  V({ id: 't_ka', aros: 'calota', nome: 'Ford Ka', forma: 'hatch', classe: 'manobra', comp: 3.62, larg: 1.76, alt: 1.37, roda: 0.295, eixo: 1.22, massa: 890, cores: [0xe3ad25, 0xa8242a, 0xefefe6, 0x2a6c7a, 0x9ba2a8], frase: '', como: '' }),
  V({ id: 't_weekend', aros: 'calota', nome: 'Palio Weekend', forma: 'sedan', classe: 'manobra', comp: 4.13, larg: 1.74, alt: 1.51, roda: 0.305, eixo: 1.21, massa: 1080, cores: [0x792838, 0x236555, 0x9ba2a8, 0xefefe6, 0x29466a], frase: '', como: '' }),
  // O Fusca da rua tem o mesmo corpo da Fubica do jogador, nas cores de fábrica da época.
  V({ id: 't_fusca', modelo: 'fubica', nome: 'Fusca', forma: 'fusca', classe: 'velocidade', comp: 4.1, larg: 1.74, alt: 1.52, roda: 0.35, eixo: 1.24, massa: 820, cores: [0xe9e3cf, 0x8fb0bd, 0xb8322a, 0xd9b36a, 0x3f5f8a], frase: '', como: '' }),
  // Segunda leva dos anos 80 e 90: peruas, sedãs grandes, picapes, furgão e serviço.
  V({ id: 't_caravan', nome: 'Caravan', forma: 'sedan', classe: 'velocidade', comp: 4.82, larg: 1.88, alt: 1.41, roda: 0.34, eixo: 1.335, massa: 1340, aros: 'raiada', cores: [0x8a8f93, 0x54202c, 0xd8cfb8, 0x24344f, 0x4a3426], frase: '', como: '' }),
  V({ id: 't_quantum', nome: 'Quantum', forma: 'sedan', classe: 'velocidade', comp: 4.6, larg: 1.82, alt: 1.45, roda: 0.325, eixo: 1.275, massa: 1200, aros: 'calota', cores: [0xeceae2, 0x5b1f28, 0x9ba1a6, 0x26375a, 0x2e3a35], frase: '', como: '' }),
  V({ id: 't_verona', nome: 'Verona', forma: 'sedan', classe: 'velocidade', comp: 4.2, larg: 1.78, alt: 1.34, roda: 0.305, eixo: 1.2, massa: 980, aros: 'calota', cores: [0x8c98a4, 0x7d232b, 0xeceae2, 0x2a3f63, 0x3a3f44], frase: '', como: '' }),
  V({ id: 't_tempra', nome: 'Tempra', forma: 'sedan', classe: 'velocidade', comp: 4.35, larg: 1.84, alt: 1.44, roda: 0.315, eixo: 1.27, massa: 1200, aros: 'raiada', cores: [0x26303c, 0x7a1f2a, 0xa3a9ae, 0x2d4a3f, 0xe8e6de], frase: '', como: '' }),
  V({ id: 't_tipo', nome: 'Tipo', forma: 'hatch', classe: 'manobra', comp: 3.96, larg: 1.84, alt: 1.45, roda: 0.305, eixo: 1.27, massa: 1050, aros: 'calota', cores: [0xb0242c, 0xe8e6de, 0x2a4470, 0x8d9499, 0x2c3036], frase: '', como: '' }),
  V({ id: 't_omega', nome: 'Omega', forma: 'sedan', classe: 'velocidade', comp: 4.74, larg: 1.9, alt: 1.42, roda: 0.33, eixo: 1.37, massa: 1400, aros: 'raiada', cores: [0x1f2a3d, 0x9aa1a7, 0x5a1c26, 0x26392f, 0x17191c], frase: '', como: '' }),
  V({ id: 't_maverick', nome: 'Maverick', forma: 'cupe', classe: 'velocidade', comp: 4.58, larg: 1.9, alt: 1.35, roda: 0.33, eixo: 1.31, massa: 1350, cores: [0xd6a21e, 0xb3341f, 0xe9e3d0, 0x2f5a3a, 0x7a4a24], frase: '', como: '' }),
  V({ id: 't_landau', nome: 'Landau', forma: 'sedan', classe: 'agressao', comp: 5.36, larg: 2.08, alt: 1.43, roda: 0.35, eixo: 1.52, massa: 1700, cores: [0x8d9296, 0x1c1e22, 0x4d1d24, 0xb7ad94, 0x27384f], frase: '', como: '' }),
  V({ id: 't_saveiro', nome: 'Saveiro', forma: 'picape', classe: 'manobra', comp: 4.24, larg: 1.74, alt: 1.42, roda: 0.31, eixo: 1.29, massa: 960, cores: [0xeceae2, 0x9c2027, 0x2b4a78, 0xaeb4b8, 0x3a4046], frase: '', como: '' }),
  V({ id: 't_pampa', nome: 'Pampa', forma: 'picape', classe: 'manobra', comp: 4.41, larg: 1.8, alt: 1.38, roda: 0.31, eixo: 1.29, massa: 1020, cores: [0xc8b391, 0x2f4d63, 0x872926, 0xeae6dc, 0x5c6a4a], frase: '', como: '' }),
  V({ id: 't_chevy', nome: 'Chevy 500', forma: 'picape', classe: 'manobra', comp: 4.18, larg: 1.72, alt: 1.35, roda: 0.31, eixo: 1.2, massa: 950, cores: [0xf0eee6, 0x7d232b, 0x3f6187, 0xb9b2a0, 0x2c3034], frase: '', como: '' }),
  V({ id: 't_fiorino', nome: 'Fiorino', forma: 'van', classe: 'agressao', comp: 4.1, larg: 1.7, alt: 1.84, roda: 0.3, eixo: 1.29, massa: 1080, cores: [0xf0eee6, 0xe6e2d4, 0xd9a52d, 0x9aa0a4], frase: '', como: '' }),
  V({ id: 't_d20', nome: 'D-20', forma: 'picape', classe: 'agressao', comp: 5.05, larg: 2.08, alt: 1.86, roda: 0.38, eixo: 1.6, massa: 2100, cores: [0x8a1f25, 0xe8e5da, 0x23405e, 0x8f979c, 0x2f4a38], frase: '', como: '' }),
  V({ id: 't_f1000', nome: 'F-1000', forma: 'picape', classe: 'agressao', comp: 5.02, larg: 2.08, alt: 1.88, roda: 0.38, eixo: 1.6, massa: 2200, cores: [0x2a4f7c, 0xc7b48c, 0x7d2420, 0xe8e5da, 0x25282c], frase: '', como: '' }),
  V({ id: 't_patrulha', modelo: 't_veraneio', nome: 'Veraneio da patrulha', forma: 'van', classe: 'agressao', comp: 5.15, larg: 2.08, alt: 1.88, roda: 0.38, eixo: 1.62, massa: 2100, cores: [0x15171b], frase: '', como: '' }),
  V({ id: 't_1113', nome: 'Caminhão bicudo', forma: 'caminhao', classe: 'agressao', comp: 8, larg: 2.4, alt: 2.72, roda: 0.5, eixo: 2.75, massa: 7500, cores: [0x2f6f9e, 0xc9702c, 0xd8c9a0, 0x3f7d55, 0xa32d28], pele: { op_madeira: 0x8a5a34, op_lona: 0x5d6b50, op_ferro: 0x33363b }, frase: '', como: '' }),
  // Outras pinturas dos mesmos modelos.
  V({ id: 't_bombeiros', modelo: 't_1113', nome: 'Bombeiros', forma: 'caminhao', classe: 'agressao', comp: 8, larg: 2.4, alt: 2.72, roda: 0.5, eixo: 2.75, massa: 9000, cores: [0xc4161c], pele: { op_corpo: 0xc4161c, op_prata: 0xc3c8cc, op_branco: 0xf2efe6, op_giro: 0xf03a2e, faixa: 0xf2efe6 }, frase: '', como: '' }),
  V({ id: 't_ambulancia', modelo: 't_caravan', nome: 'Ambulância', forma: 'sedan', classe: 'velocidade', comp: 4.82, larg: 1.88, alt: 1.41, roda: 0.34, eixo: 1.335, massa: 1450, cores: [0xf4f2ea], pele: { op_faixa: 0xd3222a, op_base: 0xd9dbdc, op_giro: 0xf03a2e }, frase: '', como: '' }),
  V({ id: 't_lotacao', modelo: 't_kombi', nome: 'Kombi de lotação', forma: 'van', classe: 'agressao', comp: 4.5, larg: 1.84, alt: 1.97, roda: 0.335, eixo: 1.2, massa: 1700, cores: [0xf0eee4, 0xe9dfc2], pele: { op_faixa: 0x1f4fa3, op_tabuleta: 0xf3efdf, op_letra: 0x1c2b5c }, frase: '', como: '' }),
  V({ id: 't_onibus2', modelo: 't_onibus', nome: 'Ônibus', forma: 'onibus', classe: 'agressao', comp: 11, larg: 2.55, alt: 3.1, roda: 0.52, eixo: 3.2, massa: 11000, cores: [0xf1eee2], pele: { faixa: 0xc62b2b, saia: 0xc62b2b, alto: 0xf1eee2 }, frase: '', como: '' }),
  V({ id: 't_onibus3', modelo: 't_onibus', nome: 'Ônibus', forma: 'onibus', classe: 'agressao', comp: 11, larg: 2.55, alt: 3.1, roda: 0.52, eixo: 3.2, massa: 11000, cores: [0xe8dcb8], pele: { faixa: 0x2b7a4b, saia: 0xe0952a, alto: 0x2b7a4b }, frase: '', como: '' }),
];
/** Quanto de cada um há na rua, de 100. */
export const FREQUENCIA: Record<string, number> = {
  t_fusca: 5.5, t_gol: 5.5, t_chevette: 3.5, t_uno: 3.5, t_kombi: 3, t_taxi: 6, t_santana: 2.5, t_opala: 2.5, t_onibus: 2, t_caminhao: 2.5, t_tanque: 1.5,
  t_147: 2, t_passat: 2.5, t_brasilia: 2.5, t_corcel: 1.5, t_belina: 1.5, t_monza: 3, t_escort: 2.5, t_voyage: 2, t_parati: 2, t_delrey: 1.5,
  t_kadett: 2, t_mille: 2, t_gol2: 2, t_palio: 2, t_corsa: 2, t_vectra: 1, t_fiesta: 1, t_ka: 0.5, t_weekend: 0.5,
  t_caravan: 1.5, t_quantum: 1, t_verona: 1.5, t_tempra: 1.5, t_tipo: 2, t_omega: 1, t_maverick: 0.5, t_landau: 0.5,
  t_saveiro: 2, t_pampa: 1.5, t_chevy: 1, t_fiorino: 2, t_d20: 1.5, t_f1000: 1, t_patrulha: 1, t_1113: 2,
  t_bombeiros: 0.5, t_ambulancia: 1, t_lotacao: 2, t_onibus2: 1.5, t_onibus3: 1.5,
};

export const TODOS: Ficha[] = [...CARROS, ...EXTRAS, ...TRAFEGO];
const POR_ID = new Map(TODOS.map((f, i) => [f.id, i]));
export const indice = (id: string) => {
  const i = POR_ID.get(id);
  if (i === undefined) throw new Error(`carro desconhecido: ${id}`);
  return i;
};
export const ficha = (id: string) => TODOS[indice(id)];
/** Prejuízo em reais ao destruir. */
export const valor = (f: Ficha) => Math.round((f.massa * 14 + (f.forma === 'onibus' ? 60000 : f.forma === 'tanque' ? 90000 : 6000)) / 500) * 500;
