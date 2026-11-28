import * as THREE from 'three';

export function computeLimbTarget(limbRootWorld, terrainHeight, speed, phaseTime, limbIndex) {
  const clearance = limbRootWorld.y - terrainHeight;
  const sideSign = limbIndex % 2 === 0 ? 1 : -1;
  const gaitPhase = phaseTime * (3.2 + speed * 2.5) + limbIndex * 1.15;

  if (clearance <= 1.35) {
    const strideForward = Math.cos(gaitPhase) * Math.min(0.45, speed * 0.35);
    const stepLift = Math.max(0, Math.sin(gaitPhase)) * 0.22;
    return new THREE.Vector3(
      limbRootWorld.x + sideSign * 0.65,
      terrainHeight + stepLift,
      limbRootWorld.z + strideForward
    );
  }

  const strokeSweep = Math.sin(gaitPhase) * 0.55;
  const strokeFeather = Math.cos(gaitPhase) * 0.25;
  return new THREE.Vector3(
    limbRootWorld.x + sideSign * (0.75 + strokeFeather),
    limbRootWorld.y - 0.3 + strokeSweep * 0.4,
    limbRootWorld.z - 0.35 + strokeSweep
  );
}
