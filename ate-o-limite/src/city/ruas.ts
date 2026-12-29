/**
 * Traçado da cidade: o Rio a oeste, Niterói a leste e a ponte no centro.
 * x cresce para leste, z cresce para o sul, y é a altura. Tudo em metros.
 * Daqui saem a malha, a colisão, as faixas do tráfego, a rota dos rivais e o minimapa.
 */
export type Tipo = 'expressa' | 'avenida' | 'rua' | 'ponte' | 'servico' | 'tunel' | 'serra';
export type Regiao = 'centro' | 'zonasul' | 'ponte' | 'niteroi' | 'morros';

/** Faixas por sentido e meia largura da pista. */
export const TIPOS: Record<Tipo, { faixas: number; meia: number; limite: number }> = {
  expressa: { faixas: 3, meia: 13, limite: 26 },
  avenida: { faixas: 2, meia: 9.5, limite: 19 },
  rua: { faixas: 1, meia: 6.5, limite: 14 },
  ponte: { faixas: 4, meia: 17, limite: 27 },
  servico: { faixas: 1, meia: 5, limite: 14 },
  tunel: { faixas: 2, meia: 9.5, limite: 24 },
  serra: { faixas: 1, meia: 7, limite: 17 },
};

export interface No { x: number; z: number; y: number; r: Regiao }
export interface Trecho { a: string; b: string; tipo: Tipo; nome: string; via: number[][] }

export const NOS: Record<string, No> = {};
export const TRECHOS: Trecho[] = [];

const no = (id: string, r: Regiao, x: number, z: number, y = 4) => { NOS[id] = { x, z, y, r }; };
/** via: pontos intermediários [x, z] ou [x, z, y] */
const rua = (tipo: Tipo, nome: string, a: string, b: string, ...via: number[][]) => { TRECHOS.push({ a, b, tipo, nome, via }); };

// ---------------------------------------------------------------- Centro do Rio
const CX = [-1860, -1650, -1450, -1250, -1060, -870];
const CZ = [-720, -520, -310, -100, 110];
const CN = ['caju', 'gamboa', 'uruguaiana', 'vargas', 'lapa'];
CZ.forEach((z, j) => CX.forEach((x, i) => {
  // A malha é torcida de leve para não parecer papel quadriculado; a Presidente Vargas segue reta até a ponte.
  const t = j === 3 ? 0 : 1;
  no(CN[j] + i, 'centro', x + (i === 5 ? 0 : t * 22 * Math.sin(j * 1.9 + i)), z + t * 20 * Math.sin(i * 1.4 + j * 0.7));
}));
const NOMES_H = ['Avenida Rodrigues Alves', 'Rua da Gamboa', 'Rua da Alfândega', 'Avenida Presidente Vargas', 'Rua do Riachuelo'];
const NOMES_V = ['Rua Francisco Bicalho', 'Rua de Santana', 'Rua Tiradentes', 'Avenida Rio Branco', 'Rua Primeiro de Março', 'Praça Mauá'];
CZ.forEach((_, j) => {
  for (let i = 0; i < 5; i++) rua(j === 3 ? 'expressa' : j === 0 ? 'avenida' : 'rua', NOMES_H[j], CN[j] + i, CN[j] + (i + 1));
});
CX.forEach((_, i) => {
  for (let j = 0; j < 4; j++) rua(i === 3 || i === 5 || i === 0 ? 'avenida' : 'rua', NOMES_V[i], CN[j] + i, CN[j + 1] + i);
});

// ---------------------------------------------------------------- Ponte
no('ponteO', 'ponte', -640, -108, 8);
no('mocangue', 'ponte', 250, -190, 26);
no('pedagio', 'ponte', 690, -115, 9);
no('ilha', 'ponte', 300, -420, 4);
rua('expressa', 'Acesso do Caju', 'vargas5', 'ponteO', [-760, -101, 5]);
rua('ponte', 'Ponte Rio–Niterói', 'ponteO', 'mocangue', [-430, -150, 13], [-230, -180, 25], [-90, -190, 36], [0, -192, 39], [90, -192, 36]);
rua('ponte', 'Ponte Rio–Niterói', 'mocangue', 'pedagio', [420, -175, 16], [560, -140, 11]);
rua('servico', 'Alça de Mocanguê', 'mocangue', 'ilha', [345, -255, 20], [390, -335, 12], [360, -405, 6]);

