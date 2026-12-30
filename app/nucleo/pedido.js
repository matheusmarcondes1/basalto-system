/* O servidor de contas manda a pessoa para /oauth/consent com o número do pedido.
   Esta página só o leva para o sistema, onde ela entra e decide. */
(() => { const id = new URLSearchParams(location.search).get('authorization_id') || ''; location.replace(new URL('../../' + (/^[\w-]{8,128}$/.test(id) ? '#autorizar=' + id : ''), location.origin + location.pathname.replace(/\/?(index\.html)?$/, '/'))); })();
