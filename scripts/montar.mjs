// Monta o que vai ao ar: dist/sistema (sócias e equipe) e dist/cliente (porta do cliente).
// São dois endereços e um banco só. Uso: node scripts/montar.mjs
import { cpSync, rmSync, mkdirSync, readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), p = (...x) => path.join(raiz, ...x);
/* da casa do sistema, a porta do cliente leva só o que desenha a página: nenhuma tela interna */
const COMUNS = ['ui', 'css', 'marca', 'nucleo/config.js', 'nucleo/apoio.js', 'nucleo/marca.js', 'nucleo/papel.js'];
export function copiarCliente(alvo) { mkdirSync(alvo, { recursive:true }); cpSync(p('cliente'), alvo, { recursive:true }); for (const c of COMUNS) cpSync(p('app', c), path.join(alvo, c), { recursive:true }); }
/* cada publicação ganha um carimbo no endereço dos arquivos: o domínio manda o navegador guardar por horas, e sem isso a tela velha se mistura com a nova */
export function carimbar(alvo) {
  const h = createHash('sha256'); for (const f of readdirSync(alvo, { recursive:true, withFileTypes:true }).filter(f => f.isFile()).map(f => path.relative(alvo, path.join(f.parentPath, f.name))).sort()) h.update(f).update(readFileSync(path.join(alvo, f)));
  const v = h.digest('hex').slice(0, 10), i = path.join(alvo, 'index.html');
  writeFileSync(i, readFileSync(i, 'utf8').replace('<html ', `<html data-versao="${v}" `).replace(/(<(?:script|link)\b[^>]*?(?:src|href)="[^"?:]+\.(?:js|css))"/g, `$1?v=${v}"`)); return v;
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  for (const d of ['dist/sistema', 'dist/cliente']) rmSync(p(d), { recursive:true, force:true });
  cpSync(p('app'), p('dist/sistema'), { recursive:true }); copiarCliente(p('dist/cliente')); console.log(`dist/sistema (${carimbar(p('dist/sistema'))}) e dist/cliente (${carimbar(p('dist/cliente'))}) prontos`);
}