// ---------------------------------------------------------------- Zona Sul
no('flamengo', 'zonasul', -850, 420);
no('laranjeiras', 'zonasul', -1240, 430);
no('botafogo', 'zonasul', -1050, 690);
no('urca', 'zonasul', -860, 800);
no('copa', 'zonasul', -1190, 990);
no('leme', 'zonasul', -960, 1060);
no('arpoador', 'zonasul', -1160, 1290);
no('ipanema', 'zonasul', -1420, 1340);
no('leblon', 'zonasul', -1720, 1310);
no('lagoaL', 'zonasul', -1440, 1080);
no('lagoaN', 'zonasul', -1560, 760);
no('jardim', 'zonasul', -1800, 930);
no('cosme', 'zonasul', -1700, 480);
rua('expressa', 'Aterro do Flamengo', 'lapa5', 'flamengo', [-830, 260]);
rua('expressa', 'Aterro do Flamengo', 'flamengo', 'botafogo', [-900, 540], [-990, 610]);
rua('avenida', 'Enseada de Botafogo', 'botafogo', 'urca', [-1010, 790], [-930, 820]);
rua('avenida', 'Rua das Laranjeiras', 'flamengo', 'laranjeiras', [-1040, 410]);
rua('avenida', 'Rua Farani', 'laranjeiras', 'botafogo', [-1170, 570]);
rua('avenida', 'Rua do Catete', 'lapa3', 'laranjeiras', [-1255, 270]);
rua('rua', 'Rua Alice', 'laranjeiras', 'cosme', [-1480, 400]);
rua('rua', 'Rua do Bispo', 'lapa0', 'cosme', [-1830, 300]);
rua('avenida', 'Rua Humaitá', 'botafogo', 'lagoaN', [-1220, 730], [-1400, 720]);
rua('rua', 'Cosme Velho', 'cosme', 'lagoaN', [-1660, 620]);
rua('tunel', 'Túnel Novo', 'botafogo', 'copa', [-1118, 838]);
rua('avenida', 'Avenida Princesa Isabel', 'copa', 'leme', [-1070, 1000]);
rua('avenida', 'Avenida Atlântica', 'leme', 'arpoador', [-990, 1150], [-1070, 1240]);
rua('rua', 'Rua Barata Ribeiro', 'copa', 'arpoador', [-1230, 1130]);
rua('avenida', 'Avenida Vieira Souto', 'arpoador', 'ipanema', [-1290, 1340]);
rua('avenida', 'Avenida Delfim Moreira', 'ipanema', 'leblon', [-1570, 1360]);
rua('rua', 'Corte do Cantagalo', 'copa', 'lagoaL', [-1310, 1010]);
rua('rua', 'Rua Joana Angélica', 'lagoaL', 'ipanema');
rua('avenida', 'Avenida Epitácio Pessoa', 'lagoaL', 'lagoaN', [-1400, 930], [-1440, 810]);
rua('avenida', 'Jardim Botânico', 'lagoaN', 'jardim', [-1710, 810]);
rua('avenida', 'Avenida Borges de Medeiros', 'jardim', 'leblon', [-1820, 1130]);
rua('rua', 'Rua do Humaitá', 'lagoaL', 'leblon', [-1590, 1150]);

// ---------------------------------------------------------------- Niterói
const NX = [880, 1090, 1310, 1540, 1780];
const NZ = [-560, -330, -110, 110, 310];
const NN = ['barreto', 'contorno', 'barcas', 'inga', 'icarai'];
NZ.forEach((z, j) => NX.forEach((x, i) => {
  const t = j === 2 ? 0.4 : 1;
  no(NN[j] + i, 'niteroi', x + t * 24 * Math.sin(j * 2.3 + i * 1.1), z + t * 20 * Math.sin(i * 1.7 + j));
}));
const NIT_H = ['Rua do Barreto', 'Avenida do Contorno', 'Alameda São Boaventura', 'Rua Marquês do Paraná', 'Rua Gavião Peixoto'];
const NIT_V = ['Avenida Visconde do Rio Branco', 'Rua da Conceição', 'Avenida Amaral Peixoto', 'Rua Noronha Torrezão', 'Avenida Desembargador Lima Castro'];
NZ.forEach((_, j) => {
  for (let i = 0; i < 4; i++) rua(j === 2 ? 'expressa' : j === 1 ? 'avenida' : 'rua', NIT_H[j], NN[j] + i, NN[j] + (i + 1));
});
NX.forEach((_, i) => {
  for (let j = 0; j < 4; j++) rua(i === 0 || i === 2 ? 'avenida' : 'rua', NIT_V[i], NN[j] + i, NN[j + 1] + i);
});
rua('expressa', 'Praça do Pedágio', 'pedagio', 'barcas0', [790, -108, 5]);
no('praia', 'niteroi', 1010, 520);
no('campo', 'niteroi', 1310, 540);
rua('avenida', 'Praia de Icaraí', 'icarai0', 'praia', [890, 420], [930, 490]);
rua('avenida', 'Praia de Icaraí', 'praia', 'campo', [1160, 575]);
rua('avenida', 'Avenida Roberto Silveira', 'icarai2', 'campo', [1320, 420]);
rua('rua', 'Rua Miguel de Frias', 'icarai1', 'praia', [1070, 420]);

