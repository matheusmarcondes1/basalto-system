// O que não pode entrar no repositório nem no banco. Rápido: roda antes dos outros.
import { test } from 'node:test'; import assert from 'node:assert/strict'; import { execFileSync } from 'node:child_process'; import { readFileSync, readdirSync } from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url'; import { mundo } from '../apoio.mjs';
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
test('nenhum nome global repetido entre os arquivos do app', () => {
  // scripts clássicos dividem o mesmo escopo: um const repetido impede a segunda tela de carregar
  const pasta = d => readdirSync(new URL(`../../app/${d}/`, import.meta.url)).filter(f => f.endsWith('.js')).map(f => `${d}/${f}`), donos = {};
  for (const f of [...pasta('nucleo'), ...pasta('telas'), ...pasta('dados')]) {
    const fonte = readFileSync(new URL('../../app/' + f, import.meta.url), 'utf8');
    for (const l of fonte.split('\n')) {
      const fn = /^(?:async )?function\*? ([\w$]+)/.exec(l); if (fn) (donos[fn[1]] ||= []).push(f);
      if (!/^(const|let|class) /.test(l)) continue;
      // nomes no nível de fora da declaração, com ou sem vírgula
      let nivel = 0, aspas = '', nome = true; const cru = l.replace(/^(const|let|class) /, '');
      for (let i = 0; i < cru.length; i++) { const c = cru[i];
        if (aspas) { if (c === '\\') i++; else if (c === aspas) aspas = ''; continue; }
        if (nome && nivel === 0) { const m = /^\s*([\w$]+)\s*(=|;|,|$|\{)/.exec(cru.slice(i)); if (m) (donos[m[1]] ||= []).push(f); nome = false; }
        if ('\'"`'.includes(c)) aspas = c; else if ('([{'.includes(c)) nivel++; else if (')]}'.includes(c)) nivel--; else if (c === ',' && nivel === 0) nome = true; else if (c === ';' && nivel === 0) break; }
    }
  }
  assert.ok(Object.keys(donos).length > 60, 'a leitura achou os nomes'); assert.deepEqual(Object.entries(donos).filter(([, d]) => d.length > 1), []);
});
test('o que vai ao ar leva o carimbo da publicação', () => {
  execFileSync(process.execPath, [path.join(raiz, 'scripts/montar.mjs')]);
  for (const d of ['sistema', 'cliente']) { const h = readFileSync(path.join(raiz, 'dist', d, 'index.html'), 'utf8'), v = h.match(/data-versao="([0-9a-f]{10})"/)?.[1], l = [...h.matchAll(/(?:src|href)="([^"]+\.(?:js|css)[^"]*)"/g)].map(m => m[1]); assert.ok(v && l.length > 5); assert.deepEqual(l.filter(x => !x.endsWith(`?v=${v}`)), []); }
});
