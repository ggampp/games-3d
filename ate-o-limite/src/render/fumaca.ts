import * as THREE from 'three';

/** Um tufo de fumaça, poeira, fogo ou borrifo. `fogo` 1 soma luz em vez de cobrir. */
export interface Tufo { x: number; y: number; z: number; vx: number; vy: number; vz: number; g: number; arrasto: number; t: number; vida: number; r0: number; r1: number; c0: THREE.Color; c1: THREE.Color; a: number; fogo: number; rot: number; gira: number; tipo: number; chao: number }
const MAX = 480, LADO = 128;
/** Quantas vezes a fumaça pode cobrir a tela inteira. */
const TELAS = 5;

/** Quatro tufos desenhados por ruído: R = densidade, G e B = inclinação, para a luz dar volume. */
function desenho() {
  const h = (x: number, y: number, s: number) => { const v = Math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453; return v - Math.floor(v); };
  const ru = (x: number, y: number, s: number) => { const i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j, a = u * u * (3 - 2 * u), b = v * v * (3 - 2 * v); return (h(i, j, s) * (1 - a) + h(i + 1, j, s) * a) * (1 - b) + (h(i, j + 1, s) * (1 - a) + h(i + 1, j + 1, s) * a) * b; };
  const n = LADO * 2, D = new Float32Array(n * n), px = new Uint8Array(n * n * 4);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const s = (x >= LADO ? 1 : 0) + (y >= LADO ? 2 : 0), u = ((x % LADO) + 0.5) / LADO * 2 - 1, v = ((y % LADO) + 0.5) / LADO * 2 - 1;
    // Ruído dobrado no meio faz gomos arredondados, como fumaça de verdade.
    let f = 0, p = 0.52, q = 1.7; for (let o = 0; o < 5; o++) { f += p * (1 - Math.abs(ru(u * q + 9, v * q + 9, s * 13 + o) * 2 - 1)); p *= 0.52; q *= 2.1; }
    // A borda sai do ruído, não do círculo: a densidade cai com a distância e o ruído recorta.
    const r = Math.hypot(u, v); D[y * n + x] = Math.max(0, Math.min(1, ((f - 0.38) * 1.75 + 0.42 - r * 1.05) * Math.min(1, Math.max(0, (1 - r) * 4))));
  }
  const em = (x: number, y: number) => D[Math.max(0, Math.min(n - 1, y)) * n + Math.max(0, Math.min(n - 1, x))], b = (v: number) => Math.max(0, Math.min(255, 128 + v * 640));
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const k = (y * n + x) * 4; px[k] = D[y * n + x] * 255; px[k + 1] = b(em(x - 2, y) - em(x + 2, y)); px[k + 2] = b(em(x, y - 2) - em(x, y + 2)); px[k + 3] = 255; }
  const t = new THREE.DataTexture(px, n, n); t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.needsUpdate = true;
  return t;
}

/** Todos os tufos num desenho só: placas viradas para a câmera, de borda macia, que se desfazem com o tempo. */
export class Fumaca {
  m: THREE.Mesh; l: Tufo[] = [];
  private pos = new Float32Array(MAX * 4); private cor = new Float32Array(MAX * 4); private dad = new Float32Array(MAX * 4); private solo = new Float32Array(MAX);
  private g = new THREE.InstancedBufferGeometry(); private mat: THREE.ShaderMaterial; private C = new THREE.Color();

