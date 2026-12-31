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
  /** Corrida da sala: quantas pessoas largam e em que vaga nós saímos. Sem rivais do computador. */
  turma?: { gente: number; vaga: number; rivais: () => { id: number; falta: number; fora: boolean }[] };
}

export const NOME_TIPO: Record<TipoMissao, string> = { corrida: 'Corrida', furia: 'Fúria na Pista', alvo: 'Alvo Marcado', manobras: 'Show de Manobras', chamas: 'Rota em Chamas', cruzamento: 'Cruzamento', eliminacao: 'Eliminação', ataque: 'Ataque ao Tráfego', volta: 'Volta Perfeita' };
export const OBJETIVO: Record<TipoMissao, string> = {
  corrida: 'Chegue entre os 3 primeiros, por qualquer caminho.', furia: 'Derrube rivais antes de o tempo acabar.', alvo: 'Chegue vivo. Todo mundo quer te derrubar.', manobras: 'Encadeie saltos, giros e derrapagens. Bater zera a sequência.',
  chamas: 'Entregue no tempo, com o carro do serviço.', cruzamento: 'Acelere para o cruzamento e cause o maior estrago possível.', eliminacao: 'A cada volta do relógio, o último sai.', ataque: 'Empurre o trânsito. Cada carro vale dinheiro.', volta: 'Uma volta, só você e o relógio.',
};
export const LICENCAS = [
  { nome: 'Novato', estrelas: 0 }, { nome: 'Rua', estrelas: 12 }, { nome: 'Pista', estrelas: 30 }, { nome: 'Elite', estrelas: 55 }, { nome: 'Limite', estrelas: 85 },
];

