import * as THREE from 'three';
import { aparelho, perfil } from '../core/aparelho.ts';
import { Blocos } from './blocos.ts';
import { BATIDA, Cena, CHEGADA, DERRUBADA } from './cenas.ts';
import { clamp, damp, dampAngle, lerp, rotate, wrap, type Quat, type V3 } from '../core/util.ts';
import type { Cidade } from '../city/cidade.ts';
import { TODOS } from '../drive/carros.ts';
import type { Evento, Mundo } from '../sim/mundo.ts';
import { CidadeMalha } from './cidadeMalha.ts';
import { Efeitos } from './efeitos.ts';
import { Frota, type VistaCarro } from './carros.ts';
import { Horizonte } from './horizonte.ts';
import { pintaEspuma } from './mar.ts';
import { ajustaSombra, carregaTexturas, estilo } from './texturas.ts';

export type Clima = 'tarde' | 'dia' | 'noite' | 'neblina';
const CLIMAS: Record<Clima, { topo: number; meio: number; baixo: number; sol: number; forca: number; ceu: number; chao: number; amb: number; perto: number; longe: number; alt: number; expo: number }> = {
  tarde: { topo: 0x3f8fd0, meio: 0x9fd3e6, baixo: 0xffd9a8, sol: 0xffe2b0, forca: 4.1, ceu: 0xbfe2f5, chao: 0xd9b48a, amb: 1.1, perto: 420, longe: 1900, alt: 0.88, expo: 1.02 },
  dia: { topo: 0x2f86d6, meio: 0x8ccdf0, baixo: 0xe6f3f2, sol: 0xfff6df, forca: 4.1, ceu: 0xcdeaff, chao: 0xc9bfa2, amb: 1.15, perto: 500, longe: 2200, alt: 1.3, expo: 1 },
  noite: { topo: 0x081226, meio: 0x1c2f55, baixo: 0x50467a, sol: 0x9fb8ff, forca: 0.75, ceu: 0x7d93d6, chao: 0x5a5480, amb: 2.1, perto: 260, longe: 1500, alt: 0.8, expo: 1.15 },
  neblina: { topo: 0xa9b8bd, meio: 0xc3ced0, baixo: 0xd3dbda, sol: 0xf2efe2, forca: 1.1, ceu: 0xdfe8ea, chao: 0xaab0a8, amb: 1.7, perto: 18, longe: 170, alt: 0.9, expo: 0.95 },
};

/** Meio lado, em metros, do quadrado de chão com sombra do sol. */
const ALCANCE_SOMBRA = 105;

/** Guarda a pose anterior de tudo que se mexe, para desenhar entre dois passos da simulação. */
export class Poses {
  private a = new Map<number, number[]>(); private b = new Map<number, number[]>();
  private p: V3 = [0, 0, 0]; private q: Quat = [0, 0, 0, 1];
  guarda(w: Mundo) {
    const t = this.a; this.a = this.b; this.b = t; t.clear();
    for (const c of [w.jogador, ...w.rivais]) if (!c.batido && !c.fora) { const q = c.v.quat(this.q); t.set(c.id, [c.v.x, c.v.y, c.v.z, ...q]); }
    for (const l of [w.destrocos, w.pecas]) for (const d of l.values()) t.set(d.id, [...d.p, ...d.q]);
    for (const u of w.traf.unidades) t.set(u.id, [u.x, u.y, u.z, u.yaw]);
  }
  esquece(id: number) { this.a.delete(id); this.b.delete(id); }
  le(id: number, k: number): { p: V3; q: Quat } | null {
    const b = this.b.get(id); if (!b) return null;
    const a = this.a.get(id) ?? b, { p, q } = this;
    if (Math.abs(a[0] - b[0]) + Math.abs(a[2] - b[2]) > 8) { p[0] = b[0]; p[1] = b[1]; p[2] = b[2]; for (let i = 0; i < 4; i++) q[i] = b[3 + i]; return { p, q }; }
    for (let i = 0; i < 3; i++) p[i] = lerp(a[i], b[i], k);
    const s = a[3] * b[3] + a[4] * b[4] + a[5] * b[5] + a[6] * b[6] < 0 ? -1 : 1; let n = 0;
    for (let i = 0; i < 4; i++) { q[i] = lerp(a[3 + i] * s, b[3 + i], k); n += q[i] * q[i]; }
    n = Math.sqrt(n); for (let i = 0; i < 4; i++) q[i] /= n;
    return { p, q };
  }
}

const N_SETAS = 14;

