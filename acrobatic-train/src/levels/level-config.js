import { createRng, RNG_VERSION } from '../core/rng.js';
import { rampRewardPosition, TRAIN_GEOMETRY } from '../physics/acrobatics.js';
import { HAZARD_FAMILIES, isHazardFamily } from './hazard-registry.js';
const config = (number, name, lengthM, startSpeedMps, maxSpeedMps, briefing, objective, encounters, version = 'm2-v1') => Object.freeze({
  id: `level-${String(number).padStart(2, "0")}`, number, name, version, seed: `acrobatic-campaign-v1-${String(number).padStart(2, "0")}`, rngVersion: RNG_VERSION,
  lengthM, startSpeedMps, maxSpeedMps, accelerationMps2: 0.35, briefing, objective,
  encounters: Object.freeze(encounters.map(e => Object.freeze({ ...e, lanes: Object.freeze(e.lanes) }))),
});
export const LEVEL_ONE = config(1, 'Saída da estação', 600, 14, 18,
  'Desvie das obras. Mova a frente com A/D, a traseira com as setas e use W para alinhar.',
  'Extra opcional: coletar 3 itens.', [
    { id: 'work-1', type: 'barrier', s: 105, length: 1.6, lanes: [0], safeLane: -1, message: 'OBRAS NO CENTRO · desvie frente e traseira' },
    { id: 'work-2', type: 'barrier', s: 195, length: 1.6, lanes: [-1], safeLane: 0, message: 'OBRAS À ESQUERDA · centro e direita livres' },
    { id: 'work-3', type: 'barrier', s: 285, length: 1.6, lanes: [1], safeLane: 0, message: 'OBRAS À DIREITA · centro e esquerda livres' },
    { id: 'work-4', type: 'barrier', s: 465, length: 1.6, lanes: [0], safeLane: -1, message: 'OBRAS NO CENTRO · alinhe na lateral' },
  ]);
export const LEVEL_TWO = config(2, 'Trilhos em reparo', 750, 16, 21,
  'Trilhos rompidos derrubam o trem. Procure a via contínua e alinhe os dois truques antes da lacuna.',
  'Extra opcional: seguir uma linha de itens na via segura.', [
    { id: 'gap-1', type: 'gap', s: 115, length: 8, lanes: [0], safeLane: -1, message: 'TRILHO ROMPIDO NO CENTRO · use uma lateral' },
    { id: 'gap-2', type: 'gap', s: 235, length: 10, lanes: [-1], safeLane: 0, message: 'TRILHO ROMPIDO À ESQUERDA · centro livre' },
    { id: 'gap-3', type: 'gap', s: 365, length: 8, lanes: [-1, 0], safeLane: 1, message: 'DOIS TRILHOS ROMPIDOS · frente e traseira à direita' },
    { id: 'gap-4', type: 'gap', s: 505, length: 10, lanes: [1], safeLane: 0, message: 'TRILHO ROMPIDO À DIREITA · volte ao centro' },
    { id: 'gap-5', type: 'gap', s: 615, length: 12, lanes: [0], safeLane: -1, message: 'ÚLTIMO REPARO NO CENTRO · use uma lateral' },
  ]);
export const LEVEL_THREE = config(3, 'Primeiro voo', 850, 18, 24,
  'Rampas são opcionais. Alinhado faz backflip; diagonal faz giro. Passe alinhado pelos postes e pouse em trilho livre.',
  'Extra opcional: pousar uma manobra e coletar um anel aéreo.', [
    { id: 'ramp-1', type: 'ramp', s: 120, length: 7, lanes: [0], safeLane: -1, message: 'RAMPA CENTRAL · voe alinhado ou use a esquerda' },
    { id: 'poles-1', type: 'poles', s: 265, length: 10.5, lanes: [], safeLane: 0, message: 'POSTES ENTRE VIAS · mantenha os truques alinhados' },
    { id: 'ramp-2', type: 'ramp', s: 405, length: 7, lanes: [1], safeLane: -1, spin: true, message: 'RAMPA À DIREITA · giro opcional; esquerda livre' },
    { id: 'ramp-3', type: 'ramp', s: 565, length: 7, lanes: [0], safeLane: -1, message: 'ANEL AÉREO · precisa de altura; esquerda livre' },
    { id: 'ramp-4', type: 'ramp', s: 695, length: 7, lanes: [-1], safeLane: 0, message: 'ÚLTIMA RAMPA · salto opcional e pouso livre' },
  ]);
