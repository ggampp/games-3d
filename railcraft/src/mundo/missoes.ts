// História em capítulos. Cada missão é uma lista de objetivos medidos na simulação;
// os papéis (primeira vila, capital...) são os índices das cidades no gerador.

import { DAY, TRAIN_BY_ID } from './catalogo';
import type { Contract, Sim } from './sim';

export type Speaker = 'aurelia' | 'anselmo' | 'tonico' | 'helena';
export const SPEAKERS: Record<Speaker, { name: string; role: string }> = {
  aurelia: { name: 'Dona Aurélia', role: 'Prefeita de primeira viagem' },
  anselmo: { name: 'Seu Anselmo', role: 'Engenheiro-chefe' },
  tonico: { name: 'Tonico', role: 'Maquinista' },
  helena: { name: 'Helena Prado', role: 'Repórter do Correio da Serra' },
};

/** Falas fora dos capítulos. */
export const NEWS: Record<'pedido' | 'cresceu', { who: Speaker; title: string; text: string }> = {
  pedido: { who: 'aurelia', title: 'A cidade também pede', text: 'Trem bom faz a cidade crescer, e cidade que cresce precisa de casa, praça, escola. As prefeituras vão mandar pedidos: aceite os que quiser, e construa a quadra encostada nas nossas ruas. A companhia recebe um prêmio, e a cidade ganha gente para viajar.' },
  cresceu: { who: 'aurelia', title: 'Mudamos de tamanho!', text: 'Olhe só esta cidade! Quando você chegou, eu conhecia todo mundo pelo nome. Agora tem rua que eu nunca vi. A prefeitura manda um agradecimento, e o povo manda um abraço.' },
};

export interface Goal {
  text: string;
  value: number;
  max: number;
  done: boolean;
}

export interface MissionDef {
  id: string;
  title: string;
  who: Speaker;
  /** Fala de abertura; `{0}`..`{7}` viram nomes de cidades. */
  intro: string;
  outro: string;
  /** Arquivo de voz, sem extensão; só vale nas cidades da campanha. */
  voice: string;
  reward: number;
  goals(s: MissionState, sim: Sim): Goal[];
  /** Dica curta mostrada no quadro da missão. */
  hint: string;
  /** Dica por objetivo, mostrada enquanto ele não se cumpre. */
  hints?: string[];
  /** Cidades destacadas no mapa. */
  cities: number[];
  start?(s: MissionState, sim: Sim): void;
}

export interface MissionState {
  /** Índice da missão atual. */
  index: number;
  started: boolean;
  /** Contadores próprios da missão. */
  c: Record<string, number>;
  done: string[];
  startedAt: number;
  /** Avisos que só aparecem uma vez. */
  told?: string[];
}

const has = (sim: Sim, city: number): number => ([...sim.stations.values()].some((s) => s.city === city) ? 1 : 0);
const goal = (text: string, value: number, max = 1): Goal => ({ text, value: Math.min(value, max), max, done: value >= max });
const n = (v: number): string => v.toLocaleString('pt-BR');
const name = (sim: Sim, i: number): string => sim.world.cities[i].name;
const railed = (sim: Sim, a: number, b: number): number => {
  for (const x of sim.stations.values()) if (x.city === a) for (const y of sim.stations.values()) if (y.city === b && sim.rails.between(x.edge, y.edge)) return 1;
  return 0;
};

