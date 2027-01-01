// 후처리: 거리 기반 심도(미니어처 느낌) → 빛 번짐 → 색 보정
import * as THREE from 'three';
import { EffectComposer } from '../vendor/jsm/postprocessing/EffectComposer.js';
import { ShaderPass } from '../vendor/jsm/postprocessing/ShaderPass.js';
import { UnrealBloomPass } from '../vendor/jsm/postprocessing/UnrealBloomPass.js';

const VS = 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }';
export class Post {
  constructor(renderer, quality) {
    this.r = renderer;
    this.rt = new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: quality === 'low' ? 0 : 4, depthTexture: new THREE.DepthTexture(4, 4, THREE.UnsignedIntType) });
    this.composer = new EffectComposer(renderer, new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType }));
    this.dof = new ShaderPass(new THREE.ShaderMaterial({
      uniforms: { tScene: { value: this.rt.texture }, tDepth: { value: this.rt.depthTexture }, uPx: { value: new THREE.Vector2() }, uFocus: { value: 20 }, uNear: { value: 1 }, uFar: { value: 200 }, uMax: { value: 10 } },
      vertexShader: VS,
      fragmentShader: `
        varying vec2 vUv; uniform sampler2D tScene, tDepth; uniform vec2 uPx; uniform float uFocus, uNear, uFar, uMax;
        float dist(vec2 uv){ float z = texture2D(tDepth, uv).x * 2.0 - 1.0; return 2.0 * uNear * uFar / (uFar + uNear - z * (uFar - uNear)); }
        float coc(float d){ float e = abs(d - uFocus); float k = max(0.0, e - uFocus * 0.13) / d; return clamp(k * (d < uFocus ? 2.0 : 1.5), 0.0, 1.0) * uMax; }
        void main(){
          float cd = dist(vUv), cs = coc(cd); vec3 col = texture2D(tScene, vUv).rgb; float tot = 1.0, rad = 0.8, a = 0.0;
          for (int i = 0; i < ${quality === 'low' ? 22 : 44}; i++) {
            a += 2.39996; rad += ${quality === 'low' ? '0.9' : '0.45'} / rad;
            float pr = rad / ${quality === 'low' ? '6.3' : '6.35'} * uMax;
            vec2 uv = vUv + vec2(cos(a), sin(a)) * uPx * pr;
            vec3 s = min(texture2D(tScene, uv).rgb, vec3(4.0)); float sd = dist(uv), ss = coc(sd);
            if (sd > cd) ss = min(ss, cs * 2.0);
            col += mix(col / tot, s, smoothstep(pr - 0.7, pr + 0.7, ss)); tot += 1.0;
          }
          gl_FragColor = vec4(col / tot, 1.0);
        }` }));
    this.bloom = new UnrealBloomPass(new THREE.Vector2(4, 4), 0.3, 0.6, 0.95);
    this.grade = new ShaderPass(new THREE.ShaderMaterial({
      uniforms: { tDiffuse: { value: null }, uNight: { value: 0 }, uHurt: { value: 0 } },
      vertexShader: VS,
      fragmentShader: `
        varying vec2 vUv; uniform sampler2D tDiffuse; uniform float uNight, uHurt;
        void main(){
          vec3 c = texture2D(tDiffuse, vUv).rgb;
          c = c * (1.0 + c / 5.0) / (1.0 + c * 0.5);
          float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
          c = max(mix(vec3(l), c, mix(1.02, 0.85, uNight)), 0.0);
          c *= mix(vec3(0.95, 1.0, 1.09), vec3(1.05, 1.0, 0.92), smoothstep(0.02, 0.5, l));
          c = pow(min(c, vec3(1.0)), vec3(1.0 / 2.2)); c = mix(c, c * c * (3.0 - 2.0 * c), 0.62); c += vec3(0.0, 0.012, 0.02) * (1.0 - l);
          vec2 q = vUv - 0.5; float v = dot(q, q);
          c *= 1.0 - v * 0.3; c = mix(c, vec3(0.75, 0.06, 0.04), uHurt * smoothstep(0.1, 0.5, v) * 0.7);
          gl_FragColor = vec4(c, 1.0);
        }` }));
    this.composer.addPass(this.dof); this.composer.addPass(this.bloom); this.composer.addPass(this.grade);
  }
  resize(w, h, pr) {
    const W = Math.round(w * pr), H = Math.round(h * pr);
    this.rt.setSize(W, H); this.composer.setPixelRatio(pr); this.composer.setSize(w, h);
    this.dof.material.uniforms.uPx.value.set(1 / W, 1 / H); this.dof.material.uniforms.uMax.value = H / 72;
  }
  render(scene, camera, focus) {
    const u = this.dof.material.uniforms; u.uFocus.value = focus; u.uNear.value = camera.near; u.uFar.value = camera.far;
    this.r.setRenderTarget(this.rt); this.r.render(scene, camera); this.r.setRenderTarget(null);
    this.composer.render();
  }
}
