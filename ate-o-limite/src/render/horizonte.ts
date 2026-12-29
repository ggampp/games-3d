import * as THREE from 'three';
import { bytes, type Cidade } from '../city/cidade.ts';

/** Os morros da baía vistos de longe, com o Cristo no alto do Corcovado. A cidade só é montada até 1,5 km; daí para a frente aparece isto, já na cor do horizonte. */
export class Horizonte {
  malha: THREE.Mesh; private mat: THREE.ShaderMaterial;
  constructor(cid: Cidade) {
    const { cel, nx, nz, h } = cid.mapa.longe, a = new Uint16Array(bytes(h).buffer), pos: number[] = [], bran: number[] = [];
    const H = (i: number, j: number) => a[j * nx + i], V = (i: number, j: number) => [cid.tx0 + i * cel, H(i, j), cid.tz0 + j * cel];
    const tri = (...p: number[][]) => { for (const q of p) { pos.push(...q); bran.push(0); } };
    let cume = [0, 0];
    for (let j = 0; j < nz - 1; j++) for (let i = 0; i < nx - 1; i++) {
      if (Math.hypot(cid.tx0 + i * cel + 9970, cid.tz0 + j * cel - 7486) < 420 && H(i, j) > H(cume[0], cume[1])) cume = [i, j];
      if (Math.max(H(i, j), H(i + 1, j), H(i, j + 1), H(i + 1, j + 1)) < 26) continue;
      tri(V(i, j), V(i, j + 1), V(i + 1, j)); tri(V(i + 1, j), V(i, j + 1), V(i + 1, j + 1));
    }
    // O Cristo, de braços abertos para a baía; maior que o de verdade, para ser visto da ponte.
    const [x, y, z] = V(cume[0], cume[1]), cx = (l: number, b: number, w: number, t: number) => { // caixa virada para leste
      const P = (e: number, k: number, d: number) => [x + d, y + k, z + e], q = [P(l - w / 2, b, 6), P(l + w / 2, b, 6), P(l + w / 2, t, 6), P(l - w / 2, t, 6), P(l - w / 2, b, -6), P(l + w / 2, b, -6), P(l + w / 2, t, -6), P(l - w / 2, t, -6)];
      for (const [e, f, g, i] of [[0, 1, 2, 3], [5, 4, 7, 6], [1, 5, 6, 2], [4, 0, 3, 7], [3, 2, 6, 7]]) for (const v of [e, f, g, e, g, i]) { pos.push(...q[v]); bran.push(1); }
    };
    cx(0, -20, 34, 22); cx(0, 22, 24, 134); cx(0, 134, 14, 156); cx(0, 110, 136, 128);
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('branco', new THREE.Float32BufferAttribute(bran, 1)); g.computeVertexNormals();
    this.mat = new THREE.ShaderMaterial({ side: THREE.DoubleSide, uniforms: { baixo: { value: new THREE.Color() }, sol: { value: new THREE.Vector3() }, luz: { value: 1 }, some: { value: 0 } },
      vertexShader: 'attribute float branco; varying float b,d,h; varying vec3 n; void main(){ b=branco; n=normal; h=position.y; vec4 v=viewMatrix*vec4(position,1.); d=length(v.xyz); vec4 p=projectionMatrix*v; p.z=p.w*(.99992+.00006*clamp(d/20000.,0.,1.)); gl_Position=p; }',
      fragmentShader: `varying float b,d,h; varying vec3 n; uniform vec3 baixo,sol; uniform float luz,some;
        void main(){ if(d<1500.) discard; float k=.62+.38*max(dot(normalize(n),sol),0.); vec3 c=mix(mix(vec3(.16,.30,.22),vec3(.36,.37,.35),smoothstep(250.,620.,h)),vec3(1.),b)*mix(k,1.,b)*luz;
          float f=mix(.5,.86,smoothstep(1800.,11500.,d))*mix(1.,.3,b)*mix(1.,.86,smoothstep(0.,500.,h)); gl_FragColor=vec4(mix(c,baixo,max(f,some)),1.);
          #include <colorspace_fragment>
        }` });
    this.malha = new THREE.Mesh(g, this.mat); this.malha.frustumCulled = false; this.malha.matrixAutoUpdate = false; this.malha.renderOrder = 49;
  }
  ambiente(baixo: number, sol: THREE.Vector3, luz: number, some: number) { const u = this.mat.uniforms; u.baixo.value.set(baixo); u.sol.value.copy(sol); u.luz.value = luz; u.some.value = some; }
}