export const MISSIONS: MissionDef[] = [
  {
    id: 'primeiro-apito', title: 'O primeiro apito', who: 'aurelia', voice: 'm1', reward: 180_000, cities: [0, 1],
    intro: 'Bem-vindo à {0}! Aqui, para visitar um parente em {1}, a gente leva o dia inteiro na estrada de barro. Construa uma estação em cada cidade, ligue as duas com trilhos e ponha um trem para rodar. A serra inteira está torcendo por você.',
    outro: 'Eu ouvi o apito da janela da prefeitura e chorei feito criança. Obrigada! Tome, a cidade juntou uma ajuda para a companhia.',
    hint: 'Acompanhe o trem em Trens, no botão Seguir. No relógio do alto dá para acelerar o tempo.',
    hints: [
      'Toque no medalhão Construir, escolha Estação e clique numa rua da cidade. R troca para a outra rua.',
      'Agora a outra cidade: use o Mapa para voar até lá e construa a segunda estação.',
      'Em Construir, escolha Trilhos. Clique na ponta de uma plataforma e vá clicando até a ponta da outra.',
      'Abra Linhas, crie uma com as duas estações e compre um trem para ela.',
      'O trem anda sozinho. Acelere o tempo nos botões de latão e veja o dinheiro entrar.',
    ],
    goals: (s, sim) => [
      goal(`Estação em ${name(sim, 0)}`, has(sim, 0)),
      goal(`Estação em ${name(sim, 1)}`, has(sim, 1)),
      goal('Trilhos ligando as duas', railed(sim, 0, 1)),
      goal('Uma linha com um trem', [...sim.lines.values()].some((l) => [...sim.trains.values()].some((t) => t.line === l.id)) ? 1 : 0),
      goal('Passageiros transportados', s.c.people ?? 0, 60),
    ],
  },
  {
    id: 'capital', title: 'Rumo à capital', who: 'anselmo', voice: 'm2', reward: 320_000, cities: [1, 2],
    intro: 'Aqui é o Anselmo, da engenharia. {2} tem gente que não acaba mais, e todo mundo querendo viajar. Leve os trilhos até lá e mostre que a companhia não é brinquedo. Lembre: curva aberta, trem rápido.',
    outro: 'Quando o trem entrou em {2}, tinha banda na plataforma. Agora, sim, somos uma ferrovia de verdade.',
    hint: 'Metrópoles pedem estação grande: a plataforma comporta trens mais longos.',
    goals: (s, sim) => [goal(`Estação em ${name(sim, 2)}`, has(sim, 2)), goal(`Trem chegando a ${name(sim, 2)}`, sim.cities[2].connected ? 1 : 0), goal(`Passageiros de ou para ${name(sim, 2)}`, s.c.city2 ?? 0, 400)],
  },
  {
    id: 'regulador', title: 'Mãos no regulador', who: 'tonico', voice: 'm3', reward: 90_000, cities: [],
    intro: 'Opa, chefe, aqui é o Tonico. Papel e régua são importantes, mas trem se aprende na cabine! Escolha um trem, assuma os comandos e leve o pessoal até a próxima estação. Pare com a frente perto da marca e não corra nas curvas.',
    outro: 'Rapaz, que parada bonita! Nem derramou o café do vagão. Se um dia cansar do escritório, tem lugar na cabine.',
    hint: 'No painel Trens, clique em Dirigir. W acelera, S freia. O velocímetro mostra o limite da curva.',
    goals: (s) => [goal('Conduza até uma estação', s.c.drive ?? 0), goal('Pare a menos de 15 m da marca', s.c.precise ?? 0), goal('Sem passar do limite de velocidade', s.c.clean ?? 0)],
  },
  {
    id: 'serra', title: 'Furando a serra', who: 'helena', voice: 'm4', reward: 650_000, cities: [4],
    intro: 'Helena Prado, do Correio da Serra. Há quarenta anos prometem um trem para {4}, do outro lado da montanha. Já vi três engenheiros desistirem. Vai ser você quem fura a serra? Se conseguir, a primeira página é sua.',
    outro: 'Manchete de amanhã: A serra ficou para trás. Meu avô esperou a vida inteira por esse trem. Parabéns!',
    hint: 'Com Grade reta, a via atravessa o morro em túnel. É caro: junte caixa ou use o banco.',
    goals: (s, sim) => [goal(`Trem chegando a ${name(sim, 4)}`, sim.cities[4].connected ? 1 : 0), goal('Um túnel em operação', [...sim.rails.edges.values()].some((e) => e.modes.includes(2)) ? 1 : 0), goal(`Passageiros de ou para ${name(sim, 4)}`, s.c.city4 ?? 0, 500)],
  },
  {
    id: 'festa', title: 'Festa das Flores', who: 'aurelia', voice: 'm5', reward: 420_000, cities: [3],
    intro: 'Lembra de mim? A Festa das Flores de {3} é a mais bonita da região, e este ano quero casa cheia. Leve a ferrovia até lá e transporte setecentos visitantes. O cheiro de jasmim chega antes do trem!',
    outro: 'Nunca vendemos tanto doce e tanta muda de rosa. A festa agora tem hora marcada: a hora do trem.',
    hint: 'Mais trens na linha diminuem a espera; mais carros levam mais gente por viagem.',
    goals: (s, sim) => [goal(`Trem chegando a ${name(sim, 3)}`, sim.cities[3].connected ? 1 : 0), goal(`Visitantes que chegaram a ${name(sim, 3)}`, s.c.to3 ?? 0, 700)],
  },
  {
    id: 'expresso', title: 'O Expresso Aurora', who: 'tonico', voice: 'm6', reward: 800_000, cities: [2, 4],
    intro: 'Chefe, sonhei com um trem a cento e vinte por hora entre as duas cidades grandes. Para isso a curva tem de ser aberta e a subida, suave. Compre uma máquina ligeira, passe dos cento e vinte e prove que dá!',
    outro: 'Cento e vinte! O vento levou meu boné e eu nem liguei. Esse é o trem que vão contar para os netos.',
    hint: 'O limite da curva cresce com o raio. Refaça os trechos mais apertados.',
    goals: (s, sim) => [goal('Um trem de 120 km/h ou mais na frota', [...sim.trains.values()].some((t) => t.model.vmax >= TRAIN_BY_ID.get('diesel')!.vmax - 0.01) ? 1 : 0), goal('Velocidade atingida (km/h)', Math.round((s.c.top ?? 0) * 3.6), 118), goal('Passageiros transportados', s.c.people ?? 0, 1500)],
  },
  {
    id: 'todas', title: 'Gente de toda parte', who: 'helena', voice: 'm7', reward: 1_500_000, cities: [5, 6, 7],
    intro: 'O mapa da região na minha parede está cheio de alfinetes, e falta pouco para todos terem um trilho. {5}, {6} e {7} ainda esperam. Ligue as oito cidades e eu escrevo o livro da companhia.',
    outro: 'Oito alfinetes, oito estações. Quem nasceu em {5} agora estuda em {2} e volta para o jantar. Você mudou este lugar.',
    hint: 'Ramais saem do meio de uma linha: clique sobre os trilhos para começar um desvio.',
    goals: (_s, sim) => [goal('Cidades atendidas por trem', sim.cities.filter((c) => c.connected).length, 8)],
  },
  {
    id: 'malha', title: 'A grande malha', who: 'anselmo', voice: 'm8', reward: 3_000_000, cities: [],
    intro: 'Última lição do velho Anselmo: ferrovia boa não é a que inaugura, é a que funciona todo dia. Leve vinte e cinco mil passageiros e quite o banco. Depois disso, a mesa do engenheiro-chefe é sua.',
    outro: 'Está aí o livro-caixa no azul e a plataforma cheia. Vou me aposentar tranquilo. A linha é sua, chefe.',
    hint: 'Acompanhe a satisfação das cidades: gente bem atendida viaja mais, e a cidade cresce.',
    goals: (_s, sim) => [goal('Passageiros desde a fundação', sim.carried, 25_000), goal('Dívida com o banco quitada', sim.loan <= 0 ? 1 : 0), goal('Três cidades 20% maiores', sim.cities.filter((c, i) => c.pop >= sim.world.cities[i].basePop * 1.2).length, 3)],
  },
];