/** Niterói, a ponte, o Centro do Rio e a Zona Sul. Os cruzamentos vêm de scripts/prepara_mapa.py (LUGARES). */
const L: Omit<Missao, 'n' | 'licenca'>[] = [
  { nome: 'Boas-Vindas', tipo: 'corrida', lugar: 'Centro', no: 'jansen', pontos: ['centro', 'inga', 'icarai', 'itapuca'], meta: [3, 2, 1], rivais: 4, hab: -0.25, dica: 'A orla do Ingá é estreita: passe os rivais antes dela.' },
  { nome: 'Hora do Almoço', tipo: 'furia', lugar: 'Avenida Amaral Peixoto', no: 'centro', pontos: [], meta: [3, 5, 8], tempo: 100, rivais: 4, hab: 0.2, dica: 'Feche o rival contra as lojas.' },
  { nome: 'Condomínio Atrasado', tipo: 'alvo', lugar: 'Santa Rosa', no: 'santarosa', pontos: ['marques', 'jansen', 'barcas'], meta: [1, 2, 3], rivais: 3, hab: 0.3, dica: 'O síndico mandou reforço.' },
  { nome: 'Orla Voadora', tipo: 'manobras', lugar: 'Praia de Icaraí', no: 'praiaicarai', pontos: [], meta: [12000, 40000, 90000], tempo: 110, dica: 'Encadeie finas, derrapagens e saltos sem bater.' },
  { nome: 'Última Barca', tipo: 'chamas', lugar: 'Vital Brazil', no: 'vitalbrazil', pontos: ['santarosa', 'marques', 'barcas'], meta: [25, 30, 35], carro: 'relampago', dica: 'Ela sai com você ou sem você.' },
  { nome: 'Praça Arariboia', tipo: 'cruzamento', lugar: 'Barcas', no: 'arariboia', pontos: ['barcas'], meta: [300000, 700000, 1400000], dens: 1.5, dica: 'Todo ônibus da cidade passa aqui.' },
  { nome: 'Rodízio na Alameda', tipo: 'ataque', lugar: 'Fonseca', no: 'fonseca', pontos: [], meta: [300000, 600000, 1000000], tempo: 60, so: ['t_gol', 't_uno', 't_chevette', 't_taxi'], dens: 1.3, dica: 'Pegue os carros por trás: eles voam, você segue.' },
  { nome: 'Volta da Boa Viagem', tipo: 'volta', lugar: 'Ingá', no: 'inga', pontos: ['boaviagem', 'icarai', 'inga'], meta: [26, 31, 36], dens: 0.35, dica: 'O mar de um lado, o morro do outro.' },
  { nome: 'Último da Orla', tipo: 'eliminacao', lugar: 'Icaraí', no: 'icarai', pontos: ['inga', 'boaviagem', 'icarai', 'inga', 'boaviagem', 'icarai', 'inga', 'boaviagem', 'icarai'], meta: [3, 2, 1], tempo: 34, rivais: 5, hab: -0.4, dica: 'Não precisa ser o primeiro. Só não seja o último.' },
  { nome: 'Túnel do Cafubá', tipo: 'corrida', lugar: 'Charitas', no: 'charitas', pontos: ['cafuba', 'engenho', 'itaipu', 'piratininga'], meta: [3, 2, 1], rivais: 5, hab: -0.05, dica: 'No túnel, a contramão enche o turbo.' },
  { nome: 'Pé na Areia', tipo: 'corrida', lugar: 'Piratininga', no: 'piratininga', pontos: ['praiao', 'lagoa', 'piratininga', 'tibau', 'camboinhas', 'camboinhas2', 'tibau'], meta: [3, 2, 1], rivais: 5, hab: -0.15, dica: 'De um lado o mar, do outro a lagoa.' },
  { nome: 'Serra Abaixo', tipo: 'corrida', lugar: 'Pendotiba', no: 'pendotiba', pontos: ['largo', 'cachoeira', 'saofrancisco'], meta: [3, 2, 1], rivais: 4, hab: -0.2, dica: 'Quem freia por último ganha.' },
  { nome: 'Beira da Lagoa', tipo: 'furia', lugar: 'Cafubá', no: 'cafuba', pontos: [], meta: [3, 6, 10], tempo: 120, rivais: 5, hab: 0.4, dica: 'Cada derrubada dá mais tempo.' },
  { nome: 'Ambulância', tipo: 'chamas', lugar: 'Itaipu', no: 'itaipu', pontos: ['engenho', 'cafuba', 'charitas', 'saofrancisco', 'santarosa'], meta: [28, 34, 40], carro: 'marreta', dica: 'A sirene avisa, mas nem todo mundo ouve.' },
  { nome: 'Boca do Túnel', tipo: 'cruzamento', lugar: 'Charitas', no: 'preventorio', pontos: ['charitas'], meta: [400000, 900000, 1800000], dens: 1.5, dica: 'Feche a boca do túnel e espere.' },
  { nome: 'Combustível na Alameda', tipo: 'cruzamento', lugar: 'Fonseca', no: 'alameda', pontos: ['fonseca'], meta: [900000, 2000000, 3500000], so: ['t_tanque', 't_gol', 't_uno', 't_chevette', 't_taxi'], dens: 1.3, dica: 'Um tanque estoura o outro.' },
  { nome: 'Neblina na Serra', tipo: 'alvo', lugar: 'Largo da Batalha', no: 'largo', pontos: ['cachoeira'], meta: [1, 2, 3], rivais: 3, hab: 0.3, neblina: true, dica: 'Se aparecer um farol atrás de você, acelere.' },
  { nome: 'De Ponta a Ponta', tipo: 'corrida', lugar: 'Chegada da ponte', no: 'ponte', pontos: ['jansen', 'marques', 'saofrancisco2', 'saofrancisco', 'charitas', 'cafuba', 'itaipu', 'piratininga'], meta: [3, 2, 1], rivais: 6, hab: 0.05, dica: 'Da ponte à praia. Guarde turbo para o túnel.' },
  // Ponte
  { nome: 'Travessia', tipo: 'corrida', lugar: 'Ponte, sentido Rio', no: 'ponterio', pontos: ['vao', 'portomaravilha', 'maua'], meta: [3, 2, 1], rivais: 5, hab: -0.2, dens: 0.45, dica: 'Treze quilômetros de ponte. Encha a barra na contramão antes de subir.' },
  { nome: 'Comboio', tipo: 'furia', lugar: 'Vão central', no: 'vaoleste', pontos: [], meta: [3, 6, 10], tempo: 120, rivais: 5, hab: 0.4, so: ['t_caminhao', 't_kombi', 't_opala'], dica: 'As muretas cedem. O mar está sessenta metros abaixo.' },
  { nome: 'Inimigo Público', tipo: 'alvo', lugar: 'Subida da ponte', no: 'vao', pontos: ['rodoviaria'], meta: [1, 2, 3], rivais: 3, hab: 0.25, dens: 0.6, dica: 'Não há saída antes do Caju.' },
  { nome: 'Volta para Casa', tipo: 'corrida', lugar: 'Rodoviária', no: 'rodoviaria', pontos: ['vaoleste', 'ponte', 'jansen'], meta: [3, 2, 1], rivais: 5, hab: -0.25, dens: 0.45, dica: 'Quem chega na frente à ponte escolhe a faixa.' },
  // Porto e Centro do Rio
  { nome: 'Sinal Verde', tipo: 'corrida', lugar: 'Praça Mauá', no: 'maua', pontos: ['candelaria', 'castelo', 'cinelandia', 'lapa', 'cruzvermelha'], meta: [3, 2, 1], rivais: 4, hab: -0.2, dica: 'A Primeiro de Março é estreita: use a Rio Branco.' },
  { nome: 'Hora do Rush', tipo: 'furia', lugar: 'Avenida Presidente Vargas', no: 'central', pontos: [], meta: [3, 6, 10], tempo: 110, rivais: 5, hab: 0.25, dica: 'Quatro pistas de avenida: escolha a do rival.' },
  { nome: 'Boleto Vencido', tipo: 'alvo', lugar: 'Uruguaiana', no: 'uruguaiana', pontos: ['tiradentes', 'cruzvermelha', 'estacio'], meta: [1, 2, 3], rivais: 3, hab: 0.3, dica: 'Eles vêm de van preta e não aceitam Pix.' },
  { nome: 'Boulevard no Ar', tipo: 'manobras', lugar: 'Porto', no: 'portomaravilha', pontos: [], meta: [12000, 40000, 90000], tempo: 110, dica: 'A roda-gigante é a plateia. Encadeie sem bater.' },
  { nome: 'Pizza Quente', tipo: 'chamas', lugar: 'Lapa', no: 'lapa', pontos: ['tiradentes', 'passos', 'saude', 'gamboa'], meta: [22, 27, 32], carro: 'pipa', dica: 'O cliente da Gamboa já ligou duas vezes.' },
  { nome: 'Largo da Candelária', tipo: 'cruzamento', lugar: 'Candelária', no: 'passos', pontos: ['candelaria'], meta: [400000, 900000, 1800000], dens: 1.5, dica: 'Todos os ônibus fazem a volta ali.' },
  { nome: 'Faixa Seletiva', tipo: 'ataque', lugar: 'Cidade Nova', no: 'cidadenova', pontos: [], meta: [300000, 600000, 1000000], tempo: 60, so: ['t_gol', 't_uno', 't_chevette', 't_taxi'], dens: 1.3, dica: 'Pegue os carros por trás e siga reto.' },
  { nome: 'Volta dos Arcos', tipo: 'volta', lugar: 'Cinelândia', no: 'cinelandia', pontos: ['passeio', 'lapa', 'tiradentes', 'carioca', 'cinelandia'], meta: [23, 28, 33], dens: 0.35, dica: 'Uma volta pelo Centro, só você e o relógio.' },
  { nome: 'Último Bonde', tipo: 'eliminacao', lugar: 'Largo da Carioca', no: 'carioca', pontos: ['cinelandia', 'passeio', 'lapa', 'tiradentes', 'carioca', 'cinelandia', 'passeio', 'lapa', 'tiradentes', 'carioca', 'cinelandia', 'passeio', 'lapa', 'tiradentes', 'carioca'], meta: [3, 2, 1], tempo: 36, rivais: 5, hab: -0.45, dica: 'As esquinas decidem. Freie antes.' },
  { nome: 'Feriadão', tipo: 'cruzamento', lugar: 'Rodoviária', no: 'gasometro', pontos: ['rodoviaria'], meta: [500000, 1200000, 2400000], so: ['t_onibus', 't_kombi', 't_opala', 't_gol', 't_tanque'], dens: 1.5, dica: 'Todo mundo quer viajar ao mesmo tempo.' },
  { nome: 'Último Embarque', tipo: 'chamas', lugar: 'Estácio', no: 'estacio', pontos: ['sambodromo', 'cruzvermelha', 'lapa', 'aeroporto'], meta: [24, 29, 34], carro: 'marreta', dica: 'O portão fecha e o avião não espera.' },
  // Zona Sul
  { nome: 'Domingo no Aterro', tipo: 'corrida', lugar: 'Passeio Público', no: 'passeio', pontos: ['aterro', 'morroviuva', 'riosul', 'princesa'], meta: [3, 2, 1], rivais: 5, hab: -0.2, dica: 'Curvas longas, pé embaixo. O Túnel Novo decide.' },
  { nome: 'Princesinha do Mar', tipo: 'corrida', lugar: 'Copacabana', no: 'leme', pontos: ['bolivar', 'forte', 'palace', 'princesa'], meta: [3, 2, 1], rivais: 5, hab: -0.2, dica: 'Vá pela praia, volte pela Nossa Senhora.' },
  { nome: 'Fiador Sumido', tipo: 'alvo', lugar: 'Botafogo', no: 'voluntarios', pontos: ['riosul', 'princesa', 'siqueira'], meta: [1, 2, 3], rivais: 3, hab: 0.3, dica: 'Dentro do túnel não há para onde fugir.' },
  { nome: 'Noite de Réveillon', tipo: 'cruzamento', lugar: 'Avenida Atlântica', no: 'princesa', pontos: ['siqueira'], meta: [400000, 900000, 1800000], dens: 1.5, noite: true, dica: 'Dois milhões de pessoas querem ir embora agora.' },
  { nome: 'Guerra na Orla', tipo: 'furia', lugar: 'Posto Seis', no: 'posto6', pontos: [], meta: [3, 6, 10], tempo: 115, rivais: 5, hab: 0.3, dica: 'Jogue o rival no canteiro ou nos quiosques.' },
  { nome: 'Pastel do Posto Seis', tipo: 'chamas', lugar: 'Largo do Machado', no: 'machado', pontos: ['botafogo', 'riosul', 'princesa', 'bolivar'], meta: [24, 29, 34], carro: 'pipa', dica: 'Pastel frio volta.' },
  { nome: 'Volta de Copacabana', tipo: 'volta', lugar: 'Rua Bolívar', no: 'bolivar', pontos: ['princesa', 'barataribeiro', 'bolivar'], meta: [24, 29, 34], dens: 0.35, dica: 'O calçadão é bonito, mas olhe para a frente.' },
];
/** Os números 1 a 40 foram da antiga baía e ainda guardam estrelas de quem jogou; por isso aqui começa em 101. Todas abertas enquanto o mapa cresce. */
export const MISSOES: Missao[] = L.map((d, i) => ({ n: 101 + i, licenca: 0, ...d }));
/** Cinco desafios de pontos, um por rodada da festa. */
export const FESTA = ['Praça Arariboia', 'Rodízio na Alameda', 'Boca do Túnel', 'Orla Voadora', 'Combustível na Alameda'].map((n) => MISSOES.find((m) => m.nome === n)!);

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
