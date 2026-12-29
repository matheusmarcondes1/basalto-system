/* ============================================================
   PASSAGEM
   A Vitalis tem a tela de entrar no domínio dela; o sistema mora num só
   endereço. Quem entra por lá segue para cá já com a sessão. O navegador
   não divide sessão entre domínios, então ela vai no endereço, trancada:
     1. a entrada manda para cá; aqui nasce um par de chaves, só desta aba;
     2. volta para a entrada com a chave pública, e a pessoa entra;
     3. a sessão vem fechada com essa chave, e só esta aba a abre.
   Link copiado, histórico e link forjado por outra pessoa não servem.
   Os endereços são os de config.js: nenhum vem da barra do navegador.
   ============================================================ */
const ENTRADA = Object.keys(CONFIG.entradas).find(m => new URL(CONFIG.entradas[m]).origin === location.origin) || null;
const PASSAGEM = {
  guardada:'bs.passagem', chave:null, veioDe:null, falhou:false,
  b64: b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''),
  un: s => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0)),
  curva:{ name:'ECDH', namedCurve:'P-256' },
  publica(s) { return crypto.subtle.importKey('raw', this.un(s), this.curva, false, []); },
  segredo(minha, dela, uso) { return crypto.subtle.deriveKey({ name:'ECDH', public:dela }, minha, { name:'AES-GCM', length:256 }, false, [uso]); },
  limpar: h => history.replaceState(null, '', location.pathname + (h || '')),
  /* no sistema: cria o par e devolve a pessoa para a entrada. Sem isso, ela entra por aqui mesmo */
  async pedir(marca) {
    try { const k = await crypto.subtle.generateKey(this.curva, true, ['deriveKey']); sessionStorage.setItem(this.guardada, JSON.stringify(await crypto.subtle.exportKey('jwk', k.privateKey))); location.replace(`${CONFIG.entradas[marca]}#chave=${this.b64(await crypto.subtle.exportKey('raw', k.publicKey))}`); return true; }
    catch (e) { console.error(e); this.limpar(`#/${marca}`); return false; }
  },
  /* na entrada: fecha a sessão e segue para o sistema */
  async levar(s) {
    try { location.replace(`${CONFIG.sistema}#passagem=${ENTRADA}.${await this.fechar(s)}`); } catch (e) { console.error(e); throw new Error('Não foi possível seguir para o sistema. Recarregue a página e entre de novo.'); }
    return new Promise(() => {}); // o botão fica ocupado até a página trocar
  },
  async fechar({ access_token, refresh_token }) {
    const k = await crypto.subtle.generateKey(this.curva, false, ['deriveKey']), iv = crypto.getRandomValues(new Uint8Array(12)), chave = await this.segredo(k.privateKey, await this.publica(this.chave), 'encrypt');
    const c = await crypto.subtle.encrypt({ name:'AES-GCM', iv }, chave, new TextEncoder().encode(JSON.stringify({ access_token, refresh_token })));
    return [await crypto.subtle.exportKey('raw', k.publicKey), iv, c].map(this.b64).join('.');
  },
  /* no sistema: abre a sessão que chegou. A chave vale uma vez */
  async abrir(carta) {
    const jwk = sessionStorage.getItem(this.guardada); sessionStorage.removeItem(this.guardada); if (!jwk) throw new Error('esta aba não pediu a passagem');
    const [dela, iv, c] = carta.split('.'), minha = await crypto.subtle.importKey('jwk', JSON.parse(jwk), this.curva, false, ['deriveKey']);
    return JSON.parse(new TextDecoder().decode(await crypto.subtle.decrypt({ name:'AES-GCM', iv:this.un(iv) }, await this.segredo(minha, await this.publica(dela), 'decrypt'), this.un(c))));
  },
  /* antes de tudo. true: a página já está indo para o outro endereço */
  comecar() {
    const [, nome, valor] = location.hash.match(/^#(chave|entrada|passagem)=(.+)$/) || [];
    if (ENTRADA) { if (nome !== 'chave') { location.replace(`${CONFIG.sistema}#entrada=${ENTRADA}`); return true; } this.chave = valor; this.limpar(); return false; }
    const marca = valor?.split('.')[0]; if (!nome || nome === 'chave' || !Object.hasOwn(CONFIG.entradas, marca)) return false;
    this.veioDe = marca; if (nome === 'passagem') this.carta = valor.slice(marca.length + 1); this.limpar(`#/${marca}`); return false;
  }
};
const SAINDO = PASSAGEM.comecar();
