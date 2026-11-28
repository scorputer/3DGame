export function getTetherShaderColor(exchangeMode) {
  if (exchangeMode === 'cooperative_symbiosis') return 0x2cf5d8;
  if (exchangeMode === 'hybrid_chimerism') return 0xd966ff;
  return 0xff4422;
}
