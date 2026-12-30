import './crash/modelosDireto.ts';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { Dano } from './crash/dano.ts';
import { larguraRoda, malha, molde, rodaDeAco } from './crash/forma.ts';
import { CARROS, EXTRAS, TODOS, TRAFEGO, type Ficha } from './drive/carros.ts';
import { CarroMalha, matCarro } from './render/carros.ts';

type ClimaSim = 'tarde' | 'dia' | 'noite' | 'estudio';
type Categoria = 'rio' | 'jogador' | 'pesados' | 'todos';

const canvas = document.getElementById('cena') as HTMLCanvasElement;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.setSize(innerWidth, innerHeight, false);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(48, innerWidth / innerHeight, 0.1, 800);
camera.position.set(4.8, 2.2, 5.2);

const controls = new OrbitControls(camera, canvas);
controls.enableDamping = true;
controls.dampingFactor = 0.08;
controls.maxPolarAngle = Math.PI * 0.495;
controls.minDistance = 2.2;
controls.maxDistance = 30;
controls.target.set(0, 0.75, 0);

// Iluminação
const sol = new THREE.DirectionalLight(0xffe4b8, 3.2);
sol.position.set(16, 22, 14);
sol.castShadow = true;
sol.shadow.mapSize.set(2048, 2048);
sol.shadow.camera.left = sol.shadow.camera.bottom = -28;
sol.shadow.camera.right = sol.shadow.camera.top = 28;
sol.shadow.camera.near = 2;
sol.shadow.camera.far = 90;
sol.shadow.bias = -0.0005;
sol.shadow.normalBias = 0.04;

const amb = new THREE.HemisphereLight(0xbfe2f5, 0x8a7d6a, 1.15);
scene.add(sol, sol.target, amb);

// Céu em degradê (mesmo espírito do jogo)
const matCeu = new THREE.ShaderMaterial({
  side: THREE.BackSide,
  depthWrite: false,
  uniforms: {
    topo: { value: new THREE.Color(0x3f8fd0) },
    meio: { value: new THREE.Color(0x9fd3e6) },
    baixo: { value: new THREE.Color(0xffd9a8) },
  },
  vertexShader: 'varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
  fragmentShader: `varying vec3 vD; uniform vec3 topo, meio, baixo;
    void main() {
      float y = max(vD.y, 0.0);
      vec3 c = mix(baixo, meio, smoothstep(0.0, 0.22, y));
      c = mix(c, topo, smoothstep(0.18, 0.78, y));
      gl_FragColor = vec4(c, 1.0);
      #include <colorspace_fragment>
    }`,
});
const ceu = new THREE.Mesh(new THREE.SphereGeometry(320, 24, 16), matCeu);
scene.add(ceu);