export const LEVEL_FOUR = config(4, 'Cancela ferroviária', 950, 20, 27,
  'A cancela fecha por tempo. Observe o sinal e a haste e use uma via livre; sempre existe uma lateral sem cancela.',
  'Extra opcional: passar por uma cancela aberta em vez de desviar.', [
    { id: 'gate-1', type: 'gate', s: 130, length: 0.4, lanes: [0], arrivalCycleS: [6], safeLane: -1, message: 'CANCELA NO CENTRO · desvie para a esquerda' },
    { id: 'gate-2', type: 'gate', s: 300, length: 0.4, lanes: [-1], arrivalCycleS: [2], safeLane: 0, message: 'CANCELA À ESQUERDA · centro sem cancela' },
    { id: 'gate-3', type: 'gate', s: 470, length: 0.4, lanes: [-1, 1], arrivalCycleS: [6, 2.5], safeLane: 0, message: 'CANCELAS NAS LATERAIS · centro sem cancela' },
    { id: 'gate-4', type: 'gate', s: 640, length: 0.4, lanes: [1], arrivalCycleS: [6], safeLane: 0, message: 'CANCELA À DIREITA · itens no centro livre' },
    { id: 'gate-5', type: 'gate', s: 790, length: 0.4, lanes: [0], arrivalCycleS: [6.5], safeLane: -1, message: 'CANCELA NO CENTRO · antecipe a esquerda' },
  ], 'm3-v1');
export const LEVEL_FIVE = config(5, 'Ponte de manobras', 1100, 22, 30,
  'O pórtico deixa uma passagem. Alinhe frente e traseira na via indicada (W alinha) antes de entrar.',
  'Extra opcional: cruzar todos os pórticos sem postura diagonal.', [
    { id: 'gantry-1', type: 'gantry', s: 140, length: 1.2, lanes: [-1, 1], safeLane: 0, message: 'PÓRTICO · abertura no centro, mantenha alinhado' },
    { id: 'gantry-2', type: 'gantry', s: 320, length: 1.2, lanes: [-1, 0], safeLane: 1, message: 'PÓRTICO · abertura à direita, frente e traseira' },
    { id: 'poles-1', type: 'poles', s: 490, length: 10.5, lanes: [], safeLane: 1, message: 'POSTES ENTRE VIAS · não troque de via aqui' },
    { id: 'gantry-3', type: 'gantry', s: 700, length: 1.2, lanes: [0, 1], safeLane: -1, message: 'PÓRTICO · abertura à esquerda, duas trocas' },
    { id: 'gap-1', type: 'gap', s: 895, length: 8, lanes: [1], safeLane: 0, group: 'final', message: 'TRILHO ROMPIDO À DIREITA E PÓRTICO NO CENTRO · fique no centro' },
    { id: 'gantry-4', type: 'gantry', s: 930, length: 1.2, lanes: [-1, 1], safeLane: 0, group: 'final', message: 'PÓRTICO NO CENTRO · mantenha alinhado' },
  ], 'm3-v1');
export const LEVEL_SIX = config(6, 'Cruzamento em movimento', 1200, 24, 33,
  'O vagão de manutenção cruza a via. Observe de que lado ele vem e desvie para o lado oposto antes do cruzamento.',
  'Extra opcional: passar por todos os cruzamentos sem colisão.', [
    { id: 'wagon-1', type: 'wagon', s: 150, length: 2.6, lanes: [-1, 0], safeLane: 1, message: 'VAGÃO ⇢ VINDO DA ESQUERDA · use a direita' },
    { id: 'wagon-2', type: 'wagon', s: 350, length: 2.6, lanes: [1, 0], safeLane: -1, message: 'VAGÃO ⇠ VINDO DA DIREITA · use a esquerda' },
    { id: 'wagon-3', type: 'wagon', s: 565, length: 2.6, lanes: [-1, 0], safeLane: 1, message: 'VAGÃO ⇢ VINDO DA ESQUERDA · direita com itens' },
    { id: 'ramp-1', type: 'ramp', s: 790, length: 7, lanes: [0], safeLane: 1, message: 'RAMPA CENTRAL OPCIONAL · direita livre' },
    { id: 'gap-1', type: 'gap', s: 1000, length: 10, lanes: [0], safeLane: 1, group: 'final', message: 'TRILHO ROMPIDO NO CENTRO E VAGÃO ⇢ À ESQUERDA · use a direita' },
    { id: 'wagon-4', type: 'wagon', s: 1030, length: 2.6, lanes: [-1], safeLane: 1, group: 'final', message: 'VAGÃO ⇢ À ESQUERDA · fique na direita' },
  ], 'm3-v1');
