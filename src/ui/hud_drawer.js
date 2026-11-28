export function getHudBreakpointMode(viewportWidth) {
  return viewportWidth < 768 ? 'compact_drawer' : 'expanded_tri_tier';
}
