// Céu, sol, lua, névoa e água ao longo do dia.

import * as THREE from 'three';
import { clamp, lerp } from '../../core/math';

interface Key {
  h: number;
  top: number;
  low: number;
  sun: number;
  si: number;
  hemi: number;
  ground: number;
  hi: number;
  exposure: number;
}
// Paleta de diorama: manhãs claras, tarde dourada, noite azul que ainda deixa ver.
const KEYS: Key[] = [
  { h: 0, top: 0x0b1533, low: 0x22345e, sun: 0x9db8ff, si: 0.75, hemi: 0x5b75b8, ground: 0x1d2433, hi: 0.95, exposure: 1.05 },
  { h: 4.8, top: 0x0f1c40, low: 0x35466e, sun: 0x9db8ff, si: 0.7, hemi: 0x5b75b8, ground: 0x1d2433, hi: 0.95, exposure: 1.05 },
  { h: 6, top: 0x486fa8, low: 0xf0b48c, sun: 0xffa060, si: 1.6, hemi: 0xa9b4d6, ground: 0x5a4a3c, hi: 1.1, exposure: 1.02 },
  { h: 7.6, top: 0x3f86cf, low: 0xe6e0cc, sun: 0xffd9a4, si: 2.9, hemi: 0xc9dcf0, ground: 0x8a7a58, hi: 1.35, exposure: 1 },
  { h: 12, top: 0x2f7ccb, low: 0xc2dff0, sun: 0xfff1d8, si: 3.3, hemi: 0xd8e8f6, ground: 0x94845f, hi: 1.45, exposure: 0.98 },
  { h: 15.5, top: 0x3a80c6, low: 0xe9e2cc, sun: 0xffe2b0, si: 3.2, hemi: 0xd2e0ee, ground: 0x94825c, hi: 1.35, exposure: 0.99 },
  { h: 17.4, top: 0x4c74ae, low: 0xffc58c, sun: 0xffb066, si: 2.9, hemi: 0xc4c6d6, ground: 0x8a7050, hi: 1.55, exposure: 1.02 },
  { h: 18.7, top: 0x2d4378, low: 0xe07a58, sun: 0xff7a48, si: 1.2, hemi: 0x8c94c4, ground: 0x4a3a3a, hi: 1.0, exposure: 1.05 },
  { h: 20, top: 0x0f1c40, low: 0x35466e, sun: 0x9db8ff, si: 0.7, hemi: 0x5b75b8, ground: 0x1d2433, hi: 0.95, exposure: 1.05 },
  { h: 24, top: 0x0b1533, low: 0x22345e, sun: 0x9db8ff, si: 0.75, hemi: 0x5b75b8, ground: 0x1d2433, hi: 0.95, exposure: 1.05 },
];

export class Sky {
  readonly sun = new THREE.DirectionalLight(0xffffff, 3);
  readonly hemi = new THREE.HemisphereLight(0xffffff, 0x888888, 1);
  readonly fog = new THREE.Fog(0xd9e8ee, 900, 7600);
  readonly dir = new THREE.Vector3(0.4, 0.7, -0.4).normalize();
  readonly dome: THREE.Mesh;
  readonly water: THREE.Mesh;
  hour = 9;
  night = 0;
  exposure = 1;
  /** 0 limpo a 1 chuva. */
  rain = 0;
  private u = {
    uTop: { value: new THREE.Color() }, uLow: { value: new THREE.Color() }, uSun: { value: new THREE.Color() }, uDir: { value: this.dir },
    uNight: { value: 0 }, uTime: { value: 0 }, uCloud: { value: 0.45 },
  };
  private wu: Record<string, THREE.IUniform>;