export const LEVEL_SEVEN = config(7, 'Sequência acrobática', 1300, 26, 36,
  'Combine salto, desvio e alinhamento. Leia o próximo encontro antes de escolher a saída; todo salto é opcional.',
  'Extra opcional: pousar uma manobra e cruzar um pórtico alinhado na mesma tentativa.', [
    { id: 'ramp-1', type: 'ramp', s: 125, length: 7, lanes: [0], safeLane: -1, group: 'ramp-gap-1', message: 'RAMPA E TRILHO ROMPIDO NO CENTRO · salte ou use a esquerda' },
    { id: 'gap-1', type: 'gap', s: 140, length: 8, lanes: [0], safeLane: -1, group: 'ramp-gap-1', message: 'TRILHO ROMPIDO NO CENTRO · só passa pelo ar' },
    { id: 'gate-1', type: 'gate', s: 320, length: 0.4, lanes: [1], arrivalCycleS: [6], safeLane: 0, group: 'gate-poles', message: 'CANCELA À DIREITA E POSTES · centro alinhado' },
    { id: 'poles-1', type: 'poles', s: 335, length: 10.5, lanes: [], safeLane: 0, group: 'gate-poles', message: 'POSTES ENTRE VIAS · não troque de via' },
    { id: 'gap-2', type: 'gap', s: 505, length: 8, lanes: [1], safeLane: -1, group: 'gap-gantry', message: 'TRILHO ROMPIDO À DIREITA E PÓRTICO · abertura à esquerda' },
    { id: 'gantry-1', type: 'gantry', s: 530, length: 1.2, lanes: [0, 1], safeLane: -1, group: 'gap-gantry', message: 'PÓRTICO · abertura à esquerda, alinhe' },
    { id: 'wagon-1', type: 'wagon', s: 700, length: 2.6, lanes: [-1, 0], safeLane: 1, group: 'wagon-gap', message: 'VAGÃO ⇢ DA ESQUERDA E TRILHO ROMPIDO NO CENTRO · use a direita' },
    { id: 'gap-3', type: 'gap', s: 720, length: 10, lanes: [0], safeLane: 1, group: 'wagon-gap', message: 'TRILHO ROMPIDO NO CENTRO · fique na direita' },
    { id: 'ramp-2', type: 'ramp', s: 905, length: 7, lanes: [1], safeLane: 0, group: 'ramp-gap-2', message: 'RAMPA E TRILHO ROMPIDO À DIREITA · salte ou volte ao centro' },
    { id: 'gap-4', type: 'gap', s: 920, length: 8, lanes: [1], safeLane: 0, group: 'ramp-gap-2', message: 'TRILHO ROMPIDO À DIREITA · só passa pelo ar' },
    { id: 'gate-2', type: 'gate', s: 1100, length: 0.4, lanes: [-1], arrivalCycleS: [6], safeLane: 0, group: 'gate-gantry', message: 'CANCELA À ESQUERDA E PÓRTICO NO CENTRO · fique no centro' },
    { id: 'gantry-2', type: 'gantry', s: 1130, length: 1.2, lanes: [-1, 1], safeLane: 0, group: 'gate-gantry', message: 'PÓRTICO NO CENTRO · mantenha alinhado' },
  ], 'm4-v1');