// Pista / Estúdio de testes (asfalto com grade, anel oval e cones)
function criaPista() {
  const g = new THREE.Group();

  // Textura procedural de asfalto com grade métrica sutil
  const c = document.createElement('canvas');
  c.width = c.height = 512;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#3b4048';
  ctx.fillRect(0, 0, 512, 512);
  ctx.fillStyle = 'rgba(255,255,255,0.025)';
  for (let i = 0; i < 3000; i++) ctx.fillRect(Math.random() * 512, Math.random() * 512, 2, 2);
  ctx.strokeStyle = 'rgba(255,255,255,0.08)';
  ctx.lineWidth = 2;
  ctx.strokeRect(1, 1, 510, 510);
  ctx.strokeStyle = 'rgba(255,255,255,0.035)';
  for (let p = 128; p < 512; p += 128) {
    ctx.beginPath(); ctx.moveTo(p, 0); ctx.lineTo(p, 512); ctx.stroke();
    ctx.beginPath(); ctx.moveTo(0, p); ctx.lineTo(512, p); ctx.stroke();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(60, 60);
  tex.anisotropy = 8;
  tex.colorSpace = THREE.SRGBColorSpace;

  const chao = new THREE.Mesh(
    new THREE.PlaneGeometry(360, 360).rotateX(-Math.PI / 2),
    new THREE.MeshLambertMaterial({ map: tex }),
  );
  chao.receiveShadow = true;
  g.add(chao);

  // Plataforma circular central (marcação de bancada)
  const anel = new THREE.Mesh(
    new THREE.RingGeometry(3.4, 3.62, 64).rotateX(-Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: 0xf5b72f, transparent: true, opacity: 0.75 }),
  );
  anel.position.y = 0.015;
  g.add(anel);

  // Circuito circular externo de teste (raio 42 m)
  const pistaExterna = new THREE.Mesh(
    new THREE.RingGeometry(34, 48, 96).rotateX(-Math.PI / 2),
    new THREE.MeshLambertMaterial({ color: 0x2d3138 }),
  );
  pistaExterna.position.y = 0.01;
  pistaExterna.receiveShadow = true;
  g.add(pistaExterna);

  const faixa = new THREE.Mesh(
    new THREE.RingGeometry(40.85, 41.15, 96).rotateX(-Math.PI / 2),
    new THREE.MeshBasicMaterial({ color: 0xf2e8cf }),
  );
  faixa.position.y = 0.02;
  g.add(faixa);

  // Cones de referência para testar curvas no modo Dirigir
  const coneGeo = new THREE.ConeGeometry(0.24, 0.72, 10);
  coneGeo.translate(0, 0.36, 0);
  const coneMat = new THREE.MeshLambertMaterial({ color: 0xff6b1a });
  const cones = new THREE.InstancedMesh(coneGeo, coneMat, 28);
  cones.castShadow = true;
  const M = new THREE.Matrix4();
  let idx = 0;
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * Math.PI * 2;
    M.makeTranslation(Math.sin(a) * 33.4, 0, Math.cos(a) * 33.4);
    cones.setMatrixAt(idx++, M);
  }
  for (let i = 0; i < 12; i++) {
    M.makeTranslation(i % 2 ? 4.5 : -4.5, 0, 10 + Math.floor(i / 2) * 8);
    cones.setMatrixAt(idx++, M);
  }
  g.add(cones);
  return g;
}
scene.add(criaPista());

// Geometrias de roda reais do jogo (liga leve e aço/calota)
function criaGeoRoda(id: 'roda' | 'roda_fusca') {
  const m = malha(id) ?? malha('roda')!;
  const g = new THREE.BufferGeometry();
  const N = m.peca.length;
  g.setAttribute('position', new THREE.BufferAttribute(m.pos, 3));
  g.setAttribute('normal', new THREE.BufferAttribute(m.nor, 3));
  g.setAttribute('color', new THREE.BufferAttribute(m.cor, 3));
  g.setIndex(new THREE.BufferAttribute(m.idx, 1));
  g.setAttribute('rm', new THREE.BufferAttribute(m.rm, 2));
  g.setAttribute('amasso', new THREE.BufferAttribute(new Float32Array(N), 1));
  g.setAttribute('pinta', new THREE.BufferAttribute(new Float32Array(N), 1));
  return g;
}
const GEO_RODA_LIGA = criaGeoRoda('roda');
const GEO_RODA_ACO = criaGeoRoda('roda_fusca');

// Sombra radial de contato sob o carro
const sombraTex = (() => {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const g = c.getContext('2d')!;
  const r = g.createRadialGradient(32, 32, 8, 32, 32, 32);
  r.addColorStop(0, 'rgba(10,12,24,0.68)');
  r.addColorStop(0.65, 'rgba(10,12,24,0.38)');
  r.addColorStop(1, 'rgba(10,12,24,0)');
  g.fillStyle = r;
  g.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
})();
const sombraChao = new THREE.Mesh(
  new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2),
  new THREE.MeshBasicMaterial({ map: sombraTex, transparent: true, depthWrite: false }),
);
sombraChao.position.y = 0.025;

// Conjunto do veículo atual (lataria + rodas + sombra)
const veiculoRaiz = new THREE.Group();
veiculoRaiz.add(sombraChao);
scene.add(veiculoRaiz);