export class Palco {
  r: THREE.WebGLRenderer; cena = new THREE.Scene(); cam = new THREE.PerspectiveCamera(62, 1, 0.25, 5200);
  cidade: CidadeMalha; frota = new Frota(); fx = new Efeitos(); poses = new Poses();
  private sol = new THREE.DirectionalLight(0xffffff, 2.5); private amb = new THREE.HemisphereLight(0xffffff, 0xffffff, 1);
  private ceu: THREE.Mesh; private matCeu: THREE.ShaderMaterial; private farol = new THREE.SpotLight(0xfff0cf, 0, 75, 0.52, 0.6, 1.1); private alvoFarol = new THREE.Object3D();
  private horizonte: Horizonte; clima: Clima = 'tarde'; private dirSol = new THREE.Vector3(0, 1, 0);
  private fachos: THREE.InstancedMesh | null = null;
  // câmera
  private cy = 0; private cd = 7; private treme = 0; tremor = 1; private fov = 62; modo = 0; private orb = 0; private alto = 0; private cp = new THREE.Vector3(); private olho = new THREE.Vector3(); private novo = true;
  // qualidade
  escalaRes = 1; private qualidade: 'auto' | 'alta' | 'baixa' = 'auto'; private lento = 0; private sombreia = true; private folga = 0;
  /** Distância de visão, de 1 para menos: o último recurso de um aparelho fraco. */
  private longe = perfil.longe;