export const LEVEL_EIGHT = config(8, 'Corredor de precisão', 1400, 28, 39,
  'Escolha a via com antecedência. Alinhe antes das aberturas e respeite os avisos dos cruzamentos.',
  'Extra opcional: concluir sem nenhuma colisão em pórtico.', [
    { id: 'gate-1', type: 'gate', s: 150, length: 0.4, lanes: [0], arrivalCycleS: [6], safeLane: 1, message: 'CANCELA NO CENTRO · antecipe a direita' },
    { id: 'gantry-1', type: 'gantry', s: 330, length: 1.2, lanes: [-1, 0], safeLane: 1, message: 'PÓRTICO · abertura à direita, alinhe' },
    { id: 'wagon-1', type: 'wagon', s: 510, length: 2.6, lanes: [1, 0], safeLane: -1, message: 'VAGÃO ⇠ DA DIREITA · duas trocas até a esquerda' },
    { id: 'ramp-1', type: 'ramp', s: 690, length: 7, lanes: [-1], safeLane: 1, group: 'ramp-gap', message: 'RAMPA À ESQUERDA E TRILHO ROMPIDO NO CENTRO · direita contínua' },
    { id: 'gap-1', type: 'gap', s: 705, length: 10, lanes: [0], safeLane: 1, group: 'ramp-gap', message: 'TRILHO ROMPIDO NO CENTRO · não pouse nele' },
    { id: 'gate-2', type: 'gate', s: 890, length: 0.4, lanes: [1], arrivalCycleS: [6], safeLane: -1, group: 'gate-poles', message: 'CANCELA À DIREITA E POSTES · esquerda alinhada' },
    { id: 'poles-1', type: 'poles', s: 905, length: 10.5, lanes: [], safeLane: -1, group: 'gate-poles', message: 'POSTES ENTRE VIAS · não troque de via' },
    { id: 'gantry-2', type: 'gantry', s: 1070, length: 1.2, lanes: [-1, 0], safeLane: 1, message: 'PÓRTICO · abertura à direita; o próximo abre no centro' },
    { id: 'gantry-3', type: 'gantry', s: 1150, length: 1.2, lanes: [-1, 1], safeLane: 0, message: 'PÓRTICO · abertura no centro, alinhe já' },
    { id: 'gap-2', type: 'gap', s: 1250, length: 10, lanes: [-1, 0], safeLane: 1, message: 'ÚLTIMO REPARO · esquerda e centro rompidos, use a direita' },
  ], 'm4-v1');
export const LEVEL_NINE = config(9, 'Desafio final', 1500, 30, 42,
  'Este é o desafio final. Use tudo o que aprendeu: desvie, alinhe, observe o tempo e escolha sua rota. A sequência é sempre a mesma.',
  'Vencer concede o troféu da campanha.', [
    { id: 'work-1', type: 'barrier', s: 120, length: 1.6, lanes: [0], safeLane: 1, group: 'works-gap', message: 'OBRAS NO CENTRO E TRILHO ROMPIDO À ESQUERDA · use a direita' },
    { id: 'gap-1', type: 'gap', s: 130, length: 10, lanes: [-1], safeLane: 1, group: 'works-gap', message: 'TRILHO ROMPIDO À ESQUERDA · fique na direita' },
    { id: 'gate-1', type: 'gate', s: 255, length: 0.4, lanes: [1], arrivalCycleS: [6], safeLane: -1, group: 'gate-gap', message: 'CANCELA À DIREITA E TRILHO ROMPIDO NO CENTRO · vá para a esquerda' },
    { id: 'gap-2', type: 'gap', s: 265, length: 10, lanes: [0], safeLane: -1, group: 'gate-gap', message: 'TRILHO ROMPIDO NO CENTRO · fique na esquerda' },
    { id: 'gantry-1', type: 'gantry', s: 385, length: 1.2, lanes: [-1, 1], safeLane: 0, group: 'gantry-poles', message: 'PÓRTICO NO CENTRO E POSTES · alinhe e não troque de via' },
    { id: 'poles-1', type: 'poles', s: 400, length: 10.5, lanes: [], safeLane: 0, group: 'gantry-poles', message: 'POSTES ENTRE VIAS · mantenha o centro' },
    { id: 'ramp-1', type: 'ramp', s: 515, length: 7, lanes: [1], safeLane: 0, group: 'ramp-gap', message: 'RAMPA À DIREITA E TRILHO ROMPIDO À ESQUERDA · centro contínuo' },
    { id: 'gap-3', type: 'gap', s: 530, length: 10, lanes: [-1], safeLane: 0, group: 'ramp-gap', message: 'TRILHO ROMPIDO À ESQUERDA · centro ou salto à direita' },
    { id: 'wagon-1', type: 'wagon', s: 650, length: 2.6, lanes: [-1, 0], safeLane: 1, message: 'VAGÃO ⇢ DA ESQUERDA · use a direita' },
    { id: 'gate-2', type: 'gate', s: 780, length: 0.4, lanes: [-1], arrivalCycleS: [6], safeLane: 1, group: 'gate-gap-2', message: 'CANCELA À ESQUERDA E TRILHO ROMPIDO NO CENTRO · fique na direita' },
    { id: 'gap-4', type: 'gap', s: 790, length: 10, lanes: [0], safeLane: 1, group: 'gate-gap-2', message: 'TRILHO ROMPIDO NO CENTRO · fique na direita' },
    { id: 'gantry-2', type: 'gantry', s: 910, length: 1.2, lanes: [0, 1], safeLane: -1, message: 'PÓRTICO · abertura à esquerda, duas trocas' },
    { id: 'ramp-2', type: 'ramp', s: 1040, length: 7, lanes: [0], safeLane: -1, group: 'ramp-gap-2', message: 'RAMPA NO CENTRO E TRILHO ROMPIDO À DIREITA · esquerda contínua' },
    { id: 'gap-5', type: 'gap', s: 1055, length: 10, lanes: [1], safeLane: -1, group: 'ramp-gap-2', message: 'TRILHO ROMPIDO À DIREITA · esquerda ou salto no centro' },
    { id: 'wagon-2', type: 'wagon', s: 1170, length: 2.6, lanes: [1, 0], safeLane: -1, message: 'VAGÃO ⇠ DA DIREITA · fique na esquerda' },
    { id: 'gantry-3', type: 'gantry', s: 1300, length: 1.2, lanes: [-1, 1], safeLane: 0, message: 'ÚLTIMO PÓRTICO NO CENTRO · alinhe e chegue' },
  ], 'm4-v1');
