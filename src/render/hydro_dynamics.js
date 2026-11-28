import * as THREE from 'three';

export function stepHydroDynamics(bodyState, profile, currentVelocity, dt) {
  const relVel = new THREE.Vector3().subVectors(bodyState.velocity, currentVelocity);
  const speedSq = relVel.lengthSq();
  const dragMag = 0.5 * 1.035 * profile.frontal_drag_coeff * speedSq;
  const dragForce = speedSq > 1e-6
    ? relVel.clone().normalize().multiplyScalar(-dragMag)
    : new THREE.Vector3();

  const netForce = new THREE.Vector3(
    bodyState.thrust.x + dragForce.x,
    bodyState.thrust.y + dragForce.y + profile.net_buoyant_force_n * 0.02,
    bodyState.thrust.z + dragForce.z
  );

  const invMass = 1.0 / Math.max(profile.total_mass_kg, 0.1);
  bodyState.velocity.addScaledVector(netForce, invMass * dt);
  bodyState.position.addScaledVector(bodyState.velocity, dt);

  const stiffness = Math.max(0.5, profile.pitch_righting_arm_m * 4.0);
  bodyState.pitch += -bodyState.pitch * stiffness * dt;
  bodyState.pitch = THREE.MathUtils.clamp(bodyState.pitch, -0.65, 0.65);
}
