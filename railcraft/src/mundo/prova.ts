// Página de prova: monta um mundo com três cidades ligadas, sem interface.
import * as THREE from 'three';
import { WorldCamera } from './cena/camera';
import { Stage3D } from './cena/palco';
import { CAMPAIGN_SEED, World } from './gera';
import { link, place } from './ajuda-prova';
import { Sim } from './sim';

const canvas = document.getElementById('c') as HTMLCanvasElement;
const text = document.getElementById('t')!;
const world = new World(Number(new URLSearchParams(location.search).get('seed') ?? CAMPAIGN_SEED)).buildSync();
const sim = new Sim(world);
sim.free = true;
for (const [a, b, sa, sb, straight] of [[0, 1, 1, 0, false], [1, 2, 1, 2, false], [4, 2, 2, 2, true]] as [number, number, number, number, boolean][]) {
  const p = place(sim, a, b, sa);
  const q = place(sim, b, a, sb);
  link(sim, p, q, straight);
  const l = sim.addLine([p.id, q.id]);
  if (typeof l !== 'string') for (const [m, n] of [['cafeeira', 4], ['litorina', 1], ['aero', 5]] as const) sim.buyTrain(m, n, l.id);
}
const stage = new Stage3D(canvas);
const cam = new WorldCamera(canvas);
(window as any).P = { sim, stage, cam, world, THREE, hour: 9, speed: 1, stop: false };
const P = (window as any).P;
await stage.mount(sim, (f, t) => (text.textContent = `${Math.round(f * 100)}% ${t}`));
cam.groundAt = (x, z) => stage.ground.height(x, z);
cam.hooks.pick = (x, y) => stage.ground.pick(cam.rayAt(x, y).ray);
cam.go(world.cities[0].x, world.cities[0].z, 700, 0.6, true);
const fit = (): void => {
  stage.resize();
  cam.cam.aspect = canvas.clientWidth / canvas.clientHeight;
};
fit();
addEventListener('resize', fit);
let last = performance.now();
let time = 0;
P.frame = (dt: number): void => {
  time += dt;
  for (let i = 0; i < Math.round(dt * 30 * P.speed); i += 1) sim.step();
  stage.sky.set(P.hour, time);
  stage.placeTrains(cam.cam.position, () => 0);
  const t = P.follow ? sim.trains.get(P.follow)! : null;
  const v = stage.view(t);
  cam.update(dt, v && v.group.visible ? { pos: v.pos, dir: v.dir, nose: v.nose, speed: t!.v, ahead: (d) => { const q = sim.pose(t!, -d); return new THREE.Vector3(q.x, q.y, q.z); } } : null);
  stage.render(cam.cam, cam.focus, cam.mode === 'livre' || cam.mode === 'seguir' ? cam.dist : 120, dt, time, t, cam.mode === 'livre');
  const i = stage.info();
  text.textContent = `${stage.frameMs.toFixed(1)} ms · ${i.calls} chamadas · ${(i.tris / 1e6).toFixed(2)} M tri · árvores ${stage.forest.count()} · ${P.hour.toFixed(1)} h · passageiros ${sim.carried}`;
};
await stage.warm(cam.cam, () => {});
const loop = (): void => {
  requestAnimationFrame(loop);
  const n = performance.now();
  const dt = Math.min(0.1, (n - last) / 1000);
  last = n;
  if (!P.stop) P.frame(dt);
};
loop();
(window as any).READY = true;
