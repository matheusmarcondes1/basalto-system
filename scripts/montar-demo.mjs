// Monta dist/demo: o app inteiro mais um Postgres no navegador, com as migrações e os dados inventados.
// Uso: node scripts/montar-demo.mjs   (precisa de "npm ci" em testes/)
import { cpSync, rmSync, mkdirSync, readFileSync, writeFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { gzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { copiarCliente } from './montar.mjs';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), p = (...x) => path.join(raiz, ...x), alvo = p('dist/demo');
rmSync(alvo, { recursive:true, force:true }); mkdirSync(alvo, { recursive:true });
cpSync(p('app'), alvo, { recursive:true }); rmSync(path.join(alvo, 'vendor/supabase-js-2.120.0.js'));
const pg = p('testes/node_modules/@electric-sql/pglite/dist'); mkdirSync(path.join(alvo, 'pglite'));
/* só o que o banco usa: o índice, os pedaços que ele importa e os binários */
const levar = new Set(['index.js']), ver = f => { for (const m of readFileSync(path.join(pg, f), 'utf8').matchAll(/(?:from|import)\s*\(?\s*["']\.\/([\w.-]+\.js)["']/g)) if (!levar.has(m[1])) { levar.add(m[1]); ver(m[1]); } }; ver('index.js');
for (const f of [...levar, ...readdirSync(pg).filter(f => /^(pglite|initdb)\.(wasm|data|js)$/.test(f))]) writeFileSync(path.join(alvo, 'pglite', f), f.endsWith('.js') ? readFileSync(path.join(pg, f), 'utf8').replace(/\n\/\/# sourceMappingURL=.*$/m, '') : readFileSync(path.join(pg, f)));
const sql = [p('testes/preludio.sql'), ...readdirSync(p('db')).filter(f => /^\d{4}_.*\.sql$/.test(f)).sort().map(f => p('db', f)), p('db/sementes/demo.sql')].map(f => readFileSync(f, 'utf8'));
mkdirSync(path.join(alvo, 'demo')); writeFileSync(path.join(alvo, 'demo/banco.js'), 'window.BANCO_DEMO=' + JSON.stringify(sql).replace(/<\//g, '<\\/') + ';');
writeFileSync(path.join(alvo, 'demo/arquivos.js'), `window.ARQUIVOS_DEMO="${gzipSync(readFileSync(path.join(pg, 'pglite.data')), { level:9 }).toString('base64')}";`); rmSync(path.join(alvo, 'pglite/pglite.data'));
cpSync(p('demo/motor-demo.js'), path.join(alvo, 'demo/motor-demo.js')); cpSync(p('supabase/functions/basalto-acesso/acesso.js'), path.join(alvo, 'demo/acesso.js'));
let h = readFileSync(path.join(alvo, 'index.html'), 'utf8');
h = h.replace(/<script src="vendor\/supabase[^>]*><\/script>\n?/, '').replace('<script src="nucleo/api.js">', '<script src="demo/motor-demo.js"></script>\n<script src="nucleo/api.js">')
  .replace(/<title>[^<]*<\/title>/, '<title>Sistema Basalto e Vitalis</title>\n<meta name="claude:search" content="Demonstração do sistema de gestão da Vitalis (arquitetura e engenharia em saúde) e da Basalto Labs (software), com um seletor de ambiente na logo. Traz funil comercial, propostas, projetos, processos em órgãos, entregas de software, chamados, financeiro, caixa e agenda. Todos os dados são inventados.">');
writeFileSync(path.join(alvo, 'index.html'), h);
/* a porta do cliente, com as peças comuns ao lado dela */
copiarCliente(path.join(alvo, 'cliente')); cpSync(p('demo/porta-demo.js'), path.join(alvo, 'cliente/porta-demo.js'));
const ic = path.join(alvo, 'cliente/index.html'); writeFileSync(ic, readFileSync(ic, 'utf8').replace('<script src="cliente.js">', '<script src="porta-demo.js"></script>\n<script src="cliente.js">'));
/* a mesma política de segurança do ar, com a única folga que o Postgres no navegador pede */
rmSync(path.join(alvo, 'cliente/_headers'), { force:true }); const cab = path.join(alvo, '_headers'); writeFileSync(cab, readFileSync(cab, 'utf8').replace("script-src 'self'", "script-src 'self' 'wasm-unsafe-eval'").replace(/connect-src [^;]*/, "connect-src 'self'; frame-src 'self'").replace("frame-ancestors 'none'", "frame-ancestors 'self'").replace(/^ *X-Frame-Options.*\n/m, ''));
/* ícones de instalação e estampas que a demonstração não mostra */
for (const d of ['marca', 'cliente/marca']) for (const m of ['basalto', 'vitalis']) for (const f of readdirSync(path.join(alvo, d, m))) if (/^(social|icon-.*)\.png$|^favicon\.ico$|^linhas-|cobogo-(clara|noite)/.test(f) || (d.startsWith('cliente') && f === 'apple-touch-icon.png')) rmSync(path.join(alvo, d, m, f));
let n = 0, b = 0; (function anda(d) { for (const f of readdirSync(d)) { const s = statSync(path.join(d, f)); s.isDirectory() ? anda(path.join(d, f)) : (n++, b += s.size); } })(alvo);
console.log(`dist/demo: ${n} arquivos, ${(b / 1048576).toFixed(1)} MB`);
