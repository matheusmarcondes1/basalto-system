/* o tema escolhido vale antes de a página pintar, sem piscar */
(function () {
  var t = 'claro', x; try { t = localStorage.getItem('nd.tema') || t; x = localStorage.getItem('nd.texto'); } catch (e) { /* sem armazenamento: vale o padrão */ }
  if (t === 'sistema') t = matchMedia('(prefers-color-scheme: dark)').matches ? 'escuro' : 'claro';
  document.documentElement.dataset.tema = t; if (x) document.documentElement.dataset.texto = x;
})();
