import { EXTRAS } from '../drive/carros.ts';

export type TipoMissao = 'corrida' | 'furia' | 'alvo' | 'manobras' | 'chamas' | 'cruzamento' | 'eliminacao' | 'ataque' | 'volta';
export interface Missao {
  n: number; nome: string; tipo: TipoMissao; lugar: string; dica: string;
  /** Cruzamento do semáforo. */
  no: string;
  /** Pontos de passagem; o último é a chegada (ou o cruzamento-alvo). */
  pontos: string[];
  /** Metas de 1, 2 e 3 estrelas: posição, derrubadas, pontos, reais ou velocidade média (m/s) nas contra o relógio. */
  meta: [number, number, number];
  tempo?: number; rivais?: number; hab?: number; carro?: string; licenca: number;
  noite?: boolean; neblina?: boolean; so?: string[]; dens?: number; contramao?: boolean;
}

export const NOME_TIPO: Record<TipoMissao, string> = { corrida: 'Corrida', furia: 'Fúria na Pista', alvo: 'Alvo Marcado', manobras: 'Show de Manobras', chamas: 'Rota em Chamas', cruzamento: 'Cruzamento', eliminacao: 'Eliminação', ataque: 'Ataque ao Tráfego', volta: 'Volta Perfeita' };
export const OBJETIVO: Record<TipoMissao, string> = {
  corrida: 'Chegue entre os 3 primeiros, por qualquer caminho.', furia: 'Derrube rivais antes de o tempo acabar.', alvo: 'Chegue vivo. Todo mundo quer te derrubar.', manobras: 'Encadeie saltos, giros e derrapagens. Bater zera a sequência.',
  chamas: 'Entregue no tempo, com o carro do serviço.', cruzamento: 'Acelere para o cruzamento e cause o maior estrago possível.', eliminacao: 'A cada volta do relógio, o último sai.', ataque: 'Empurre o trânsito. Cada carro vale dinheiro.', volta: 'Uma volta, só você e o relógio.',
};
export const LICENCAS = [
  { nome: 'Novato', estrelas: 0 }, { nome: 'Rua', estrelas: 12 }, { nome: 'Pista', estrelas: 30 }, { nome: 'Elite', estrelas: 55 }, { nome: 'Limite', estrelas: 85 },
];

