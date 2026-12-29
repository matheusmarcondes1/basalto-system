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
     link pelo endereço dela. O da Vitalis passa a ser https://cliente.vitalisarquitetura.com/
     assim que o domínio voltar a responder (docs/operacao.md). */
  cliente: { basalto: 'https://cliente.basaltolabs.com/', vitalis: 'https://cliente.basaltolabs.com/' },
  ambiente: 'homologação',
  assinatura: 'Basalto Labs'
};
