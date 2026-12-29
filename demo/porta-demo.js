/* Na demonstração, o banco mora na aba do sistema: a página do cliente pergunta a ela. */
window.PORTA_DEMO = (acao, codigo, dados) => new Promise((ok, erro) => {
  const c = new BroadcastChannel('basalto-demo'), id = Math.random(), t = setTimeout(() => { c.close(); erro(new Error('Deixe a demonstração do sistema aberta em outra aba e tente de novo.')); }, 6000);
  c.onmessage = ({ data:m }) => { if (m.id === id && !m.pede) { clearTimeout(t); c.close(); ok(m.r); } };
  c.postMessage({ pede:true, id, acao, codigo, dados });
});