interface RodaMontada {
  piv: THREE.Group;
  mesh: THREE.Mesh;
  frente: boolean;
  invertida: boolean;
}

let fiAtual = TODOS.findIndex((f) => f.id === 't_147');
if (fiAtual < 0) fiAtual = 0;
let corAtual = TODOS[fiAtual].cores[0];
let freioAtivo = false;
let modoDirigir = false;
let velBancada = 0; // km/h
let estercoBancada = 0; // -1..1
let giroRodas = 0;

// Estado do modo Dirigir
const drv = { x: 0, z: 0, yaw: 0, v: 0, steer: 0 };
const teclas = new Set<string>();

let malhaCarro: CarroMalha | null = null;
let danoAtual: Dano | null = null;
let rodasAtuais: RodaMontada[] = [];

function limpaVeiculo() {
  if (malhaCarro) {
    malhaCarro.solta();
    malhaCarro = null;
  }
  for (const r of rodasAtuais) {
    r.piv.removeFromParent();
  }
  rodasAtuais = [];
}

function montaVeiculo(fi: number, cor = TODOS[fi].cores[0]) {
  limpaVeiculo();
  fiAtual = fi;
  corAtual = cor;
  const f = TODOS[fi];
  const m = molde(f);

  malhaCarro = new CarroMalha(fi, cor);
  malhaCarro.obj.matrixAutoUpdate = true;
  malhaCarro.pinta(cor, freioAtivo);
  danoAtual = new Dano(m);
  malhaCarro.forma(danoAtual, 0, 0);
  veiculoRaiz.add(malhaCarro.obj);

  const geoRoda = rodaDeAco(f) ? GEO_RODA_ACO : GEO_RODA_LIGA;
  const largR = larguraRoda(f);
  const moto = f.forma === 'moto';

  m.rodas.forEach(([rx, ry, rz], i) => {
    const piv = new THREE.Group();
    piv.position.set(rx, ry, rz);
    const mesh = new THREE.Mesh(geoRoda, matCarro);
    const direita = rx < 0;
    mesh.scale.set(largR, f.roda, f.roda);
    if (direita) mesh.rotation.y = Math.PI; // calota/aro voltado para fora
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    piv.add(mesh);
    veiculoRaiz.add(piv);
    rodasAtuais.push({ piv, mesh, frente: i < (moto ? 1 : 2), invertida: direita });
  });

  sombraChao.scale.set(f.larg * 1.48, 1, f.comp * 1.24);
  if (!modoDirigir) {
    veiculoRaiz.position.set(0, 0, 0);
    veiculoRaiz.rotation.set(0, 0, 0);
    controls.target.set(0, Math.max(0.65, f.alt * 0.48), 0);
    const dist = Math.max(4.6, f.comp * 1.25);
    camera.position.set(dist * 0.72, Math.max(1.8, f.alt * 1.35), dist * 0.78);
    controls.update();
  }
  atualizaHUD();
}