type D = Omit<Missao, 'n'>;
const L: D[] = [
  // Centro do Rio
  { nome: 'Sinal Verde', tipo: 'corrida', lugar: 'Praça Mauá', no: 'gamboa5', pontos: ['gamboa3', 'vargas1', 'caju1', 'caju4', 'uruguaiana4', 'vargas4'], meta: [3, 2, 1], rivais: 4, hab: -0.25, licenca: 0, dica: 'Contramão e finas enchem o turbo.' },
  { nome: 'Hora do Rush', tipo: 'furia', lugar: 'Avenida Presidente Vargas', no: 'vargas1', pontos: [], meta: [3, 5, 8], tempo: 90, rivais: 4, hab: 0.2, licenca: 0, dica: 'Feche o rival contra o muro.' },
  { nome: 'Boleto Vencido', tipo: 'alvo', lugar: 'Central do Brasil', no: 'uruguaiana0', pontos: ['vargas2', 'gamboa4', 'lapa4'], meta: [1, 2, 3], rivais: 3, hab: 0.3, licenca: 0, dica: 'Eles vêm de van preta e não aceitam Pix.' },
  { nome: 'Vaga Coberta', tipo: 'manobras', lugar: 'Edifício-garagem do Castelo', no: 'uruguaiana3', pontos: [], meta: [20000, 45000, 90000], tempo: 100, licenca: 0, dica: 'Suba a rampa do edifício-garagem e saia pelo telhado.' },
  { nome: 'Pizza Quente', tipo: 'chamas', lugar: 'Lapa', no: 'lapa2', pontos: ['caju0', 'caju3', 'gamboa4', 'vargas4'], meta: [27, 32, 37], carro: 'pipa', licenca: 0, dica: 'Pizza fria não tem gorjeta.' },
  { nome: 'Largo da Candelária', tipo: 'cruzamento', lugar: 'Candelária', no: 'uruguaiana1', pontos: ['uruguaiana4'], meta: [150000, 400000, 900000], dens: 1.5, licenca: 0, dica: 'Depois de bater, conduza o carro e aperte Explosão.' },
  { nome: 'Ponto Final', tipo: 'cruzamento', lugar: 'Praça Tiradentes', no: 'lapa0', pontos: ['lapa2'], meta: [900000, 1800000, 3000000], so: ['t_onibus', 't_onibus', 't_hatch'], licenca: 0, dica: 'Ônibus vale muito. Quatro linhas passam aqui.' },
  { nome: 'Rodízio', tipo: 'ataque', lugar: 'Rio Branco', no: 'caju3', pontos: [], meta: [300000, 600000, 1000000], tempo: 60, so: ['t_hatch', 't_sedan'], dens: 1.3, licenca: 0, dica: 'Pegue os carros por trás: eles voam, você segue.' },
  // Zona Sul
  { nome: 'Voo no Aterro', tipo: 'corrida', lugar: 'Aterro do Flamengo', no: 'lapa5', pontos: ['flamengo', 'botafogo', 'lagoaN', 'jardim', 'leblon', 'arpoador', 'leme'], meta: [3, 2, 1], rivais: 5, hab: 0.05, licenca: 1, dica: 'Cole atrás do rival: o vácuo puxa.' },
  { nome: 'Maré Cheia', tipo: 'corrida', lugar: 'Copacabana', no: 'copa', pontos: ['leme', 'arpoador', 'leblon', 'jardim', 'lagoaN', 'botafogo', 'flamengo', 'lapa5'], meta: [3, 2, 1], rivais: 5, hab: 0.1, licenca: 1, dica: 'A areia molhada também é caminho.' },
  { nome: 'Verão Sem Lei', tipo: 'furia', lugar: 'Avenida Atlântica', no: 'leme', pontos: [], meta: [4, 7, 11], tempo: 120, rivais: 5, hab: 0.35, licenca: 1, dica: 'Cada derrubada dá mais tempo.' },
  { nome: 'Paparazzi', tipo: 'alvo', lugar: 'Botafogo', no: 'botafogo', pontos: ['lagoaN', 'jardim', 'leblon', 'arpoador', 'leme'], meta: [1, 2, 3], rivais: 4, hab: 0.2, licenca: 1, dica: 'Rápidos e grudentos. Use o turbo nas retas.' },
  { nome: 'Calçadão Voador', tipo: 'manobras', lugar: 'Leme', no: 'arpoador', pontos: [], meta: [12000, 45000, 110000], tempo: 110, licenca: 1, dica: 'Girar no ar vale mais do que só voar.' },
  { nome: 'Mate Gelado', tipo: 'chamas', lugar: 'Ipanema', no: 'ipanema', pontos: ['lagoaL', 'lagoaN', 'botafogo', 'flamengo', 'lapa5'], meta: [27, 31, 36], carro: 'britadeira', licenca: 1, dica: 'O furgão é pesado: freie antes.' },
  { nome: 'Boca do Túnel', tipo: 'cruzamento', lugar: 'Túnel Novo', no: 'flamengo', pontos: ['botafogo'], meta: [600000, 1200000, 2200000], dens: 1.3, licenca: 1, dica: 'Feche a boca do túnel e espere.' },
  { nome: 'Volta da Enseada', tipo: 'volta', lugar: 'Enseada de Botafogo', no: 'laranjeiras', pontos: ['lapa3', 'lapa5', 'flamengo', 'botafogo', 'laranjeiras'], meta: [30, 36, 42], dens: 0.35, licenca: 1, dica: 'Derrape na curva, saia com turbo.' },
  // Niterói
  { nome: 'Doca 13', tipo: 'corrida', lugar: 'Estaleiros da Ponta da Areia', no: 'barreto1', pontos: ['barreto4', 'barcas4', 'barcas1', 'icarai1', 'praia', 'campo', 'icarai4'], meta: [3, 2, 1], rivais: 5, hab: -0.05, licenca: 2, dica: 'Atalho bom é o que o rival não viu.' },
  { nome: 'Estiva', tipo: 'furia', lugar: 'Avenida do Contorno', no: 'contorno1', pontos: [], meta: [5, 8, 12], tempo: 120, rivais: 5, hab: 0.45, licenca: 2, dica: 'Carros pesados: use o muro e o trânsito.' },
  { nome: 'Salto do Cargueiro', tipo: 'manobras', lugar: 'Doca seca', no: 'barreto0', pontos: [], meta: [40000, 90000, 160000], tempo: 120, licenca: 2, dica: 'Siga para os estaleiros e suba no navio.' },
  { nome: 'Dança dos Guindastes', tipo: 'manobras', lugar: 'Estaleiros', no: 'contorno0', pontos: [], meta: [50000, 110000, 190000], tempo: 120, dens: 1.2, licenca: 2, dica: 'Encadeie sem parar: o multiplicador só cresce.' },
  { nome: 'Última Barca', tipo: 'chamas', lugar: 'Estação das barcas', no: 'icarai3', pontos: ['barcas3', 'contorno3', 'barreto1', 'contorno0', 'barcas0'], meta: [28, 33, 38], carro: 'relampago', licenca: 2, dica: 'Ela sai com você ou sem você.' },
  { nome: 'Carga Viva', tipo: 'cruzamento', lugar: 'Praça Arariboia', no: 'barcas3', pontos: ['barcas1'], meta: [900000, 1700000, 2800000], so: ['t_caminhao', 't_sedan', 't_van'], licenca: 2, dica: 'Os caminhões estão cheios de galinhas de borracha.' },
  { nome: 'Pátio do Combustível', tipo: 'cruzamento', lugar: 'Barreto', no: 'barreto3', pontos: ['barreto1'], meta: [1500000, 3000000, 5000000], so: ['t_tanque', 't_hatch', 't_sedan'], licenca: 2, dica: 'Um tanque estoura o outro.' },
  { nome: 'Último da Orla', tipo: 'eliminacao', lugar: 'Icaraí', no: 'icarai2', pontos: ['icarai0', 'praia', 'campo', 'icarai2', 'icarai0', 'praia', 'campo', 'icarai2', 'icarai0', 'praia', 'campo', 'icarai2'], meta: [3, 2, 1], tempo: 22, rivais: 5, hab: -0.2, licenca: 2, dica: 'Não precisa ser o primeiro. Só não seja o último.' },
  // Morros e praias
  { nome: 'Subida do Mirante', tipo: 'corrida', lugar: 'São Francisco', no: 'charitas', pontos: ['saofrancisco', 'mirante', 'sela', 'itacoatiara', 'itaipu', 'charitas', 'saofrancisco'], meta: [3, 2, 1], rivais: 5, hab: -0.15, licenca: 3, dica: 'Freio de mão nas curvas fechadas.' },
  { nome: 'Descida Sem Freio', tipo: 'corrida', lugar: 'Parque da Cidade', no: 'mirante', pontos: ['saofrancisco', 'charitas', 'itaipu', 'itacoatiara', 'sela', 'mirante', 'pendotiba'], meta: [3, 2, 1], rivais: 4, hab: -0.35, licenca: 3, dica: 'Quem freia por último ganha.' },
  { nome: 'Beira do Abismo', tipo: 'furia', lugar: 'Estrada do mirante', no: 'sela', pontos: [], meta: [5, 8, 12], tempo: 120, rivais: 5, hab: 0.55, licenca: 3, dica: 'Jogar no penhasco conta em dobro.' },
  { nome: 'Neblina', tipo: 'alvo', lugar: 'Serra da Tiririca', no: 'itaipu', pontos: ['itacoatiara', 'sela', 'mirante'], meta: [1, 2, 3], rivais: 4, hab: 0.6, neblina: true, licenca: 3, dica: 'Se aparecer um farol atrás de você, acelere.' },
  { nome: 'Pedreira', tipo: 'manobras', lugar: 'Pedreira de Pendotiba', no: 'pendotiba', pontos: [], meta: [15000, 60000, 160000], tempo: 120, dens: 0.4, licenca: 3, dica: 'As rampas formam um círculo. Não pare.' },
  { nome: 'Ambulância', tipo: 'chamas', lugar: 'Charitas', no: 'bocaNit', pontos: ['campo', 'icarai2', 'barcas2', 'barreto2'], meta: [31, 36, 41], carro: 'marreta', licenca: 3, dica: 'A sirene avisa, mas nem todo mundo ouve.' },
  { nome: 'Queda Livre', tipo: 'eliminacao', lugar: 'Parque da Cidade', no: 'itacoatiara', pontos: ['itaipu', 'charitas', 'saofrancisco', 'mirante', 'sela', 'itacoatiara', 'itaipu', 'charitas'], meta: [3, 2, 1], tempo: 28, rivais: 6, hab: -0.45, licenca: 3, dica: 'Largue bem: a primeira eliminação vem cedo.' },
  { nome: 'Volta da Tiririca', tipo: 'volta', lugar: 'Itacoatiara', no: 'saofrancisco', pontos: ['mirante', 'sela', 'itacoatiara', 'itaipu', 'charitas', 'saofrancisco'], meta: [29, 34, 39], dens: 0.3, licenca: 3, dica: 'A mais técnica. Paciência na subida.' },
  // Ponte
  { nome: 'Volta da Baía', tipo: 'corrida', lugar: 'Acesso do Caju', no: 'vargas4', pontos: ['mocangue', 'barcas1', 'campo', 'charitas', 'bocaNit', 'urca', 'flamengo', 'vargas5'], meta: [3, 2, 1], rivais: 6, hab: 0.25, licenca: 4, dica: 'Vai pela ponte e volta pelo túnel.' },
  { nome: 'Contramão', tipo: 'corrida', lugar: 'Pista sentido Rio', no: 'barcas1', pontos: ['pedagio', 'mocangue', 'ponteO', 'vargas3', 'vargas0', 'caju0', 'caju5'], meta: [3, 2, 1], rivais: 6, hab: 0.2, contramao: true, dens: 1.2, licenca: 4, dica: 'O turbo nunca acaba na contramão.' },
  { nome: 'Pedágio', tipo: 'furia', lugar: 'Praça do pedágio', no: 'barcas0', pontos: [], meta: [6, 10, 15], tempo: 120, rivais: 6, hab: 0.6, licenca: 0, dica: 'As muretas da ponte cedem. O mar espera.' },
  { nome: 'Comboio', tipo: 'furia', lugar: 'Ilha de Mocanguê', no: 'ilha', pontos: [], meta: [7, 12, 18], tempo: 150, rivais: 6, hab: 0.7, so: ['t_caminhao', 't_van', 't_sedan'], licenca: 4, dica: 'Rivais pesados entre caminhões.' },
  { nome: 'Inimigo Público', tipo: 'alvo', lugar: 'Alça de Mocanguê', no: 'vargas5', pontos: ['mocangue', 'barcas1', 'barcas4'], meta: [1, 2, 3], rivais: 6, hab: 0.75, licenca: 4, dica: 'A ponte inteira contra você.' },
  { nome: 'Vão Central', tipo: 'cruzamento', lugar: 'Vão central', no: 'ponteO', pontos: ['mocangue'], meta: [1500000, 3000000, 5000000], dens: 1.6, licenca: 4, dica: 'Quem vem do outro lado não enxerga.' },
  { nome: 'Feriadão', tipo: 'cruzamento', lugar: 'Meio da ponte', no: 'pedagio', pontos: ['mocangue'], meta: [2000000, 4000000, 7000000], dens: 1.8, so: ['t_onibus', 't_van', 't_sedan', 't_hatch', 't_tanque'], licenca: 4, dica: 'Oito faixas a caminho da praia.' },
  { nome: 'Limpa-Trilho', tipo: 'ataque', lugar: 'Descida para Niterói', no: 'mocangue', pontos: [], meta: [600000, 1200000, 2000000], tempo: 90, carro: 't_caminhao', dens: 1.4, licenca: 4, dica: 'Desviar é para os outros.' },
];
export const MISSOES: Missao[] = L.map((d, i) => ({ n: i + 1, ...d }));
export const missao = (n: number) => MISSOES[n - 1];