// ---------------------------------------------------------------- Morros e praias de Niterói
no('saofrancisco', 'morros', 1400, 730);
no('charitas', 'morros', 1260, 960);
no('mirante', 'morros', 1680, 860, 100);
no('sela', 'morros', 1820, 1090, 74);
no('itacoatiara', 'morros', 1700, 1360);
no('itaipu', 'morros', 1400, 1290);
no('pendotiba', 'morros', 1800, 590, 26);
rua('avenida', 'Estrada Fróes', 'campo', 'saofrancisco', [1380, 620]);
rua('avenida', 'Avenida Quintino Bocaiúva', 'saofrancisco', 'charitas', [1330, 830]);
rua('avenida', 'Orla de Charitas', 'charitas', 'itaipu', [1240, 1090], [1300, 1210]);
rua('serra', 'Subida do Parque da Cidade', 'saofrancisco', 'mirante', [1490, 760, 14], [1560, 700, 30], [1620, 760, 50], [1560, 830, 70], [1590, 910, 84], [1650, 910, 94]);
rua('serra', 'Descida do Parque da Cidade', 'mirante', 'sela', [1740, 860, 98], [1800, 930, 90], [1770, 1010, 81]);
rua('serra', 'Serra da Tiririca', 'sela', 'itacoatiara', [1850, 1160, 58], [1790, 1210, 42], [1840, 1290, 22], [1780, 1350, 8]);
rua('avenida', 'Praia de Itacoatiara', 'itacoatiara', 'itaipu', [1550, 1370]);
rua('serra', 'Estrada de Pendotiba', 'icarai4', 'pendotiba', [1830, 450, 13]);
rua('serra', 'Estrada da Pedreira', 'pendotiba', 'mirante', [1850, 680, 48], [1760, 740, 78], [1750, 812, 97]);
rua('rua', 'Largo da Batalha', 'pendotiba', 'campo', [1620, 560, 13], [1450, 520]);

// Túnel sob a baía: fecha o grande circuito com a ponte.
no('bocaRio', 'zonasul', -720, 800, 4);
no('bocaNit', 'morros', 1120, 960, 4);
rua('avenida', 'Avenida Portugal', 'urca', 'bocaRio');
rua('tunel', 'Túnel da Baía', 'bocaRio', 'bocaNit', [-640, 800, -6], [-520, 800, -20], [-200, 830, -26], [200, 870, -26], [700, 930, -26], [950, 955, -18], [1050, 960, -5]);
rua('avenida', 'Avenida do Túnel', 'bocaNit', 'charitas');

/** Contorno das duas terras e da ilha, no sentido horário visto de cima. */
export const TERRAS: number[][][] = [
  [[-2300, -1000], [-820, -900], [-790, -600], [-740, -300], [-700, -60], [-760, 90], [-770, 280], [-790, 440], [-850, 560], [-960, 660],
    [-985, 740], [-900, 770], [-700, 740], [-500, 730], [-480, 870], [-700, 900], [-860, 930], [-880, 1020], [-900, 1120], [-980, 1240], [-1090, 1360],
    [-1280, 1405], [-1560, 1425], [-1800, 1390], [-2300, 1420]],
  [[2300, -950], [1000, -860], [800, -700], [790, -420], [740, -260], [740, 60], [790, 280], [830, 420], [900, 560], [1010, 590], [1160, 640], [1290, 640],
    [1310, 740], [1240, 850], [1160, 880], [960, 890], [900, 960], [980, 1030], [1150, 1040], [1190, 1130], [1250, 1290], [1380, 1390], [1560, 1440], [1760, 1460], [2300, 1450]],
  [[220, -500], [420, -500], [440, -380], [400, -310], [230, -330]],
];
/** Lagoa Rodrigo de Freitas: água dentro da terra. */
export const LAGOA: number[][] = [[-1540, 840], [-1480, 870], [-1465, 960], [-1500, 1040], [-1600, 1090], [-1730, 1060], [-1760, 980], [-1690, 880]];

/** Morros: x, z, raio, altura, dureza (maior = paredão). */
export const MORROS: number[][] = [
  [-1125, 845, 105, 62, 1.6], [-590, 640, 0, 0, 1], [-1330, 880, 95, 90, 1.5], [-1680, 660, 0, 0, 1], [-1960, 660, 170, 190, 1.2], [-1960, 1180, 130, 130, 1.4],
  [-1440, 560, 90, 80, 1.2], [-1540, 230, 70, 46, 1.2], [-1010, 260, 50, 26, 1.2], [-610, 800, 95, 118, 2.2], [-1330, 1200, 48, 40, 1.3],
  [1670, 850, 240, 104, 1.1], [1900, 1000, 210, 120, 1.2], [1930, 1260, 150, 96, 1.3], [1560, 1130, 140, 84, 1.2], [1960, 700, 180, 80, 1.1], [1660, 440, 70, 44, 1.2],
  [1170, 215, 0, 0, 1], [1060, 965, 95, 56, 1.8], [2050, 200, 160, 80, 1.1], [1990, -300, 150, 60, 1.1], [-2070, -300, 140, 60, 1.1], [-2060, 250, 150, 90, 1.1],
];
