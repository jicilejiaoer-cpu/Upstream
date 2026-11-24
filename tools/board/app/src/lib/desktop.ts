export const windowKind =
  window.qsDesktop && new URLSearchParams(window.location.search).get('window') === 'mini' ? 'mini' : 'main';