export const newMissionState = (): MissionState => ({ index: 0, started: false, c: {}, done: [], startedAt: 0 });

export class Missions {
  goals: Goal[] = [];
  onStart: (m: MissionDef) => void = () => {};
  onGoal: (g: Goal) => void = () => {};
  onDone: (m: MissionDef) => void = () => {};
  /** Oferta nova na lista de contratos. */
  onOffer: (c: Contract) => void = () => {};
  private offers = 0;

  constructor(private sim: Sim, readonly state: MissionState) {
    const e = sim.events;
    const add = (k: string, v: number): void => {
      state.c[k] = (state.c[k] ?? 0) + v;
    };
    e.on('delivered', ({ city, n: q, train }) => {
      add('people', q);
      add(`to${city}`, q);
      const t = sim.trains.get(train);
      const line = t?.line !== null && t?.line !== undefined ? sim.lines.get(t.line) : null;
      const seen = new Set<number>([city]);
      for (const id of line?.stops ?? []) {
        const c = sim.stations.get(id)?.city;
        if (c !== null && c !== undefined) seen.add(c);
      }
      for (const c of seen) add(`city${c}`, q);
    });
    e.on('manualStop', ({ error, clean }) => {
      add('drive', 1);
      if (error < 15) add('precise', 1);
      if (clean) add('clean', 1);
    });
    this.refresh(false);
  }

  get current(): MissionDef | null {
    return MISSIONS[this.state.index] ?? null;
  }

  text(t: string): string {
    return t.replace(/\{(\d)\}/g, (_, i) => this.sim.world.cities[Number(i)].name);
  }

  begin(): void {
    const m = this.current;
    if (!m || this.state.started) return;
    this.state.started = true;
    this.state.c = {};
    this.state.startedAt = this.sim.time;
    this.goals = [];
    this.refresh(false);
    this.onStart(m);
  }

  /** Chamar algumas vezes por segundo. */
  refresh(notify = true): void {
    const m = this.current;
    if (!m || !this.state.started) return;
    if (notify) for (const t of this.sim.trains.values()) this.state.c.top = Math.max(this.state.c.top ?? 0, t.v);
    const g = m.goals(this.state, this.sim);
    if (notify) g.forEach((q, i) => {
      if (q.done && !this.goals[i]?.done) this.onGoal(q);
    });
    this.goals = g;
    if (notify && g.every((q) => q.done)) {
      this.state.done.push(m.id);
      this.sim.earn(m.reward);
      this.state.index += 1;
      this.state.started = false;
      this.onDone(m);
    }
  }

  /** Ofertas de contrato aparecem de tempos em tempos, depois da primeira missão. */
  contracts(dt: number): void {
    if (this.state.done.length < 1) return;
    this.offers += dt;
    if (this.offers < DAY * 0.75) return;
    this.offers = 0;
    const c = this.sim.offerContract();
    if (c) this.onOffer(c);
  }
}

export { n as fmt };