  constructor() {
    const g = this.g, at = (n: string, a: Float32Array, t: number) => g.setAttribute(n, new THREE.InstancedBufferAttribute(a, t).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('position', new THREE.Float32BufferAttribute(Array.from({ length: 8 }, (_, i) => [Math.cos(i * Math.PI / 4) * 0.98, Math.sin(i * Math.PI / 4) * 0.98, 0]).flat(), 3)); g.setIndex([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6, 0, 6, 7]); // oito lados: os cantos vazios de um quadrado também custam
    at('ip', this.pos, 4); at('ic', this.cor, 4); at('id', this.dad, 4); at('ig', this.solo, 1); g.instanceCount = 0;
    this.mat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, fog: true, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, blendSrcAlpha: THREE.OneFactor, blendDstAlpha: THREE.OneMinusSrcAlphaFactor,
      uniforms: { ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog), mapa: { value: desenho() }, luz: { value: new THREE.Color(1, 1, 1) } },
      vertexShader: `attribute vec4 ip, ic, id; attribute float ig; varying vec4 vC; varying vec2 vU, vRot; varying float vK, vF, vAlt, vPerto;
        #include <fog_pars_vertex>
        void main() { float s = sin(id.x), c = cos(id.x); vRot = vec2(s, c); vec2 p = vec2(position.x * c - position.y * s, position.x * s + position.y * c);
          vec3 dir = vec3(viewMatrix[0][0], viewMatrix[1][0], viewMatrix[2][0]), cima = vec3(viewMatrix[0][1], viewMatrix[1][1], viewMatrix[2][1]);
          vec3 w = ip.xyz + (dir * p.x + cima * p.y) * ip.w; vAlt = w.y - ig;
          vec4 mvPosition = viewMatrix * vec4(w, 1.0); gl_Position = projectionMatrix * mvPosition;
          vU = (position.xy * 0.485 + 0.5 + vec2(mod(id.w, 2.0), floor(id.w / 2.0))) * 0.5; vC = ic; vK = id.y; vF = id.z; vPerto = smoothstep(1.5, 5.0, -mvPosition.z);
          #include <fog_vertex>
        }`,
      fragmentShader: `uniform sampler2D mapa; uniform vec3 luz; varying vec4 vC; varying vec2 vU, vRot; varying float vK, vF, vAlt, vPerto;
        #include <common>
        #include <fog_pars_fragment>
        void main() { vec3 t = texture2D(mapa, vU).rgb; float corte = mix(0.0, 0.42, vK * vK), a = smoothstep(corte, corte + 0.62, t.r) * vC.a * vPerto * smoothstep(0.0, 0.45, vAlt);
          if (a < 0.004) discard;
          vec2 n = t.gb * 2.0 - 1.0; float alto = n.x * vRot.x + n.y * vRot.y;
          vec3 c = vC.rgb * mix(luz * clamp(0.8 + alto * 0.42 + (t.r - 0.5) * 0.22, 0.4, 1.25), mix(vec3(1.3, 0.75, 0.4), vec3(3.4, 2.9, 1.9), smoothstep(0.1, 0.75, t.r)), vF);
          gl_FragColor = vec4(c, 1.0);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
          #include <fog_fragment>
          gl_FragColor = vec4(gl_FragColor.rgb * a, a * (1.0 - vF * 0.85)); }`,
    });
    this.m = new THREE.Mesh(g, this.mat); this.m.frustumCulled = false; this.m.renderOrder = 4;
  }
  /** Cor da luz do ambiente: de noite a fumaça escurece. */
  ilumina(c: number) { this.mat.uniforms.luz.value.set(c); }
  poe(p: Tufo) { if (this.l.length >= MAX) this.l.shift(); this.l.push(p); }

  passo(dt: number, cam: THREE.Camera) {
    let n = 0;
    for (const p of this.l) {
      p.t += dt; if (p.t >= p.vida) continue;
      const f = Math.exp(-p.arrasto * dt); p.vx *= f; p.vz *= f; p.vy = p.vy * f + p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
      this.l[n++] = p;
    }
    this.l.length = n;
    // De longe para perto, senão os tufos se recortam.
    const e = cam.matrixWorld.elements, fundo = (p: Tufo) => (p.x - e[12]) * e[8] + (p.y - e[13]) * e[9] + (p.z - e[14]) * e[10];
    const ord = this.l.map((p) => ({ p, d: fundo(p) })).filter((o) => o.d < -1.5).sort((a, b) => a.d - b.d);
    // Muitos tufos grandes colados na câmera cobrem a tela várias vezes: passou da conta, saem alguns, os mais velhos primeiro.
    const raio = (p: Tufo) => { const k = p.t / p.vida; return p.r0 + (p.r1 - p.r0) * (1 - (1 - k) * (1 - k)); }, peso = (o: { p: Tufo; d: number }) => { const q = raio(o.p) / Math.max(2, -o.d); return Math.min(1.2, q * q * 3); };
    let soma = 0; for (const o of ord) soma += peso(o);
    if (soma > TELAS) { const velhos = [...ord].sort((a, b) => b.p.t / b.p.vida - a.p.t / a.p.vida); for (const o of velhos) { if (soma <= TELAS) break; const w = peso(o); if (w > 0.02) { soma -= w; o.p.t = o.p.vida; } } }
    n = 0;
    for (const { p } of ord) {
      if (p.t >= p.vida) continue;
      const i = n++, k = p.t / p.vida, r = raio(p), c = this.C.copy(p.c0).lerp(p.c1, Math.min(1, k * 3.2)), j = i * 4;
      this.pos[j] = p.x; this.pos[j + 1] = p.y; this.pos[j + 2] = p.z; this.pos[j + 3] = r;
      this.cor[j] = c.r; this.cor[j + 1] = c.g; this.cor[j + 2] = c.b; this.cor[j + 3] = p.a * Math.min(1, k * 14) * (1 - k * k);
      this.dad[j] = p.rot + p.gira * p.t; this.dad[j + 1] = k; this.dad[j + 2] = p.fogo * (1 - Math.min(1, k * 1.25)); this.dad[j + 3] = p.tipo; this.solo[i] = p.chao;
    }
    this.g.instanceCount = n; this.m.visible = n > 0;
    if (n) for (const a of ['ip', 'ic', 'id', 'ig']) this.g.attributes[a].needsUpdate = true;
  }
}
