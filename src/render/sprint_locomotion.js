export function updateSprintVisuals(creatureRig, locoResult, hudDrawer) {
  const { sprint_active, current_energy, exhausted } = locoResult;
  creatureRig.gaitSpeedMultiplier = sprint_active ? 1.85 : exhausted ? 0.65 : 1.0;
  if (creatureRig.wakeTrailMaterial) {
    creatureRig.wakeTrailMaterial.uniforms.uIntensity.value = sprint_active ? 1.0 : 0.15;
  }
  hudDrawer.updateStaminaMeter({
    ratio: current_energy / 100.0,
    exhausted,
    pulseWarning: exhausted || current_energy < 20.0,
  });
}
