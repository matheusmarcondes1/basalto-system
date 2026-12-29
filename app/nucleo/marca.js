/* ============================================================
   MARCA E TEMA
   O que veste a página: logo, favicon, cores e o tema de cada empresa. A
   Vitalis abre no claro e a Basalto no escuro; quem trocar tem a escolha
   guardada para aquela empresa. Serve ao sistema e à página do cliente.
   ============================================================ */
const MARCAS = { vitalis:{ nome:'Vitalis', texto:'Arquitetura e Engenharia em Saúde', site:'vitalisarquitetura.com', tema:'claro' }, basalto:{ nome:'Basalto Labs', texto:'Software e tecnologia', site:'basaltolabs.com', tema:'escuro' } };
const guarda = (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch (e) { /* sem armazenamento: vale só agora */ } };
const lido = k => { try { return localStorage.getItem(k); } catch (e) { return null; } };
const logo = (marca, forma = 'logo-horizontal-pequeno') => `<img class="logo-c" src="marca/${marca}/${forma}-fundo-claro.svg" alt="${MARCAS[marca].nome}"><img class="logo-e" src="marca/${marca}/${forma}-fundo-escuro.svg" alt="">`;
const temaAtual = () => document.documentElement.dataset.tema === 'escuro' ? 'escuro' : 'claro';
function vestir(marca) {
  const r = document.documentElement; r.dataset.marca = marca; $('#fav').href = `marca/${marca}/favicon.svg`;
  aplicar(lido('bs.tema.' + marca) || MARCAS[marca].tema);
}
/* o tema vai na página, não no armazenamento comum: duas abas, uma em cada empresa, não se atrapalham */
function aplicar(t) {
  document.documentElement.dataset.temaFixo = t; NRO.aplicarTema(); document.dispatchEvent(new CustomEvent('nro:tema', { detail:t }));
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', getComputedStyle(document.documentElement).getPropertyValue('--fundo').trim());
}
const mudarTema = t => { guarda('bs.tema.' + document.documentElement.dataset.marca, t); aplicar(t); };
