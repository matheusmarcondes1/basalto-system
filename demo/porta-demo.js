/* Na demonstração, o banco mora na aba do sistema: a página do cliente pergunta a ela. */
window.PORTA_DEMO = (acao, codigo, dados) => new Promise((ok, erro) => {
  /* aberta dentro da demonstração: fala direto com a página que a contém */
  if (parent !== window) { const id = Math.random(), t = setTimeout(() => erro(new Error('A demonstração não respondeu.')), 6000); addEventListener('message', function ouve({ source, data:m }) { if (source !== parent || m?.id !== id) return; removeEventListener('message', ouve); clearTimeout(t); ok(m.r); }); return parent.postMessage({ porta:'basalto-demo', id, acao, codigo, dados }, '*'); }
  const c = new BroadcastChannel('basalto-demo'), id = Math.random(), t = setTimeout(() => { c.close(); erro(new Error('Deixe a demonstração do sistema aberta em outra aba e tente de novo.')); }, 6000);
  c.onmessage = ({ data:m }) => { if (m.id === id && !m.pede) { clearTimeout(t); c.close(); ok(m.r); } };
  c.postMessage({ pede:true, id, acao, codigo, dados });
});
