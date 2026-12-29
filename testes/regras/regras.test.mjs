// O que não pode entrar no repositório nem no banco. Rápido: roda antes dos outros.
import { test } from 'node:test'; import assert from 'node:assert/strict'; import { execFileSync } from 'node:child_process'; import { readFileSync } from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url'; import { mundo } from '../apoio.mjs';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const arquivos = execFileSync('git', ['ls-files', '-co', '--exclude-standard'], { cwd:raiz, encoding:'utf8' }).split('\n').filter(f => /\.(js|mjs|sql|html|css|md|json|yml|svg)$|_headers$/.test(f) && !/vendor\/|package-lock|regras\.test/.test(f));
const achar = (re, so = () => true) => arquivos.filter(so).flatMap(f => readFileSync(path.join(raiz, f), 'utf8').split('\n').flatMap((l, i) => re.test(l) ? [`${f}:${i + 1}`] : []));
test('nenhum endereço nem projeto de banco da NeuroDynamics', () => assert.deepEqual(achar(/neurodynamics\.(dev|com)|rxzmkyjttzzpwtodqkve/i), []));
test('nenhuma chave secreta', () => assert.deepEqual(achar(/sb_secret_[A-Za-z0-9]|service_role["' ]*[:=]|-----BEGIN [A-Z ]*PRIVATE KEY|eyJhbGciOi[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}/), []));
test('nenhum atalho para dado da vigilância sanitária', () => assert.deepEqual(achar(/importar_visa|visa_import|ignorar_impedimento/i), []));
test('nenhum código montado por texto no navegador', () => assert.deepEqual(achar(/\beval\(|new Function\(/, f => /^(app|cliente)\//.test(f)), []));
test('toda tabela com RLS e nenhuma função interna aberta', async () => {
  const { db } = await mundo();
  const { rows:[r] } = await db.query(`select (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'basalto' and c.relkind = 'r') tabelas,
    (select coalesce(array_agg(c.relname::text), '{}') from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'basalto' and c.relkind = 'r' and not c.relrowsecurity) sem_rls,
    (select coalesce(array_agg(p.proname::text), '{}') from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'basalto' and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))) abertas,
    has_function_privilege('anon', 'public.basalto_api(text,text,jsonb)', 'execute') anon_entra`);
  assert.ok(r.tabelas > 50); assert.deepEqual(r.sem_rls, []); assert.deepEqual(r.abertas, []); assert.equal(r.anon_entra, false);
});