  constructor(canvas: HTMLCanvasElement, cid: Cidade) {
    this.r = new THREE.WebGLRenderer({ canvas, antialias: perfil.liso, powerPreference: 'high-performance' });
    // Celular e TV tomam a placa de volta quando o jogo sai da frente. O progresso já está guardado: começar de novo é o certo.
    if (aparelho !== 'pc') canvas.addEventListener('webglcontextrestored', () => location.reload());
    this.r.debug.checkShaderErrors = import.meta.env.DEV; // conferir erro de desenho obriga a esperar a placa
    this.r.toneMapping = THREE.ACESFilmicToneMapping; this.r.info.autoReset = true;
    ajustaSombra(); void carregaTexturas(); pintaEspuma(this.r); if (aparelho === 'pc') canvas.addEventListener('webglcontextrestored', () => pintaEspuma(this.r)); this.r.shadowMap.enabled = true; this.r.shadowMap.type = THREE.PCFShadowMap;
    const S = this.sol.shadow, sc = S.camera; this.sol.castShadow = true; S.mapSize.set(1536, 1536); S.radius = 1; S.bias = -0.0006; S.normalBias = 0.12; S.intensity = 0.72;
    sc.left = sc.bottom = -ALCANCE_SOMBRA; sc.right = sc.top = ALCANCE_SOMBRA; sc.near = 1; sc.far = 520; sc.updateProjectionMatrix();
    this.cidade = new CidadeMalha(cid);
    this.matCeu = new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, uniforms: { topo: { value: new THREE.Color() }, meio: { value: new THREE.Color() }, baixo: { value: new THREE.Color() }, sol: { value: new THREE.Vector3() }, cs: { value: new THREE.Color() }, estrela: { value: 0 }, nuvem: { value: 1 }, t: { value: 0 } },
      vertexShader: 'varying vec3 d; void main(){ d=position; vec4 p=projectionMatrix*mat4(mat3(modelViewMatrix))*vec4(position,1.); gl_Position=p.xyww; }',
      fragmentShader: `varying vec3 d; uniform vec3 topo,meio,baixo,sol,cs; uniform float estrela,nuvem,t;
        float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5); }
        float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y); }
        void main(){ vec3 v=normalize(d); float y=max(v.y,0.); vec3 c=mix(baixo,meio,smoothstep(0.,.2,y)); c=mix(c,topo,smoothstep(.15,.75,y));
          float s=dot(v,sol); c+=cs*(smoothstep(.9975,.9985,s)*1.3+pow(max(s,0.),22.)*.34);
          if(v.y>.03){ vec2 p=v.xz/(v.y+.14)*1.5+t*.004; float q=n(p)*.6+n(p*2.3)*.3+n(p*5.)*.1; float m=smoothstep(.56,.62,q)*smoothstep(.03,.16,v.y)*nuvem; c=mix(c,mix(vec3(1.),cs,.25)*(.92+.12*smoothstep(.6,.8,q)),m*.85);
            c+=estrela*step(.9975,h(floor(v.xz/(v.y+.3)*170.)))*.8; }
          gl_FragColor=vec4(c,1.);
          #include <colorspace_fragment>
        }` });
    this.ceu = new THREE.Mesh(new THREE.SphereGeometry(100, 24, 16), this.matCeu); this.ceu.frustumCulled = false; this.ceu.renderOrder = 50; // por último entre os opacos: só pinta onde a cidade não cobriu
    this.farol.target = this.alvoFarol; this.horizonte = new Horizonte(cid);
    this.cena.add(this.ceu, this.horizonte.malha, this.sol, this.sol.target, this.amb, this.cidade.raiz, this.frota.raiz, this.fx.raiz, this.farol, this.alvoFarol, this.cam, this.setas);
    this.cena.fog = new THREE.Fog(0xffffff, 400, 2000);
    this.muda('tarde');
    const cab = () => { const w = innerWidth, h = innerHeight; this.r.setPixelRatio(Math.min(devicePixelRatio, aparelho === 'pc' ? 1.5 : 3, Math.sqrt(perfil.pontos / Math.max(1, w * h))) * this.escalaRes); this.r.setSize(w, h, false); this.cam.aspect = w / h; this.cam.updateProjectionMatrix(); };
    addEventListener('resize', cab); this.ajusta = cab; cab();
  }
  private ajusta: () => void;
  /** Vídeo pede tamanho par, que não mude no meio, e 720 linhas: em 1080p o vídeo integrado não codifica a tempo. */
  grava(sim: boolean) { if (!sim) { this.ajusta(); return; } this.r.setPixelRatio(1); const k = Math.min(1, 1280 / innerWidth); this.r.setSize((innerWidth * k) & ~1, (innerHeight * k) & ~1, false); }

  muda(c: Clima) {
    this.clima = c;
    const q = CLIMAS[c], dir = this.pintaCeu(this.matCeu, c);
    this.sol.color.set(q.sol); this.sol.intensity = q.forca; this.dirSol.copy(dir); this.sol.castShadow = c !== 'neblina' && this.sombreia; this.sol.shadow.intensity = c === 'noite' ? 0.5 : 0.78;
    estilo(c, this.sol.color, q.forca); this.amb.color.set(q.ceu); this.amb.groundColor.set(q.chao); this.amb.intensity = q.amb;
    const f = this.cena.fog as THREE.Fog; f.color.set(q.baixo); const L = c === 'neblina' ? 1 : this.longe; f.near = q.perto * L; f.far = q.longe * L;
    this.horizonte.ambiente(q.baixo, dir, c === 'noite' ? 0.22 : 1, c === 'neblina' ? 1 : 0);
    this.r.toneMappingExposure = q.expo; this.cidade.alcance = Math.min(1700, q.longe) * L;
    this.cidade.ambiente(c === 'noite', new THREE.Color(q.baixo), q.perto * L, q.longe * 1.25 * L, q, dir, c === 'neblina');
    this.farol.intensity = c === 'noite' ? 260 : c === 'neblina' ? 60 : 0; this.farol.visible = this.farol.intensity > 0; // apagado, ainda custaria conta em cada ponto da tela
    this.fx.fumo.ilumina(({ tarde: 0xfff0dc, dia: 0xffffff, noite: 0x7480a8, neblina: 0xe4e8e6 } as const)[c]);
    // Reflexo barato na lataria: o próprio céu. Cada clima é feito uma vez só.
    this.cena.environment = this.reflexo(c); this.cena.environmentIntensity = c === 'noite' ? 0.5 : 0.55;
  }
  private pintaCeu(m: THREE.ShaderMaterial, c: Clima) {
    const q = CLIMAS[c], u = m.uniforms, dir = new THREE.Vector3(0.62, q.alt, 0.46).normalize();
    u.topo.value.set(q.topo); u.meio.value.set(q.meio); u.baixo.value.set(q.baixo); u.cs.value.set(q.sol); u.sol.value.copy(dir); u.estrela.value = c === 'noite' ? 1 : 0; u.nuvem.value = c === 'neblina' ? 0 : c === 'noite' ? 0.18 : 1; return dir;
  }
  private reflexos = new Map<Clima, THREE.Texture>();
  private reflexo(c: Clima) {
    let e = this.reflexos.get(c); if (e) return e;
    const pm = new THREE.PMREMGenerator(this.r), s = new THREE.Scene(), m = this.matCeu.clone(); m.depthWrite = false; this.pintaCeu(m, c); s.add(new THREE.Mesh(new THREE.SphereGeometry(10, 16, 12), m)); e = pm.fromScene(s, 0.02).texture; this.reflexos.set(c, e); pm.dispose(); m.dispose(); return e;
  }
  /**
   * Prepara a placa de vídeo antes de alguém ver: sem isto, a primeira largada, a primeira batida, a primeira noite e a primeira neblina
   * paravam o jogo de 0,1 a 0,5 s cada. Prepara com e sem sombra, com e sem farol, que é o que muda de um clima para outro.
   */
  async ensaia(fi: number, tinta: number) {
    const g = new THREE.Group(), cor = (m: THREE.InstancedMesh) => { m.setColorAt(0, new THREE.Color()); return m; }, caixa = new THREE.BoxGeometry(0.01, 0.01, 0.01);
    caixa.setAttribute('color', new THREE.BufferAttribute(new Float32Array(caixa.attributes.position.count * 3), 3));
    for (const c of Object.keys(CLIMAS) as Clima[]) this.reflexo(c);
    // Semáforo, letreiros e fachos são feitos de novo a toda hora: estes exemplares ficam na cena, escondidos, e o preparo não se perde.
    this.frota.ensaia(fi, tinta); g.add(new THREE.Mesh(caixa, new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })), new THREE.Mesh(caixa, new THREE.MeshBasicMaterial({ toneMapped: false })), new THREE.Mesh(new THREE.PlaneGeometry(0.01, 0.01), new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(document.createElement('canvas')), toneMapped: false })), cor(new THREE.InstancedMesh(caixa, new THREE.MeshBasicMaterial({ transparent: true, opacity: 0.42, depthWrite: false, side: THREE.DoubleSide, fog: false, toneMapped: false }), 1)));
    g.visible = false; this.cena.add(g);
    // Tudo de uma vez e antes de mostrar: preparar aos poucos, com o jogo já andando, atrasa os quadros em vez de poupar.
    const S = this.sol, F = this.farol, com = (sombra: boolean, farol: boolean) => { const a = S.castShadow, b = F.visible; S.castShadow = sombra && this.sombreia; F.visible = farol; const p = this.r.compileAsync(this.cena, this.cam); S.castShadow = a; F.visible = b; return p; };
    await Promise.all([com(true, false), com(true, true), com(false, true), com(false, false)]);
  }

  define(q: 'auto' | 'alta' | 'baixa') { this.qualidade = q; this.escalaRes = q === 'baixa' ? 0.65 : 1; this.sombreia = q === 'alta' || (q === 'auto' && perfil.sombra); this.sol.castShadow = this.sombreia && this.clima !== 'neblina'; this.fx.intenso = q === 'baixa' ? 0.6 : 1; this.ajusta(); }
  /** Se os quadros caírem, a resolução cai antes dos efeitos. */
  mede(dt: number) {
    if (this.qualidade !== 'auto' || document.hidden || dt > 0.2) return;
    this.lento = damp(this.lento, dt > 1.2 / perfil.qps ? 1 : 0, 1.6, dt); this.folga = dt < 1 / (perfil.qps * 0.95) ? this.folga + dt : Math.max(0, this.folga - dt * 3);
    // Resolução já no mínimo e ainda lento: a sombra do sol sai.
    if (this.lento > 0.75 && this.escalaRes <= perfil.minimo && this.sombreia) { this.sombreia = this.sol.castShadow = false; this.lento = 0; }
    else if (this.lento > 0.75 && this.escalaRes <= perfil.minimo && aparelho !== 'pc' && this.longe > 0.45) { this.longe = Math.max(0.45, this.longe - 0.1); this.lento = 0; this.muda(this.clima); }
    if (this.lento > 0.75 && this.escalaRes > perfil.minimo) { this.escalaRes = Math.max(perfil.minimo, this.escalaRes - 0.12); this.lento = 0; this.folga = 0; this.ajusta(); }
    else if (this.folga > 14 && this.escalaRes < 1) { this.escalaRes = Math.min(1, this.escalaRes + 0.08); this.folga = 0; this.ajusta(); }
  }

  /** Fachos de luz das missões. */
  marcos(l: { x: number; y: number; z: number; cor: string }[]) {
    this.fachos?.removeFromParent(); this.fachos?.dispose();
    if (!l.length) { this.fachos = null; return; }
    const g = new THREE.CylinderGeometry(1.6, 2.4, 60, 10, 1, true).translate(0, 30, 0), m = new THREE.InstancedMesh(g, new THREE.MeshBasicMaterial({ transparent: true, opacity: 0.42, depthWrite: false, side: THREE.DoubleSide, fog: false, toneMapped: false }), l.length), M = new THREE.Matrix4(), c = new THREE.Color();
    l.forEach((p, i) => { m.setMatrixAt(i, M.makeTranslation(p.x, p.y, p.z)); m.setColorAt(i, c.set(p.cor)); }); m.frustumCulled = false; m.renderOrder = 3;
    this.fachos = m; this.cena.add(m);
  }

  /** Setas pintadas na pista, mostrando o caminho marcado no mapa. São compridas, como as de verdade, porque a câmera as vê quase de lado. */
  trilho(l: { x: number; y: number; z: number; yaw: number; sobe: number; tam: number }[]) {
    const m = this.setas; m.visible = l.length > 0; if (!l.length) return;
    m.count = Math.min(l.length, N_SETAS);
    const M = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), p = new THREE.Vector3(), t = new THREE.Vector3();
    for (let i = 0; i < m.count; i++) { const a = l[i]; m.setMatrixAt(i, M.compose(p.set(a.x, a.y + 0.17, a.z), q.setFromEuler(e.set(-a.sobe, a.yaw, 0, 'YXZ')), t.setScalar(a.tam))); }
    m.instanceMatrix.needsUpdate = true;
  }
  private setas = (() => {
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([0, 0, 4.6, 2.1, 0, -0.4, 2.1, 0, -4.6, 0, 0, 0.4, -2.1, 0, -0.4, -2.1, 0, -4.6], 3)); g.setIndex([0, 1, 3, 1, 2, 3, 0, 3, 4, 4, 3, 5]);
    const m = new THREE.InstancedMesh(g, new THREE.MeshBasicMaterial({ color: 0xff5fa2, transparent: true, opacity: 0.9, depthWrite: false, side: THREE.DoubleSide, toneMapped: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 }), N_SETAS); m.frustumCulled = false; m.visible = false; m.renderOrder = 2; return m;
  })();

  // ------------------------------------------------------------ mundo ao vivo
  /** `outros`: os carros das pessoas da sala. */
  carros(w: Mundo, k: number, freio: boolean, outros: readonly VistaCarro[] = []) {
    const F = this.frota, t = w.t;
    F.inicio();
    F.transito(w.traf.unidades.map((u) => { const p = this.poses.le(u.id, k); return p ? { ...u, x: p.p[0], y: p.p[1], z: p.p[2] } : u; }), t, this.cam.position);
    for (const c of [w.jogador, ...w.rivais]) {
      if (c.batido || c.fora) continue;
      const s = this.poses.le(c.id, k), p: V3 = s ? [...s.p] : [c.v.x, c.v.y, c.v.z], q = (s ? [...s.q] : c.v.quat()) as Quat, eu = c === w.jogador;
      F.carro({ id: c.id, fi: c.fi, cor: c.cor, p, q, dano: c.dano, vira: c.v.volante, giro: c.v.rodas, v: c.v.v, freio: eu ? freio : false }, t);
      F.chao(p[0], c.v.chao.y, p[2], c.v.yaw, c.fi, p[1] - c.v.chao.y);
      if (eu && this.modo === 2 && !w.jogador.batido) F.some(c.id);
      // Rival colado na câmera não pode tapar a pista.
      if (!eu && Math.hypot(p[0] - this.cam.position.x, p[1] + 0.8 - this.cam.position.y, p[2] - this.cam.position.z) < c.f.comp * 0.62) F.some(c.id);
    }
    for (const o of outros) { const y = this.chaoDe(o.p); F.carro(o, t); F.chao(o.p[0], y, o.p[2], Math.atan2(2 * (o.q[0] * o.q[2] + o.q[3] * o.q[1]), 1 - 2 * (o.q[0] ** 2 + o.q[1] ** 2)), o.fi, o.p[1] - y); if (Math.hypot(o.p[0] - this.cam.position.x, o.p[1] + 0.8 - this.cam.position.y, o.p[2] - this.cam.position.z) < TODOS[o.fi].comp * 0.62) F.some(o.id); }
    for (const d of w.destrocos.values()) { const s = this.poses.le(d.id, k); F.carro({ id: d.id, fi: d.fi, cor: d.cor, p: s ? [...s.p] : d.p, q: (s ? [...s.q] : d.q) as Quat, dano: d.dano, vira: 0, giro: 0, v: 20, freio: false }, t); F.chao(d.p[0], this.chaoDe(d.p), d.p[2], 0, d.fi, d.p[1] - this.chaoDe(d.p)); }
    for (const p of w.pecas.values()) { const s = this.poses.le(p.id, k); F.peca({ id: p.id, fi: p.fi, cor: p.cor, peca: p.peca, p: s ? [...s.p] : p.p, q: (s ? [...s.q] : p.q) as Quat }); }
    F.fim();
  }
  chaoDe: (p: V3) => number = (p) => p[1];

  /** Fogo do turbo e fumaça de pneu dos carros da sala. */
  rastrosDe(l: readonly (VistaCarro & { turbo: boolean; derrapa: boolean })[], dt: number) {
    for (const o of l) {
      if (!(o.turbo || o.derrapa) || Math.abs(o.p[0] - this.cam.position.x) + Math.abs(o.p[2] - this.cam.position.z) > 220) continue; const f = TODOS[o.fi], frente = rotate(o.q, [0, 0, o.v]);
      for (const i of [-1, 1]) if (o.turbo) { const a = rotate(o.q, [i * f.larg * 0.28, 0.34, -f.comp / 2 - 0.1]); this.fx.chama([o.p[0] + a[0], o.p[1] + a[1], o.p[2] + a[2]], [frente[0] * 0.86, frente[1], frente[2] * 0.86]); } else { const a = rotate(o.q, [i * f.larg * 0.42, 0, -f.eixo]); for (let n = dt * 70; n > Math.random(); n--) this.fx.fumaPneu([o.p[0] + a[0], o.p[1] + a[1], o.p[2] + a[2]], false, frente); }
    }
  }

  /** Efeitos contínuos: pneu, turbo, fumaça de motor. */
  rastros(w: Mundo, dt: number, pose: V3) {
    for (const c of [w.jogador, ...w.rivais]) {
      const v = c.v, id = c.id * 4;
      if (c.batido || c.fora || Math.abs(v.x - pose[0]) + Math.abs(v.z - pose[2]) > 220) continue;
      const s = Math.sin(v.yaw), co = Math.cos(v.yaw), e = -v.f.eixo, l = v.f.larg * 0.42;
      for (const i of [-1, 1]) { const x = v.x + s * e + co * l * i, z = v.z + co * e - s * l * i; if (v.derrapando && v.noChao) { this.fx.marca(id + i, x, v.y, z, s, co); for (let n = dt * 70; n > Math.random(); n--) this.fx.fumaPneu([x, v.y, z], v.chao.tipo === 'terra', v.velocidade()); } else { this.fx.semMarca(id + i); if (v.noChao && v.chao.tipo === 'terra' && v.v > 12 && Math.random() < dt * 26) this.fx.fumaPneu([x, v.y, z], true, v.velocidade()); } }
      if (v.turboLigado) { const q = v.quat(), a = v.velocidade(); for (const i of [-1, 1]) { const o = rotate(q, [i * v.f.larg * 0.28, 0.34, -v.f.comp / 2 - 0.1]); this.fx.chama([v.x + o[0], v.y + o[1], v.z + o[2]], [a[0] * 0.86, a[1], a[2] * 0.86]); } }
      if (c.dano.total > 3.2 && Math.random() < dt * 16) { const o = rotate(v.quat(), [0, 0.6, v.f.comp * 0.36]); this.fx.fumaca([v.x + o[0], v.y + o[1], v.z + o[2]], c.dano.total > 5); }
    }
    for (const d of w.destrocos.values()) if (d.dano.total > 2.4 && Math.random() < dt * 13) this.fx.fumaca(d.p, d.pavio > 0 || d.dano.total > 5);
  }

  /** `corDe`: a tinta do carro, para os cacos saírem na cor certa. */
  acontece(ev: readonly Evento[], eu: number, foco: V3, corDe: (id: number) => { cor: number; v: V3 } | null = () => null) {
    const voa = (id: number, p: V3, f: number) => { const c = f > 8 ? corDe(id) : null; if (c) this.fx.cacos(p, c.cor, f, c.v); };
    for (const e of ev) switch (e.t) {
      case 'faisca': this.fx.faisca(e.p, e.n); break;
      case 'vidro': this.fx.vidro(e.p); break;
      case 'batida': this.fx.batida(e.p, e.f); voa(e.id, e.p, e.f); if (e.id === eu) this.sacode(0.7 + e.f * 0.02); break;
      case 'choque': if (e.c.f > 13) this.fx.batida(e.p, e.c.f * 0.5); voa(e.id, e.p, e.c.f * 0.7); if (e.id === eu) this.sacode(e.c.f * 0.016); break;
      case 'explosao': this.fx.explosao(e.p, e.r); this.sacode(1.5 / (1 + Math.hypot(e.p[0] - foco[0], e.p[2] - foco[2]) / 25)); break;
      case 'agua': this.fx.agua(e.p); break;
      case 'mureta': this.fx.objeto('conteiner', e.p, [0, 3, 0]); this.cidade.escondeMureta(e.id); break;
      case 'objeto': this.fx.objeto(e.o.tipo, e.p, e.v); this.cidade.esconde(e.o.id); break;
      case 'carga': this.fx.carga(e.p, e.v, e.q); break;
      case 'quique': this.fx.batida(e.p, 14); break;
      case 'pouso': if (e.f > 2) this.sacode(e.f * 0.03); break;
      default:
    }
  }
  sacode(q: number) { this.treme = Math.min(1.8, this.treme + q); }

  // ------------------------------------------------------------ semáforo da largada
  private semaf: { g: THREE.Group; luz: THREE.MeshBasicMaterial[]; p: V3; yaw: number } | null = null;
  /** Pendura um semáforo na frente do carro, ou tira o que houver. */
  semaforo(p: V3 | null, yaw = 0) {
    if (this.semaf) { this.semaf.g.removeFromParent(); this.semaf.g.traverse((o) => { if (o instanceof THREE.Mesh) o.geometry.dispose(); }); this.semaf = null; }
    if (!p) return;
    const b = new Blocos(), g = new THREE.Group(), luz = [0, 1, 2].map(() => new THREE.MeshBasicMaterial({ toneMapped: false }));
    b.cilindro(-7.6, -1, 0, 0.2, 0.14, 7.9, 0x3f4650, 8); b.caixa(-3.7, 6.55, 0, 7.8, 0.18, 0.18, 0x3f4650); b.caixa(0, 6.3, 0, 0.12, 0.4, 0.12, 0x3f4650);
    b.caixa(0, 3.75, 0, 1.15, 2.6, 0.5, 0x15191e, 0, 0, 0x20262d, 1, 0, 0, 1); b.caixa(0, 3.65, 0.02, 1.4, 2.8, 0.08, 0xffc400, 0, 0, 0xffc400, 1, 0, 0, 1);
    luz.forEach((m, i) => { const y = 5.9 - i * 0.82; b.caixa(0, y + 0.3, -0.42, 0.78, 0.07, 0.4, 0x15191e); const l = new THREE.Mesh(new THREE.CircleGeometry(0.31, 20), m); l.position.set(0, y, -0.262); l.rotation.y = Math.PI; g.add(l); });
    g.add(new THREE.Mesh(b.geo(), new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })));
    g.position.set(...p); g.rotation.y = yaw; this.cena.add(g); this.semaf = { g, luz, p, yaw }; this.acende(-1);
  }
  /** 0 vermelho, 1 amarelo, 2 verde. */
  acende(n: number) { this.semaf?.luz.forEach((m, i) => m.color.set(i === n ? [0xff3322, 0xffc21f, 0x2bff7a][i] : [0x3a0f0c, 0x3a2c08, 0x0b3018][i])); }
  /** Plano fechado no semáforo, chegando devagar. `t`: segundos desde que abriu. */
  olhaSemaforo(t: number) { const s = this.semaf; if (!s) return; const a = Math.sin(s.yaw), c = Math.cos(s.yaw), d = 6.6 - t * 0.9, l = 1.9; this.fixa([s.p[0] - a * d + c * l, s.p[1] + 3.1, s.p[2] - c * d - a * l], [s.p[0], s.p[1] + 5, s.p[2]], 40); this.cam.rotateZ(0.09); }

  // ------------------------------------------------------------ câmeras
  corta() { this.novo = true; }
  /** Cena no lugar da câmera de trás: a derrubada do rival, a sua batida ou a chegada. */
  private filme: { cena: Cena; id: number; tipo: string } | null = null; private batida = -1; conduz = false;
  filma(cid: Cidade, tipo: 'derrubada' | 'chegada' | null, id = -1, rumo = 0) { this.filme = tipo ? { cena: new Cena(cid, tipo === 'derrubada' ? DERRUBADA : CHEGADA, rumo), id, tipo } : null; if (!tipo) this.novo = true; }
  get filmando() { return !!this.filme; }
  camera(w: Mundo, k: number, dt: number, atras: boolean, cid: Cidade) {
    const j = w.jogador, C = this.cam, v = j.v;
    // Na sua batida a câmera mostra vários ângulos, até você começar a conduzir os destroços.
    if (j.batido && w.modo === 'normal' && !this.conduz) { if (this.batida !== j.id) { this.batida = j.id; this.filme = { cena: new Cena(cid, BATIDA, v.rumo), id: j.id, tipo: 'batida' }; } }
    else if (this.batida >= 0) { this.batida = -1; if (this.filme?.tipo === 'batida') { this.filme = null; this.novo = true; } }
    if (this.filme) {
      const id = this.filme.id, c = [j, ...w.rivais].find((q) => q.id === id), s = this.poses.le(id, k), p: V3 = s ? [...s.p] : w.destrocos.get(id)?.p ?? (c ? [c.v.x, c.v.y, c.v.z] : [v.x, v.y, v.z]);
      const f = this.filme.cena.passo(p, dt), a = f.corte ? 1 : 1 - Math.exp(-14 * dt);
      this.cp.set(...f.pos); this.olho.set(lerp(this.olho.x, p[0], a), lerp(this.olho.y, p[1] + 0.6, a), lerp(this.olho.z, p[2], a)); this.fov = f.fov;
      this.treme = damp(this.treme, 0, 5.5, dt); const r = () => (Math.random() - 0.5) * this.treme * 0.25 * this.tremor;
      C.position.set(this.cp.x + r(), this.cp.y + r(), this.cp.z + r()); C.up.set(0, 1, 0); C.lookAt(this.olho); if (Math.abs(C.fov - this.fov) > 0.05) { C.fov = this.fov; C.updateProjectionMatrix(); }
      this.novo = true; return;
    }
    if (j.batido) {
      const d = w.destrocos.get(j.id), s = d && this.poses.le(j.id, k), p = s ? s.p : [v.x, v.y, v.z];
      this.orb += dt * 0.32;
      const lado = this.cy + 0.7 + this.orb, dist = w.modo === 'normal' ? 9.5 : 14, h = w.modo === 'normal' ? 3 : 5.5;
      this.olho.set(p[0], p[1] + 0.7, p[2]);
      let x = p[0] - Math.sin(lado) * dist, z = p[2] - Math.cos(lado) * dist;
      const li = cid.alcance(p[0], p[2], x, z, p[1] + 1.5); if (li < 1) { x = lerp(p[0], x, li * 0.88); z = lerp(p[2], z, li * 0.88); }
      const y = Math.max(p[1] + h, cid.chao(x, z, p[1] + 3).y + 1);
      const a = this.novo ? 1 : 1 - Math.exp(-6 * dt);
      this.cp.x = lerp(this.cp.x, x, a); this.cp.y = lerp(this.cp.y, y, a); this.cp.z = lerp(this.cp.z, z, a);
      this.fov = damp(this.fov, 58, 6, dt);
    } else {
      this.orb = 0;
      const s = this.poses.le(j.id, k), p = s ? s.p : [v.x, v.y, v.z], vel = clamp(Math.abs(v.v) / 85, 0, 1.1), alvo = v.rumo + wrap(v.desvio) * (v.noChao ? 0.28 : 0.1);
      this.cy = this.novo ? alvo : dampAngle(this.cy, alvo, 7.5, dt);
      const y = this.cy + (atras ? Math.PI : 0), g = v.f.comp > 7 ? 1.7 : 1, longe = this.modo === 1 ? 1.45 : 1;
      this.cd = damp(this.cd, (6.5 + vel * 1.2 + (v.turboLigado ? 1.3 : 0)) * g * longe, 5, dt);
      this.alto = damp(this.alto, p[1], v.noChao ? 18 : 9, dt); if (this.novo || Math.abs(this.alto - p[1]) > 5) this.alto = p[1];
      if (this.modo === 2) {
        const q = rotate(s ? s.q : v.quat(), [0, v.f.alt * 0.86, v.f.comp * 0.12]), f = rotate(s ? s.q : v.quat(), [0, v.f.alt * 0.8, atras ? -10 : 10]);
        this.cp.set(p[0] + q[0], p[1] + q[1], p[2] + q[2]); this.olho.set(p[0] + f[0], p[1] + f[1], p[2] + f[2]);
      } else {
        let x = p[0] - Math.sin(y) * this.cd, z = p[2] - Math.cos(y) * this.cd;
        const li = cid.alcance(p[0], p[2], x, z, p[1] + 1.5); if (li < 1) { x = lerp(p[0], x, li * 0.88); z = lerp(p[2], z, li * 0.88); }
        let h = this.alto + (2.55 - vel * 0.35) * g * (longe > 1 ? 1.4 : 1);
        const c = cid.chao(x, z, p[1] + 1.4).y + 0.7; if (h < c && c < p[1] + 5) h = c;
        this.cp.set(x, h, z);
        this.olho.set(p[0] + Math.sin(y) * 7, this.alto + 1.05 * g, p[2] + Math.cos(y) * 7);
      }
      this.fov = damp(this.fov, 60 + vel * 10 + (v.turboLigado ? 13 : 0), 5, dt);
    }
    this.novo = false;
    this.treme = damp(this.treme, 0, 5.5, dt);
    const vibra = (this.treme * 0.5 + (j.batido ? 0 : (v.turboLigado ? 0.035 : 0) + clamp(v.v / 90 - 0.55, 0, 0.5) * 0.05)) * this.tremor, r = () => (Math.random() - 0.5) * vibra;
    C.position.set(this.cp.x + r(), this.cp.y + r(), this.cp.z + r());
    C.lookAt(this.olho); C.rotateZ(j.batido ? 0 : clamp(v.volante * 0.03 * (v.v / 60), -0.05, 0.05) + r() * 0.1);
    if (Math.abs(C.fov - this.fov) > 0.05) { C.fov = this.fov; C.updateProjectionMatrix(); }
    if (this.farol.intensity > 0) { const f = rotate(v.quat(), [0, 0.7, v.f.comp / 2]), a = rotate(v.quat(), [0, -1.2, 30]); this.farol.position.set(v.x + f[0], v.y + f[1], v.z + f[2]); this.alvoFarol.position.set(v.x + a[0], v.y + a[1], v.z + a[2]); }
  }
  /** Câmera parada em um ponto, olhando para outro (menu, garagem, replay). */
  fixa(p: V3, o: V3, fov: number) { this.cam.position.set(...p); this.cam.up.set(0, 1, 0); this.cam.lookAt(...o); if (Math.abs(this.cam.fov - fov) > 0.05) { this.cam.fov = this.fov = fov; this.cam.updateProjectionMatrix(); } this.novo = true; }

  /** Leva o mapa de sombra para a frente da câmera, em saltos de um ponto do mapa para a borda não tremer. */
  private sombra() {
    const c = this.cam.position, f = this.cam.getWorldDirection(this.fr), h = Math.hypot(f.x, f.z) || 1, d = this.dirSol, S = this.sol.shadow, p = (2 * ALCANCE_SOMBRA) / S.mapSize.x;
    const x = c.x + (f.x / h) * ALCANCE_SOMBRA * 0.62, z = c.z + (f.z / h) * ALCANCE_SOMBRA * 0.62, y = Math.max(0, c.y - 3);
    // Eixos do mapa vistos do sol; arredonda ao longo deles.
    const rx = d.z, rz = -d.x, n = Math.hypot(rx, rz) || 1, ux = rx / n, uz = rz / n, vx = -uz * d.y, vz = ux * d.y, vy = uz * d.x - ux * d.z;
    const a = x * ux + z * uz, b = x * vx + y * vy + z * vz, da = Math.round(a / p) * p - a, db = Math.round(b / p) * p - b;
    this.sol.target.position.set(x + ux * da + vx * db, y + vy * db, z + uz * da + vz * db);
    this.sol.position.copy(this.sol.target.position).addScaledVector(d, 260);
  }
  private fr = new THREE.Vector3();

  desenha(dt: number, t: number, vento: number) {
    this.matCeu.uniforms.t.value = t;
    this.cam.updateMatrixWorld();
    this.sombra();
    this.fx.passo(dt, this.cam, vento);
    this.cidade.atualiza(this.cam.position, t);
    this.r.render(this.cena, this.cam);
  }
}
export const nomeCarro = (fi: number) => TODOS[fi].nome;