export const RIVAIS = ['Dona Encrenca', 'Zé Barulho', 'Tia Curva', 'Mão Pesada', 'Rei do Retrovisor', 'Pisa Fundo', 'Sem Seguro', 'Freio Zero'];

/** Rivais que rodam soltos: derrubou o número certo de vezes, o carro é seu. */
export const CACADAS = [
  { carro: 'garoa', nome: 'Dona Encrenca', licenca: 1, vidas: 2 }, { carro: 'moleque', nome: 'Zé Barulho', licenca: 1, vidas: 2 },
  { carro: 'touro', nome: 'Mão Pesada', licenca: 2, vidas: 3 }, { carro: 'capoeira', nome: 'Tia Curva', licenca: 2, vidas: 3 },
  { carro: 'britadeira', nome: 'Sem Seguro', licenca: 3, vidas: 3 }, { carro: 'bodoque', nome: 'Pisa Fundo', licenca: 4, vidas: 4 },
];
/** Carros que chegam com a licença. */
export const POR_LICENCA: Record<number, string[]> = { 0: ['fubica', 'marreta'], 1: ['relampago', 'pipa'], 2: ['jamanta', 'cinquentinha'], 3: ['cometa'], 4: ['trovoada'] };
export const PREMIO_FINAL = EXTRAS[0].id;
