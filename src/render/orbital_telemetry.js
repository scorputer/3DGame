export function computeOrbitalTrajectory(altitudeKm, velocityKmS) {
  const mu = 398600.4418;
  const r = 6371.0 + Math.max(0, altitudeKm);
  const specificEnergy = (velocityKmS * velocityKmS) / 2.0 - mu / r;
  return {
    regime: specificEnergy >= 0 ? 'hyperbolic_escape' : altitudeKm >= 160 ? 'stable_orbit' : 'suborbital_arc',
    specificEnergy: Number(specificEnergy.toFixed(3)),
  };
}
