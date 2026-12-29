// Sobe um Postgres em memória com as migrações de verdade (as mesmas do Supabase).
import { PGlite } from '@electric-sql/pglite';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const migracoes = () => readdirSync(path.join(raiz, 'db')).filter(f => /^\d{4}_.*\.sql$/.test(f)).sort().map(f => [f, readFileSync(path.join(raiz, 'db', f), 'utf8')]);
export async function subir({ ate = '9999', demo = false } = {}) {
  const db = await PGlite.create();
  await db.exec(readFileSync(path.join(raiz, 'testes/preludio.sql'), 'utf8'));
  for (const [nome, sql] of migracoes()) {
    if (nome.slice(0, 4) > ate) break;
    try { await db.exec(sql); } catch (e) { throw onde(e, nome, sql); }
  }
  if (demo) { const s = readFileSync(path.join(raiz, 'db/sementes/demo.sql'), 'utf8'); try { await db.exec(s); } catch (e) { throw onde(e, 'demo.sql', s); } }
  return db;
}
function onde(e, nome, sql) {
  const p = Number(e.position || 0); const linha = p ? sql.slice(0, p).split('\n').length : '?';
  return new Error(`${nome}:${linha} ${e.message}${e.where ? '\n  em ' + e.where : ''}${e.detail ? '\n  ' + e.detail : ''}${e.hint ? '\n  ' + e.hint : ''}`);
}
// chama a porta como uma pessoa (papel authenticated, com o token dela)
export function pessoa(db, uid, { client_id } = {}) {
  const claims = JSON.stringify({ sub: uid, role: 'authenticated', ...(client_id ? { client_id } : {}) });
  return async (acao, empresa, dados = {}) => db.transaction(async tx => {
    await tx.query(`select set_config('request.jwt.claims', $1, true)`, [claims]);
    await tx.exec('set local role authenticated');
    const r = await tx.query('select public.basalto_api($1,$2,$3::jsonb) r', [acao, empresa, JSON.stringify(dados)]);
    return r.rows[0].r;
  });
}
export function visitante(db) {
  return async (acao, token, dados = {}) => db.transaction(async tx => {
    await tx.exec('set local role anon');
    const r = await tx.query('select public.basalto_publico($1,$2,$3::jsonb) r', [acao, token, JSON.stringify(dados)]);
    return r.rows[0].r;
  });
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const t = Date.now();
  subir({ demo: process.argv.includes('--demo') }).then(async db => { console.log('migrações ok em', Date.now() - t, 'ms'); process.exit(0); }, e => { console.error(e.message); process.exit(1); });
}
