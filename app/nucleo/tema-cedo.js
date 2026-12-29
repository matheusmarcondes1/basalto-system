/* a marca e o tema valem antes de a página pintar, sem piscar */
(function () {
  var r = document.documentElement, m = ENTRADA || (location.hash.match(/^#\/(vitalis|basalto)/) || [])[1], t;
  try { m = m || localStorage.getItem('bs.ambiente'); if (m !== 'vitalis') m = 'basalto'; t = localStorage.getItem('bs.tema.' + m); } catch (e) { m = m || 'basalto'; }
  t = t || (m === 'vitalis' ? 'claro' : 'escuro'); r.dataset.marca = m; r.dataset.temaFixo = t;
  r.dataset.tema = t === 'sistema' ? (matchMedia('(prefers-color-scheme: dark)').matches ? 'escuro' : 'claro') : t;
})();
