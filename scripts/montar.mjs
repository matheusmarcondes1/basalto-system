// Monta o que vai ao ar: dist/sistema (sócias e equipe) e dist/cliente (porta do cliente).
// São dois endereços e um banco só. Uso: node scripts/montar.mjs
import { cpSync, rmSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), p = (...x) => path.join(raiz, ...x);
/* da casa do sistema, a porta do cliente leva só o que desenha a página: nenhuma tela interna */
const COMUNS = ['ui', 'css', 'marca', 'nucleo/config.js', 'nucleo/apoio.js', 'nucleo/marca.js', 'nucleo/papel.js'];
export function copiarCliente(alvo) { mkdirSync(alvo, { recursive:true }); cpSync(p('cliente'), alvo, { recursive:true }); for (const c of COMUNS) cpSync(p('app', c), path.join(alvo, c), { recursive:true }); }
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  for (const d of ['dist/sistema', 'dist/cliente']) rmSync(p(d), { recursive:true, force:true });
  cpSync(p('app'), p('dist/sistema'), { recursive:true }); copiarCliente(p('dist/cliente')); console.log('dist/sistema e dist/cliente prontos');
}