function aplicaClima(c: ClimaSim) {
  const cfg = {
    tarde: { topo: 0x3f8fd0, meio: 0x9fd3e6, baixo: 0xffd9a8, sol: 0xffe2b0, f: 3.4, ceu: 0xbfe2f5, chao: 0xc9a882, amb: 1.1, bg: 0xffd9a8, pos: [16, 18, 14] },
    dia: { topo: 0x2f86d6, meio: 0x8ccdf0, baixo: 0xe6f3f2, sol: 0xfff7e4, f: 3.5, ceu: 0xcdeaff, chao: 0xb8b29d, amb: 1.2, bg: 0xe6f3f2, pos: [12, 26, 12] },
    noite: { topo: 0x081226, meio: 0x1c2f55, baixo: 0x3c3863, sol: 0xa7c0ff, f: 1.2, ceu: 0x7d93d6, chao: 0x3a3b58, amb: 1.6, bg: 0x141d36, pos: [-14, 18, 12] },
    estudio: { topo: 0xdbe3ec, meio: 0xe8edf2, baixo: 0xf4f5f7, sol: 0xffffff, f: 2.6, ceu: 0xffffff, chao: 0xc8ccd4, amb: 1.5, bg: 0xe8edf2, pos: [14, 22, 16] },
  }[c];
  matCeu.uniforms.topo.value.set(cfg.topo);
  matCeu.uniforms.meio.value.set(cfg.meio);
  matCeu.uniforms.baixo.value.set(cfg.baixo);
  sol.color.set(cfg.sol);
  sol.intensity = cfg.f;
  sol.position.set(cfg.pos[0], cfg.pos[1], cfg.pos[2]);
  amb.color.set(cfg.ceu);
  amb.groundColor.set(cfg.chao);
  amb.intensity = cfg.amb;
  scene.fog = new THREE.Fog(cfg.bg, 90, 260);

  // Reflexo do ambiente na lataria
  const pm = new THREE.PMREMGenerator(renderer);
  const envScene = new THREE.Scene();
  envScene.add(new THREE.Mesh(new THREE.SphereGeometry(10, 16, 12), matCeu.clone()));
  scene.environment?.dispose();
  scene.environment = pm.fromScene(envScene, 0.02).texture;
  scene.environmentIntensity = c === 'noite' ? 0.55 : 0.72;
  pm.dispose();
}

// ---------- UI ----------
const listaEl = document.getElementById('lista')!;
const coresEl = document.getElementById('cores')!;
const infoEl = document.getElementById('info')!;
const qtdEl = document.getElementById('qtd')!;
const btnModo = document.getElementById('btn-modo')!;
const btnFreio = document.getElementById('btn-freio')!;
const slVel = document.getElementById('vel-rodas') as HTMLInputElement;
const txtVel = document.getElementById('vel-txt')!;
const slEst = document.getElementById('esterco') as HTMLInputElement;
const txtEst = document.getElementById('est-txt')!;

let catAtual: Categoria = 'rio';

function filtraCategoria(cat: Categoria): Ficha[] {
  if (cat === 'jogador') return [...CARROS, ...EXTRAS];
  if (cat === 'pesados') return TRAFEGO.filter((f) => f.comp > 7);
  if (cat === 'rio') return [TODOS.find((f) => f.id === 'fubica')!, ...TRAFEGO.filter((f) => f.comp <= 7)];
  return TODOS;
}

function renderLista() {
  const itens = filtraCategoria(catAtual);
  qtdEl.textContent = `${itens.length} veículos`;
  listaEl.innerHTML = '';
  for (const f of itens) {
    const fi = TODOS.indexOf(f);
    const b = document.createElement('button');
    b.className = 'item' + (fi === fiAtual ? ' ativo' : '');
    const hex = '#' + f.cores[0].toString(16).padStart(6, '0');
    b.innerHTML = `<span class="item-esq"><span class="bolinha" style="background:${hex}"></span>${f.nome}</span><small>${f.id}</small>`;
    b.onclick = () => {
      montaVeiculo(fi);
      renderLista();
      renderCores();
    };
    listaEl.appendChild(b);
  }
}

function renderCores() {
  const f = TODOS[fiAtual];
  coresEl.innerHTML = '';
  for (const c of f.cores) {
    const b = document.createElement('button');
    b.className = 'cor-btn' + (c === corAtual ? ' ativa' : '');
    b.style.background = '#' + c.toString(16).padStart(6, '0');
    b.title = '#' + c.toString(16).padStart(6, '0');
    b.onclick = () => {
      corAtual = c;
      malhaCarro?.pinta(corAtual, freioAtivo);
      renderCores();
    };
    coresEl.appendChild(b);
  }
}

