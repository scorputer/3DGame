import * as THREE from 'three';

export function applyBenthicAtmosphere(scene) {
  scene.fog = new THREE.FogExp2(0x03111c, 0.028);
  scene.background = new THREE.Color(0x020b14);
}
