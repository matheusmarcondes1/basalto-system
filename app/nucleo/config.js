/* ============================================================
   CONFIGURAÇÃO
   A chave é a publicável: ela só identifica o projeto. Quem decide o que
   cada pessoa vê é o banco, na porta basalto_api.
   ============================================================ */
const VERSAO = '0.1.0';
const CONFIG = {
  url: 'https://swcflnemmjnrvbqbrguw.supabase.co',
  chave: 'sb_publishable_cT0lJ0L1ZtXTy8XPsgFFRA_TfMb6YwA',
  /* A porta do cliente: outro aplicativo, no mesmo banco. Cada empresa manda o
     link pelo endereço dela. */
  cliente: { basalto: 'https://cliente.basaltolabs.com/', vitalis: 'https://cliente.vitalisarquitetura.com/' },
  /* O sistema mora num endereço só. As outras entradas mostram a tela de entrar com a marca
     da empresa e trazem a pessoa para cá (nucleo/passagem.js). */
  sistema: 'https://panorama.basaltolabs.com/',
  entradas: { vitalis: 'https://panorama.vitalisarquitetura.com/' },
  /* o endereço que o assistente usa (supabase/functions/basalto-mcp) */
  mcp: 'https://swcflnemmjnrvbqbrguw.supabase.co/functions/v1/basalto-mcp',
  ambiente: 'homologação',
  assinatura: 'Basalto Labs'
};
