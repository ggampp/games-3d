/** Fichas dos carros. A mesma ficha gera a forma (malha com peças), o jeito de dirigir e o som. */
export type Classe = 'velocidade' | 'agressao' | 'manobra';
export type Forma = 'cupe' | 'sedan' | 'hatch' | 'picape' | 'van' | 'onibus' | 'caminhao' | 'tanque' | 'fusca' | 'buggy' | 'moto';

export interface Ficha {
  id: string; nome: string; forma: Forma; classe: Classe;
  comp: number; larg: number; alt: number; roda: number; eixo: number;
  massa: number; vmax: number; vturbo: number; acel: number; curva: number; deriva: number; forca: number;
  cores: number[]; frase: string; como: string;
}

const base = { comp: 4.4, larg: 1.95, alt: 1.35, roda: 0.36, eixo: 1.35, massa: 1300, vmax: 58, vturbo: 86, acel: 20, curva: 1, deriva: 1, forca: 1 };
const V = (f: Partial<Ficha> & Pick<Ficha, 'id' | 'nome' | 'forma' | 'classe' | 'cores' | 'frase' | 'como'>): Ficha => ({ ...base, ...f });

/** Carros do jogador: 4 de cada tipo. */
export const CARROS: Ficha[] = [
  V({ id: 'fubica', nome: 'Fubica', forma: 'fusca', classe: 'velocidade', comp: 4.1, larg: 1.85, alt: 1.5, vmax: 56, vturbo: 82, acel: 19, cores: [0xf2b632, 0x2f8f9d, 0xe4572e], frase: 'Velha de guerra, mas não nega fogo.', como: 'inicio' }),
  V({ id: 'relampago', nome: 'Relâmpago', forma: 'cupe', classe: 'velocidade', vmax: 60, vturbo: 88, acel: 21, cores: [0xe8332a, 0x1f6feb, 0xf5f5f0], frase: 'Chega antes do barulho.', como: 'rua' }),
  V({ id: 'garoa', nome: 'Garoa', forma: 'cupe', classe: 'velocidade', alt: 1.22, vmax: 62, vturbo: 91, acel: 22, curva: 1.05, cores: [0x8fa3ad, 0x5b2a86, 0x111418], frase: 'Fina, fria e constante.', como: 'rival' }),
  V({ id: 'cometa', nome: 'Cometa', forma: 'cupe', classe: 'velocidade', comp: 4.6, larg: 2.02, alt: 1.14, vmax: 65, vturbo: 96, acel: 24, curva: 1.05, massa: 1200, cores: [0x12c2a9, 0xff7a00, 0xf5f5f0], frase: 'Passa uma vez na vida. Pisque e perca.', como: 'elite' }),
  V({ id: 'marreta', nome: 'Marreta', forma: 'sedan', classe: 'agressao', comp: 4.9, larg: 2.05, alt: 1.45, massa: 1900, vmax: 55, vturbo: 80, acel: 18, curva: 0.95, forca: 1.35, cores: [0x3a3f47, 0xb3202a, 0xe3c15b], frase: 'Pede licença com o para-choque.', como: 'inicio' }),
  V({ id: 'jamanta', nome: 'Jamanta', forma: 'picape', classe: 'agressao', comp: 5.4, larg: 2.15, alt: 1.85, roda: 0.46, eixo: 1.7, massa: 2600, vmax: 53, vturbo: 77, acel: 17, curva: 0.9, forca: 1.7, cores: [0x2e6b3f, 0xf08a24, 0x20242b], frase: 'Não freia. Empurra.', como: 'pista' }),
  V({ id: 'touro', nome: 'Touro', forma: 'cupe', classe: 'agressao', comp: 4.8, larg: 2.08, alt: 1.36, massa: 1950, vmax: 58, vturbo: 84, acel: 20, forca: 1.5, cores: [0x7d1020, 0x1b1b1f, 0xf2b632], frase: 'Vermelho por fora, bravo por dentro.', como: 'rival' }),
  V({ id: 'britadeira', nome: 'Britadeira', forma: 'van', classe: 'agressao', comp: 5.0, larg: 2.15, alt: 2.0, roda: 0.42, eixo: 1.55, massa: 3000, vmax: 55, vturbo: 80, acel: 18, curva: 0.9, forca: 1.95, cores: [0xffb000, 0x5d6970, 0x24304a], frase: 'Abre estrada onde não tem.', como: 'rival' }),
  V({ id: 'pipa', nome: 'Pipa', forma: 'hatch', classe: 'manobra', comp: 3.9, larg: 1.85, alt: 1.48, massa: 1050, vmax: 55, vturbo: 79, acel: 20, curva: 1.18, deriva: 1.25, cores: [0x31b7e8, 0xff4d8d, 0xf4e04d], frase: 'Solta no vento, presa por um fio.', como: 'rua' }),
  V({ id: 'moleque', nome: 'Moleque', forma: 'hatch', classe: 'manobra', comp: 3.7, larg: 1.82, alt: 1.45, massa: 980, vmax: 56, vturbo: 80, acel: 21, curva: 1.22, deriva: 1.3, cores: [0x7ac943, 0xff5a36, 0x2b2d42], frase: 'Faz arte e sai correndo.', como: 'rival' }),
  V({ id: 'capoeira', nome: 'Capoeira', forma: 'buggy', classe: 'manobra', comp: 3.8, larg: 2.0, alt: 1.5, roda: 0.46, massa: 900, vmax: 56, vturbo: 80, acel: 22, curva: 1.2, deriva: 1.4, cores: [0xf5f5f0, 0xe8332a, 0x2f8f9d], frase: 'Roda, gira e cai em pé.', como: 'rival' }),
  V({ id: 'bodoque', nome: 'Bodoque', forma: 'cupe', classe: 'manobra', comp: 4.1, larg: 1.92, alt: 1.25, massa: 1100, vmax: 60, vturbo: 87, acel: 23, curva: 1.2, deriva: 1.3, cores: [0xb14aed, 0x20c997, 0xffd43b], frase: 'Estica, mira e solta.', como: 'rival' }),
];
/** Prêmios fora da conta dos 12. */
export const EXTRAS: Ficha[] = [
  V({ id: 'limite', nome: 'Até o Limite', forma: 'cupe', classe: 'velocidade', comp: 4.6, larg: 2.05, alt: 1.12, vmax: 67, vturbo: 100, acel: 26, curva: 1.12, forca: 1.4, deriva: 1.2, cores: [0xffc400, 0xffffff, 0x111111], frase: 'Para quem fez as 120 estrelas.', como: 'final' }),
  V({ id: 'cinquentinha', nome: 'Cinquentinha', forma: 'moto', classe: 'manobra', comp: 2.2, larg: 0.8, alt: 1.5, roda: 0.33, eixo: 0.72, massa: 420, vmax: 58, vturbo: 82, acel: 25, curva: 1.3, deriva: 1.1, forca: 0.5, cores: [0xe8332a, 0x1f6feb, 0xf2b632], frase: 'Cabe em qualquer lugar. Menos embaixo de ônibus.', como: 'moto' }),
  V({ id: 'trovoada', nome: 'Trovoada', forma: 'moto', classe: 'velocidade', comp: 2.35, larg: 0.85, alt: 1.45, roda: 0.35, eixo: 0.78, massa: 480, vmax: 66, vturbo: 98, acel: 30, curva: 1.2, deriva: 0.9, forca: 0.5, cores: [0x111418, 0x12c2a9, 0xff7a00], frase: 'O barulho avisa. A curva não.', como: 'moto' }),
];
/** Carros do tráfego. */
export const TRAFEGO: Ficha[] = [
  V({ id: 't_hatch', nome: 'Hatch', forma: 'hatch', classe: 'manobra', comp: 3.8, larg: 1.8, alt: 1.5, massa: 1050, cores: [0xd9dde1, 0xc9d6c3, 0xe0cfc0, 0xb8c7d6, 0xf0ead6], frase: '', como: '' }),
  V({ id: 't_sedan', nome: 'Sedã', forma: 'sedan', classe: 'velocidade', comp: 4.6, larg: 1.88, alt: 1.45, massa: 1350, cores: [0xe9e9e4, 0xc4c9ce, 0xd8c7ae, 0xb9cbbf, 0xf5e6a8], frase: '', como: '' }),
  V({ id: 't_van', nome: 'Van', forma: 'van', classe: 'agressao', comp: 5.0, larg: 2.0, alt: 2.15, massa: 2100, cores: [0xf2f2ee, 0xcfd8dc, 0xf6d7a7], frase: '', como: '' }),
  V({ id: 't_onibus', nome: 'Ônibus', forma: 'onibus', classe: 'agressao', comp: 11, larg: 2.55, alt: 3.1, roda: 0.52, eixo: 3.2, massa: 11000, cores: [0x4aa3df, 0xf4a261, 0x8ac926], frase: '', como: '' }),
  V({ id: 't_caminhao', nome: 'Caminhão', forma: 'caminhao', classe: 'agressao', comp: 8.6, larg: 2.5, alt: 3.2, roda: 0.52, eixo: 2.7, massa: 9000, cores: [0xd9dde1, 0xe07a5f, 0x81b29a], frase: '', como: '' }),
  V({ id: 't_tanque', nome: 'Caminhão-tanque', forma: 'tanque', classe: 'agressao', comp: 9.2, larg: 2.5, alt: 3.0, roda: 0.52, eixo: 2.9, massa: 10000, cores: [0xffd166], frase: '', como: '' }),
];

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