  constructor(scene: THREE.Scene) {
    this.dome = new THREE.Mesh(
      new THREE.SphereGeometry(1, 32, 20),
      new THREE.ShaderMaterial({
        side: THREE.BackSide, depthWrite: false, uniforms: this.u,
        vertexShader: 'varying vec3 vD; void main(){ vD = normalize(position); vec4 p = projectionMatrix * vec4(mat3(viewMatrix) * position * 100.0, 1.0); gl_Position = vec4(p.xy, p.w * 0.99999, p.w); }',
        fragmentShader: `
          uniform vec3 uTop; uniform vec3 uLow; uniform vec3 uSun; uniform vec3 uDir; uniform float uNight; uniform float uTime; uniform float uCloud; varying vec3 vD;
          float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
          float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h2(i), h2(i+vec2(1,0)), f.x), mix(h2(i+vec2(0,1)), h2(i+vec2(1,1)), f.x), f.y); }
          void main(){
            vec3 d = normalize(vD);
            float t = pow(clamp(d.y * 1.25, 0.0, 1.0), 0.5);
            vec3 c = mix(uLow, uTop, t);
            float s = max(dot(d, uDir), 0.0);
            c += uSun * (pow(s, 900.0) * 3.0 + pow(s, 24.0) * 0.18 + pow(s, 5.0) * 0.1) * (1.0 - uNight * 0.6);
            if (d.y > 0.015) {
              vec2 p = d.xz / (d.y + 0.12) * 1.6 + vec2(uTime * 0.004, uTime * 0.0015);
              float f = n2(p) * 0.5 + n2(p * 2.1 + 3.7) * 0.28 + n2(p * 4.3 + 9.1) * 0.14 + n2(p * 8.7) * 0.08;
              float k = smoothstep(1.0 - uCloud, 1.32 - uCloud, f + 0.12) * smoothstep(0.015, 0.16, d.y);
              vec3 cc = mix(uLow * 1.02, vec3(1.0), 0.45) * (1.0 - uNight * 0.72) + uSun * pow(s, 6.0) * 0.16;
              c = mix(c, cc, k * 0.82);
              vec2 q = floor(d.xz / (d.y + 0.3) * 190.0);
              c += step(0.9965, h2(q)) * uNight * (1.0 - k) * (0.4 + 0.6 * h2(q + 5.0));
            }
            gl_FragColor = vec4(c, 1.0);
            #include <tonemapping_fragment>
            #include <colorspace_fragment>
          }`,
      }),
    );
    this.dome.frustumCulled = false;
    // Por último entre os opacos: só pinta o que sobrou de céu.
    this.dome.renderOrder = 10;
    this.sun.castShadow = true;
    this.sun.shadow.bias = -0.0005;
    this.sun.shadow.normalBias = 0.7;
    this.sun.shadow.camera.near = 10;
    this.sun.shadow.camera.far = 1600;
    scene.fog = this.fog;
    this.wu = THREE.UniformsUtils.merge([THREE.UniformsLib.fog, { uDeep: { value: new THREE.Color(0x1f6f78) }, uShine: { value: new THREE.Color() }, uSky: { value: new THREE.Color() }, uDir: { value: this.dir }, uTime: { value: 0 }, uLight: { value: 1 } }]);
    this.wu.uDir.value = this.dir;
    const geo = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
    this.water = new THREE.Mesh(
      geo,
      new THREE.ShaderMaterial({
        fog: true, transparent: true, uniforms: this.wu,
        vertexShader: `varying vec3 vP; #include <fog_pars_vertex>
          void main(){ vec4 w = modelMatrix * vec4(position, 1.0); vP = w.xyz; vec4 mvPosition = viewMatrix * w; gl_Position = projectionMatrix * mvPosition; #include <fog_vertex>
          }`.replace(/#include/g, '\n#include').replace(/<fog_vertex>/g, '<fog_vertex>\n'),
        fragmentShader: `
          uniform vec3 uDeep; uniform vec3 uShine; uniform vec3 uSky; uniform vec3 uDir; uniform float uTime; uniform float uLight; varying vec3 vP;
          #include <fog_pars_fragment>
          float h2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
          float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h2(i), h2(i+vec2(1,0)), f.x), mix(h2(i+vec2(0,1)), h2(i+vec2(1,1)), f.x), f.y); }
          void main(){
            vec3 V = cameraPosition - vP; float dist = length(V); V /= dist;
            float k = 1.0 / (1.0 + dist * 0.006);
            vec2 p = mat2(0.8, 0.6, -0.6, 0.8) * vP.xz * 0.11 + n2(vP.xz * 0.02) * 2.0;
            float e = 0.35;
            float a = n2(p + uTime * 0.22) + n2(p * 2.3 - uTime * 0.31) * 0.5;
            float bx = n2(p + vec2(e, 0.0) + uTime * 0.22) + n2((p + vec2(e, 0.0)) * 2.3 - uTime * 0.31) * 0.5;
            float bz = n2(p + vec2(0.0, e) + uTime * 0.22) + n2((p + vec2(0.0, e)) * 2.3 - uTime * 0.31) * 0.5;
            vec3 N = normalize(vec3((a - bx) * 0.3 * k, 1.0, (a - bz) * 0.3 * k));
            float fr = 0.04 + 0.8 * pow(1.0 - max(dot(N, V), 0.0), 4.0);
            vec3 c = uDeep * uLight * (0.92 + 0.1 * a);
            c = mix(c, uSky, clamp(fr, 0.0, 0.85));
            c += uShine * pow(max(dot(reflect(-V, N), uDir), 0.0), 160.0) * 1.3;
            gl_FragColor = vec4(c, 0.9);
            #include <tonemapping_fragment>
            #include <colorspace_fragment>
            #include <fog_fragment>
          }`,
      }),
    );
    this.water.renderOrder = 1;
    scene.add(this.dome, this.sun, this.sun.target, this.hemi, this.water);
  }

  set(hour: number, time: number): void {
    this.hour = hour;
    const h = ((hour % 24) + 24) % 24;
    let i = 0;
    while (i < KEYS.length - 2 && KEYS[i + 1].h <= h) i += 1;
    const a = KEYS[i];
    const b = KEYS[i + 1];
    const t = clamp((h - a.h) / (b.h - a.h), 0, 1);
    const mix = (out: THREE.Color, x: number, y: number): THREE.Color => out.setHex(x).lerp(TMP.setHex(y), t);
    mix(this.u.uTop.value, a.top, b.top);
    mix(this.u.uLow.value, a.low, b.low);
    mix(this.u.uSun.value, a.sun, b.sun);
    if (this.rain > 0) {
      GREY.setHex(0x8b98a2).multiplyScalar(lerp(1, 0.25, this.night));
      this.u.uTop.value.lerp(GREY, this.rain * 0.75);
      this.u.uLow.value.lerp(GREY, this.rain * 0.7);
    }
    this.night = clamp(h < 12 ? (6.3 - h) / 1.4 : (h - 18.1) / 1.4, 0, 1);
    this.u.uNight.value = this.night;
    this.u.uTime.value = time;
    this.u.uCloud.value = 0.33 + this.rain * 0.45;
    const day = h > 5.6 && h < 19;
    const ang = day ? ((h - 5.6) / 13.4) * Math.PI : ((h > 12 ? h - 19 : h + 5) / 10.6) * Math.PI;
    this.dir.set(Math.cos(ang) * 0.92, Math.max(0.14, Math.sin(ang) * 0.86), day ? -0.5 : 0.45).normalize();
    this.sun.color.copy(this.u.uSun.value);
    this.sun.intensity = lerp(a.si, b.si, t) * (1 - this.rain * 0.72);
    mix(this.hemi.color, a.hemi, b.hemi);
    mix(this.hemi.groundColor, a.ground, b.ground);
    this.hemi.intensity = lerp(a.hi, b.hi, t) * (1 - this.rain * 0.12);
    this.exposure = lerp(a.exposure, b.exposure, t);
    this.fog.color.copy(this.u.uLow.value);
    this.wu.uSky.value.copy(this.u.uLow.value).lerp(this.u.uTop.value, 0.45);
    this.wu.uShine.value.copy(this.u.uSun.value).multiplyScalar(1 - this.rain);
    this.wu.uLight.value = lerp(1, 0.26, this.night) * (1 - this.rain * 0.35);
    this.wu.uTime.value = time;
  }

  /** Sombra e água acompanham o foco, em degraus para não tremer. */
  follow(cam: THREE.Vector3, focus: THREE.Vector3, extent: number, far: number): void {
    const s = this.sun.shadow;
    const texel = (extent * 2) / s.mapSize.x;
    const snap = texel * 8;
    const x = Math.round(focus.x / snap) * snap;
    const y = Math.round(focus.y / 4) * 4;
    const z = Math.round(focus.z / snap) * snap;
    this.sun.target.position.set(x, y, z);
    this.sun.position.set(x + this.dir.x * 700, y + this.dir.y * 700, z + this.dir.z * 700);
    if (Math.abs(s.camera.right - extent) > 1) {
      s.camera.left = s.camera.bottom = -extent;
      s.camera.right = s.camera.top = extent;
      s.normalBias = clamp(extent / 260, 0.35, 2.4);
      s.camera.updateProjectionMatrix();
    }
    this.water.position.set(Math.round(cam.x / 100) * 100, 0, Math.round(cam.z / 100) * 100);
    this.water.scale.set(26000, 1, 26000);
    this.fog.near = lerp(far * 0.12, far * 0.05, this.rain);
    this.fog.far = lerp(far, far * 0.55, this.rain);
  }
}
const TMP = new THREE.Color();
const GREY = new THREE.Color();