export const LEVELS = Object.freeze([LEVEL_ONE, LEVEL_TWO, LEVEL_THREE, LEVEL_FOUR, LEVEL_FIVE, LEVEL_SIX, LEVEL_SEVEN, LEVEL_EIGHT, LEVEL_NINE]);
/** F07-A01: one envelope (lone encounter or group) combines at most this many hazard families. */
export const MAX_FAMILIES_PER_ENCOUNTER = 2;
/** Contract budget per difficulty group (CONTRATOS.md §2), in seconds at max speed. */
export function budgetFor(level) {
  if (level.number <= 3) return { reactionS: 1.4, warningS: 2.5, restS: 2.5 };
  if (level.number <= 6) return { reactionS: 1.0, warningS: 2.0, restS: 2.0 };
  if (level.number <= 8) return { reactionS: 0.7, warningS: 1.6, restS: 1.6 };
  return { reactionS: 0.45, warningS: 1.2, restS: 1.2 };
}
// Independent excursions. Each route has a continuous ground line for every train.
function excursion(number, name, length, start, top, briefing, objective, layout) {
  const lengths = { barrier: 1.6, gantry: 1.2, gate: 0.4, ramp: 7, gap: 12, poles: 10.5, wagon: 2.6 };
  return config(number, name, length, start, top, briefing, objective,
    layout.map(([s, type, lanes, safeLane, message], i) => ({
      id: `${type}-${i+1}`, s, type, lanes, safeLane, message, length: lengths[type],
      ...(type === 'gate' ? { arrivalCycleS: lanes.map(() => 6) } : {})
    })), 'express-v1');
}
export const EXCURSIONS = Object.freeze([
  excursion(10, 'Vale dos saltos', 1060, 19, 28,
    'Use F antes das rampas. As duas primeiras estão no centro. A última fica à esquerda, depois do pórtico.',
    'Extra opcional: pouse três manobras.', [
      [100,'ramp',[0],-1,'RAMPA CENTRAL · esquerda livre'],
      [240,'ramp',[0],-1,'SEGUNDO SALTO · centro ou esquerda'],
      [380,'barrier',[0,1],-1,'OBRAS · siga à esquerda'],
      [510,'gantry',[0,1],-1,'PÓRTICO · alinhe à esquerda'],
      [640,'ramp',[-1],0,'RAMPA À ESQUERDA · centro livre'],
      [785,'gap',[-1,0],1,'TRILHOS ROMPIDOS · direita'],
      [920,'poles',[],1,'POSTES · mantenha o alinhamento']
    ]),
  excursion(11, 'Pátio de cobre', 1250, 24, 34,
    'Os vagões atravessam o pátio pelos dois lados. Troque de via logo depois de passar por cada cruzamento.',
    'Extra opcional: colete 25 cristais.', [
      [135,'wagon',[1,0],-1,'VAGÃO DA DIREITA · vá à esquerda'],
      [275,'gate',[-1,1],0,'CANCELAS LATERAIS · centro livre'],
      [420,'wagon',[-1,0],1,'VAGÃO DA ESQUERDA · vá à direita'],
      [565,'barrier',[0,1],-1,'BLOQUEIO DUPLO · esquerda'],
      [710,'ramp',[0],-1,'RAMPA CENTRAL · esquerda livre'],
      [840,'gantry',[-1,1],0,'PÓRTICO · centro'],
      [975,'wagon',[1,0],-1,'CRUZAMENTO · esquerda'],
      [1110,'gate',[-1,0],1,'CANCELAS · termine pela direita']
    ]),
  excursion(12, 'Expresso glacial', 1650, 31, 42,
    'Alterne as vias nas passagens estreitas. Use W para alinhar a traseira antes de atravessar cada pórtico.',
    'Extra opcional: atravesse os dois anéis aéreos.', [
      [140,'gantry',[-1,0],1,'PÓRTICO · direita'],
      [265,'ramp',[1],0,'SALTO À DIREITA · centro livre'],
      [405,'gap',[0,1],-1,'RUPTURA DUPLA · esquerda'],
      [525,'poles',[],-1,'POSTES · fique alinhado'],
      [655,'gate',[-1,1],0,'CANCELAS · centro'],
      [790,'wagon',[-1,0],1,'VAGÃO · direita'],
      [920,'barrier',[1,0],-1,'BLOQUEIO · esquerda'],
      [1050,'ramp',[-1],0,'SALTO À ESQUERDA · centro livre'],
      [1180,'gantry',[-1,1],0,'PÓRTICO · centro'],
      [1305,'wagon',[1,0],-1,'VAGÃO · esquerda'],
      [1430,'gantry',[-1,0],1,'ÚLTIMO PÓRTICO · direita']
    ])
]);
export const ALL_LEVELS = Object.freeze([...LEVELS, ...EXCURSIONS]);
export const getLevel = id => ALL_LEVELS.find(level => level.id === id) || null;