function atualizaHUD() {
  const f = TODOS[fiAtual];
  const m = molde(f);
  const tipoRoda = f.forma === 'moto' ? 'Moto (2 rodas)' : rodaDeAco(f) ? 'Aço com calota' : 'Liga leve';
  const velExib = modoDirigir ? Math.round(Math.abs(drv.v) * 3.6) : Math.round(Math.abs(velBancada));
  infoEl.innerHTML = `
    <strong>${f.nome} (${f.id})</strong>
    <span>Dimensões:</span> ${f.comp.toFixed(2)}m × ${f.larg.toFixed(2)}m × ${f.alt.toFixed(2)}m<br/>
    <span>Rodas:</span> ${tipoRoda} · Ø ${(f.roda * 200).toFixed(0)} cm · ${m.rodas.length} un.<br/>
    <span>Malha:</span> ${(m.idx.length / 3).toLocaleString('pt-BR')} triângulos · Entre-eixos ${(f.eixo * 2).toFixed(2)}m<br/>
    <span>Velocidade:</span> ${velExib} km/h · <span>Modo:</span> ${modoDirigir ? 'Dirigir' : 'Estúdio 360°'}
  `;
}

document.querySelectorAll<HTMLButtonElement>('.aba').forEach((b) => {
  b.onclick = () => {
    document.querySelectorAll('.aba').forEach((x) => x.classList.remove('ativa'));
    b.classList.add('ativa');
    catAtual = b.dataset.cat as Categoria;
    renderLista();
  };
});

document.querySelectorAll<HTMLButtonElement>('[data-clima]').forEach((b) => {
  b.onclick = () => {
    document.querySelectorAll('[data-clima]').forEach((x) => x.classList.remove('ativo'));
    b.classList.add('ativo');
    aplicaClima(b.dataset.clima as ClimaSim);
  };
});

btnModo.onclick = () => {
  modoDirigir = !modoDirigir;
  btnModo.textContent = modoDirigir ? 'Modo: Estúdio 360°' : 'Modo: Dirigir (WASD)';
  btnModo.classList.toggle('ativo', modoDirigir);
  controls.enabled = !modoDirigir;
  if (!modoDirigir) {
    drv.x = drv.z = drv.yaw = drv.v = drv.steer = 0;
    veiculoRaiz.position.set(0, 0, 0);
    veiculoRaiz.rotation.set(0, 0, 0);
    const f = TODOS[fiAtual];
    controls.target.set(0, Math.max(0.65, f.alt * 0.48), 0);
    camera.position.set(f.comp * 0.9, Math.max(1.8, f.alt * 1.35), f.comp * 0.95);
    controls.update();
  }
  atualizaHUD();
};

btnFreio.onclick = () => {
  freioAtivo = !freioAtivo;
  btnFreio.classList.toggle('ativo', freioAtivo);
  malhaCarro?.pinta(corAtual, freioAtivo);
};

slVel.oninput = () => {
  velBancada = Number(slVel.value);
  txtVel.textContent = `${velBancada} km/h`;
  atualizaHUD();
};

slEst.oninput = () => {
  estercoBancada = Number(slEst.value);
  txtEst.textContent = `${Math.round(estercoBancada * 28)}°`;
};

function aplicaBatida(lado: 'f' | 'l' | 't') {
  if (!danoAtual || !malhaCarro) return;
  const m = danoAtual.m;
  const sem = Math.floor(Math.random() * 999);
  if (lado === 'f') danoAtual.aplica({ x: (Math.random() - 0.5) * m.w * 0.8, y: 0.55, z: m.l, dx: 0, dy: 0, dz: -1, f: 24, sem });
  if (lado === 'l') danoAtual.aplica({ x: m.w, y: 0.6, z: (Math.random() - 0.5) * m.l * 0.8, dx: -1, dy: 0, dz: 0, f: 24, sem });
  if (lado === 't') danoAtual.aplica({ x: (Math.random() - 0.5) * m.w * 0.8, y: 0.6, z: -m.l, dx: 0, dy: 0, dz: 1, f: 24, sem });
  malhaCarro.forma(danoAtual, performance.now() * 0.001, 20);
}

document.getElementById('bate-f')!.onclick = () => aplicaBatida('f');
document.getElementById('bate-l')!.onclick = () => aplicaBatida('l');
document.getElementById('bate-t')!.onclick = () => aplicaBatida('t');
document.getElementById('conserta')!.onclick = () => {
  if (!danoAtual || !malhaCarro) return;
  danoAtual.limpa();
  malhaCarro.forma(danoAtual, 0, 0);
};

