export function formatComGizmo(profile) {
  return {
    com: profile.com,
    cob: profile.center_of_buoyancy,
    buoyantState: profile.net_buoyant_force_n > 0.2 ? 'positive' : profile.net_buoyant_force_n < -0.2 ? 'negative' : 'neutral',
  };
}