/** Compatibility fixture for the M1 travel regression; gameplay uses full content. */
export function createBasicLayout(level = LEVEL_ONE) {
  const random = createRng(level.seed);
  return [120, 200, 280, 360, 440].flatMap((s, row) => {
    const lane = Math.floor(random() * 3) - 1;
    return Array.from({ length: 5 }, (_, i) => ({ id: `${level.id}:row-${row}:item-${i}`, s: s + i * 3, lane, points: 10 }));
  });
}
const CENTERED = new Set(['barrier', 'gate', 'gantry', 'wagon']);
export function encounterEnd(e) { return CENTERED.has(e.type) ? e.s + e.length / 2 : e.s + e.length; }
export function encounterStart(e) { return CENTERED.has(e.type) ? e.s - e.length / 2 : e.s; }
export const WARNING_LEAD_S = 2.7;
export function warningStart(level, encounter) { return encounterStart(encounter) - TRAIN_GEOMETRY.carLength / 2 - level.maxSpeedMps * WARNING_LEAD_S; }
/** Seconds the message is actually on screen at max speed: it waits for the previous encounter to clear. */
export function effectiveWarningS(level, index) {
  const e = level.encounters[index], previous = level.encounters[index - 1];
  const shownFrom = Math.max(warningStart(level, e), previous ? encounterEnd(previous) + TRAIN_GEOMETRY.carLength / 2 : -Infinity, 0);
  return (encounterStart(e) - TRAIN_GEOMETRY.carLength / 2 - shownFrom) / level.maxSpeedMps;
}
/** Required warning for k sequential lane changes (CONTRATOS.md §2). */
export function requiredWarningS(level, index, crossTimeS = 0.28) {
  const e = level.encounters[index], previous = level.encounters[index - 1], budget = budgetFor(level);
  const k = Math.abs(e.safeLane - (previous ? previous.safeLane : 0));
  return Math.max(budget.warningS, budget.reactionS + k * crossTimeS + 0.15);
}
/** Message for the next encounter; moving families append their live simulation state. */
export function getWarning(level, dist, { timeS, content } = {}) {
  if (!level) return '';
  const next = level.encounters.find(e => dist <= encounterEnd(e) + TRAIN_GEOMETRY.carLength / 2);
  if (!next || dist < warningStart(level, next)) return '';
  const status = content && Number.isFinite(timeS) && isHazardFamily(next.type) ? HAZARD_FAMILIES[next.type].status(next, content, timeS) : '';
  return status ? `${next.message} · ${status}` : next.message;
}
export function createLevelContent(level) {
  const items = [], barriers = [], gaps = [], poles = [], ramps = [], families = { gates: [], gantries: [], wagons: [] };
  const addRow = (s, lane, id) => { for (let i = 0; i < 5; i++) items.push({ id: `${level.id}:${id}:${i}`, s: s + i * 3, lane, y: 1.6, level: 0, points: 10 }); };
  for (const e of level.encounters) {
    if (e.type === 'barrier') e.lanes.forEach(lane => barriers.push({ id: e.id, s: e.s, lane, length: e.length, width: 2.2, height: 3.2 }));
    if (e.type === 'gap') e.lanes.forEach(lane => gaps.push({ id: `${e.id}:${lane}`, a: e.s, b: e.s + e.length, lane }));
    if (e.type === 'poles') for (const lat of [-1.7, 1.7]) for (let i = 0; i < 4; i++) poles.push({ id: `${e.id}:${lat}:${i}`, s: e.s + i * 3.5, lat, height: 3.2, radius: 0.16 });
    if (e.type === 'ramp') {
      ramps.push({ id: e.id, s: e.s, lane: e.lanes[0] });
      const reward = rampRewardPosition(e.s, level.maxSpeedMps, Boolean(e.spin));
      items.push({ id: `${level.id}:${e.id}:air`, ...reward, lane: e.lanes[0], level: e.spin ? 1 : 2, points: 50 });
    }
    if (isHazardFamily(e.type)) HAZARD_FAMILIES[e.type].build(e, level, families);
    if (!e.group || e === level.encounters.findLast(other => other.group === e.group)) addRow(encounterEnd(e) + 12, e.safeLane, e.id);
  }
  if (level.number === 1) addRow(360, 0, 'center-items');
  return { barriers, gaps, poles, ramps, items, ...families };
}
export function validateLevel(level) {
  const errors = [];
  if (!level || !/^level-(0[1-9]|1[0-2])$/.test(level.id)) return ['Invalid level ID'];
  if (!Number.isFinite(level.lengthM) || level.lengthM < 300 || !Number.isFinite(level.startSpeedMps) || !Number.isFinite(level.maxSpeedMps) || level.startSpeedMps <= 0 || level.maxSpeedMps < level.startSpeedMps || level.maxSpeedMps > 42 || !Number.isFinite(level.accelerationMps2) || level.accelerationMps2 < 0 || typeof level.seed !== 'string' || !level.seed) errors.push('Invalid dimensions/speed/seed');
  if (!Array.isArray(level.encounters)) return [...errors, 'Invalid encounters'];
  let previous = null, families = new Set();
  for (const e of level.encounters) {
    if (!e || !['barrier', 'gap', 'poles', 'ramp', 'gate', 'gantry', 'wagon'].includes(e.type) || !Number.isFinite(e.s) || !Number.isFinite(e.length) || e.length <= 0 || !Array.isArray(e.lanes) || !e.lanes.every(l => [-1, 0, 1].includes(l))) { errors.push('Invalid encounter'); continue; }
    if (encounterStart(e) < 80 || encounterEnd(e) > level.lengthM - 80) errors.push('Unsafe start/finish');
    if (e.lanes.length >= 3 || ![-1, 0, 1].includes(e.safeLane) || (e.type !== 'poles' && e.lanes.includes(e.safeLane))) errors.push('No terrestrial route');
    if (isHazardFamily(e.type)) errors.push(...HAZARD_FAMILIES[e.type].validate(e, level));
    const grouped = previous && e.group && e.group === previous.group;
    families = grouped ? families.add(e.type) : new Set([e.type]);
    if (families.size > MAX_FAMILIES_PER_ENCOUNTER) errors.push('Too many hazard families in one encounter');
    if (grouped && (e.safeLane !== previous.safeLane || encounterStart(e) <= encounterEnd(previous))) errors.push('Grouped encounters must share a lane and stay ordered');
    if (previous && !grouped && encounterStart(e) - encounterEnd(previous) < level.maxSpeedMps * budgetFor(level).restS) errors.push('Insufficient recovery');
    previous = e;
  }
  level.encounters.forEach((e, i) => {
    const grouped = i > 0 && e.group && e.group === level.encounters[i - 1].group;
    if (!grouped && e && Number.isFinite(e.s) && effectiveWarningS(level, i) + 1e-9 < requiredWarningS(level, i)) errors.push(`Warning budget too short for ${e.id}`);
  });
  return errors;
}