// Teclado para modo Dirigir
addEventListener('keydown', (e) => {
  teclas.add(e.code);
  if (e.code === 'Space' && modoDirigir) e.preventDefault();
});
addEventListener('keyup', (e) => teclas.delete(e.code));

addEventListener('resize', () => {
  renderer.setSize(innerWidth, innerHeight, false);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
});

// Inicialização
aplicaClima('tarde');
montaVeiculo(fiAtual);
renderLista();
renderCores();

// Loop principal
let ultimo = performance.now();
const camAlvo = new THREE.Vector3();
const lookAlvo = new THREE.Vector3();

function loop(agora: number) {
  requestAnimationFrame(loop);
  const dt = Math.min(0.05, (agora - ultimo) / 1000);
  ultimo = agora;
  const f = TODOS[fiAtual];

  let vMs = velBancada / 3.6;
  let steer = estercoBancada;

  if (modoDirigir) {
    const acel = (teclas.has('KeyW') || teclas.has('ArrowUp') ? 1 : 0) - (teclas.has('KeyS') || teclas.has('ArrowDown') ? 1 : 0);
    const vira = (teclas.has('KeyA') || teclas.has('ArrowLeft') ? 1 : 0) - (teclas.has('KeyD') || teclas.has('ArrowRight') ? 1 : 0);
    const freio = teclas.has('Space');

    const freioLuz = freio || (acel < 0 && drv.v > 0.5);
    if (freioLuz !== freioAtivo) {
      freioAtivo = freioLuz;
      malhaCarro?.pinta(corAtual, freioAtivo);
    }

    if (freio) drv.v *= Math.exp(-6 * dt);
    else if (acel !== 0) drv.v = THREE.MathUtils.clamp(drv.v + acel * 14 * dt, -14, 34);
    else drv.v *= Math.exp(-1.4 * dt);

    drv.steer += (vira - drv.steer) * Math.min(1, dt * 10);
    const taxaCurva = (drv.v / Math.max(2, f.eixo * 2)) * Math.tan(drv.steer * 0.48);
    drv.yaw += taxaCurva * dt;
    drv.x = THREE.MathUtils.clamp(drv.x + Math.sin(drv.yaw) * drv.v * dt, -155, 155);
    drv.z = THREE.MathUtils.clamp(drv.z + Math.cos(drv.yaw) * drv.v * dt, -155, 155);

    veiculoRaiz.position.set(drv.x, 0, drv.z);
    veiculoRaiz.rotation.set(0, drv.yaw, 0);

    // Sombra do sol acompanha o carro
    sol.target.position.set(drv.x, 0, drv.z);
    sol.position.set(drv.x + 16, 22, drv.z + 14);

    // Câmera perseguindo o carro
    const dist = Math.max(5.5, f.comp * 1.45);
    camAlvo.set(drv.x - Math.sin(drv.yaw) * dist, Math.max(2.1, f.alt * 1.6), drv.z - Math.cos(drv.yaw) * dist);
    lookAlvo.set(drv.x + Math.sin(drv.yaw) * 3, f.alt * 0.55, drv.z + Math.cos(drv.yaw) * 3);
    camera.position.lerp(camAlvo, 1 - Math.exp(-7 * dt));
    camera.lookAt(lookAlvo);

    vMs = drv.v;
    steer = drv.steer;
    atualizaHUD();
  } else {
    sol.target.position.set(0, 0, 0);
    controls.update();
  }

  // Gira e esterça todas as rodas reais
  giroRodas += (vMs / Math.max(0.15, f.roda)) * dt;
  const angEst = steer * 0.48;
  for (const r of rodasAtuais) {
    r.piv.rotation.y = r.frente ? angEst : 0;
    r.mesh.rotation.x = r.invertida ? -giroRodas : giroRodas;
  }

  if (danoAtual?.temPendurada && malhaCarro) {
    malhaCarro.forma(danoAtual, agora * 0.001, Math.abs(vMs));
  }

  renderer.render(scene, camera);
}

requestAnimationFrame(loop);
