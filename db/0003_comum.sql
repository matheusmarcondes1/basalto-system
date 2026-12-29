-- ============================================================================
-- 0003 · COMUM: datas, dinheiro, mensagens, atividades e o motor de automação
-- ============================================================================
create or replace function basalto.u(p jsonb, k text) returns uuid language sql immutable set search_path = '' as $$ select nullif(btrim(p ->> k), '')::uuid $$;
create or replace function basalto.d(p jsonb, k text) returns date language sql stable set search_path = '' as $$ select nullif(btrim(p ->> k), '')::date $$;
create or replace function basalto.n(p jsonb, k text) returns numeric language sql immutable set search_path = '' as $$ select nullif(btrim(p ->> k), '')::numeric $$;
create or replace function basalto.i(p jsonb, k text) returns integer language sql immutable set search_path = '' as $$ select nullif(btrim(p ->> k), '')::numeric::integer $$;
create or replace function basalto.b(p jsonb, k text, padrao boolean default false) returns boolean language sql immutable set search_path = '' as $$ select coalesce(nullif(btrim(p ->> k), '')::boolean, padrao) $$;
create or replace function basalto.lista(p jsonb, k text) returns text[] language sql immutable set search_path = '' as $$
  select coalesce(array_agg(btrim(v)) filter (where btrim(v) <> ''), '{}') from jsonb_array_elements_text(case when jsonb_typeof(p -> k) = 'array' then p -> k else '[]'::jsonb end) v $$;
create or replace function basalto.param(k text) returns jsonb language sql stable security definer set search_path = '' as $$ select parametros -> k from basalto.empresas where chave = basalto.emp() $$;
create or replace function basalto.nome_dominio(p_empresa text, p_tipo text, p_chave text) returns text language sql stable security definer set search_path = '' as $$
  select coalesce((select nome from basalto.dominios where empresa = p_empresa and tipo = p_tipo and chave = p_chave), p_chave) $$;
create or replace function basalto.ve_dinheiro() returns boolean language sql stable set search_path = '' as $$ select basalto.tem('socia','financeiro') $$;

-- O dinheiro é compartilhado. Na caixa, cada valor aparece no ambiente de onde veio;
-- quem cuida do financeiro em uma empresa só vê ali também o que veio da outra.
create or replace function basalto.cuida(p_empresa text) returns boolean language sql stable security definer set search_path = '' as $$
  select p_empresa = basalto.emp() or not exists (select 1 from basalto.papeis where registro = basalto.eu() and empresa = p_empresa and papel in ('socia','financeiro') and revogado_em is null and (vence_em is null or vence_em >= basalto.hoje())) $$;

-- ---------- datas ----------
create or replace function basalto.pascoa(ano integer) returns date language plpgsql immutable set search_path = '' as $$
declare a int := ano % 19; b int := ano / 100; c int := ano % 100; d int; e int; f int; g int; h int; i int; k int; l int; m int; x int;
begin   -- algoritmo gregoriano anônimo
  d := b / 4; e := b % 4; f := (b + 8) / 25; g := (b - f + 1) / 3; h := (19 * a + b - d - g + 15) % 30;
  i := c / 4; k := c % 4; l := (32 + 2 * e + 2 * i - h - k) % 7; m := (a + 11 * h + 22 * l) / 451; x := h + l - 7 * m + 114;
  return make_date(ano, x / 31, x % 31 + 1);
end $$;
create or replace function basalto.dia_util(d date, p_municipio text default null) returns boolean language sql stable security definer set search_path = '' as $$
  select extract(isodow from d) < 6 and not exists (select 1 from basalto.feriados f where f.data = d and f.municipio in ('', coalesce(lower(p_municipio), ''))) $$;
-- o dia do início não conta: o prazo corre a partir do dia seguinte
create or replace function basalto.soma_dias(p_inicio date, p_dias integer, p_tipo text default 'uteis', p_municipio text default null) returns date
language plpgsql stable security definer set search_path = '' as $$
declare d date := p_inicio; n integer := 0;
begin
  if p_dias is null or p_inicio is null then return null; end if;
  if p_tipo = 'corridos' then return p_inicio + p_dias; end if;
  while n < p_dias loop d := d + 1; if basalto.dia_util(d, p_municipio) then n := n + 1; end if; end loop;
  return d;
end $$;
create or replace function basalto.dias_entre(p_de date, p_ate date, p_tipo text default 'uteis', p_municipio text default null) returns integer
language sql stable security definer set search_path = '' as $$
  select case when p_tipo = 'corridos' then p_ate - p_de
    else (select count(*)::integer from generate_series(p_de + 1, p_ate, interval '1 day') g where basalto.dia_util(g::date, p_municipio)) end $$;
create or replace function basalto.fmt_d(d date) returns text language sql immutable set search_path = '' as $$ select to_char(d, 'DD/MM/YYYY') $$;
create or replace function basalto.fmt_rs(v numeric) returns text language sql immutable set search_path = '' as $$
  select 'R$ ' || translate(to_char(coalesce(v, 0), 'FM999G999G990D00'), ',.', '.,') $$;
create or replace function basalto.primeiro_nome(p text) returns text language sql immutable set search_path = '' as $$ select split_part(btrim(p), ' ', 1) $$;

-- ---------- achar e travar a linha, no ambiente de quem chama ----------
create or replace function basalto.projeto_de(p jsonb) returns basalto.projetos language plpgsql security definer set search_path = '' as $$
declare r basalto.projetos;
begin
  select * into r from basalto.projetos x where x.empresa = basalto.emp()
    and ((basalto.u(p, 'projeto_id') is not null and x.id = basalto.u(p, 'projeto_id')) or (basalto.t(p, 'projeto') is not null and x.codigo = upper(basalto.t(p, 'projeto')))) for update;
  if not found then perform basalto.recusa('Projeto não encontrado neste ambiente.', 'projeto'); end if;
  return r;
end $$;
create or replace function basalto.oportunidade_de(p_id uuid) returns basalto.oportunidades language plpgsql security definer set search_path = '' as $$
declare r basalto.oportunidades;
begin
  select * into r from basalto.oportunidades where id = p_id and empresa = basalto.emp() for update;
  if not found then perform basalto.recusa('Oportunidade não encontrada neste ambiente.'); end if;
  return r;
end $$;
create or replace function basalto.proposta_de(p_id uuid) returns basalto.propostas language plpgsql security definer set search_path = '' as $$
declare r basalto.propostas;
begin
  select * into r from basalto.propostas where id = p_id and empresa = basalto.emp() for update;
  if not found then perform basalto.recusa('Proposta não encontrada neste ambiente.'); end if;
  return r;
end $$;
create or replace function basalto.cliente_no_ambiente(p_id uuid) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if p_id is not null and not exists (select 1 from basalto.clientes where id = p_id and empresa = basalto.emp()) then perform basalto.recusa('Cliente não encontrado neste ambiente.', 'cliente_id'); end if;
end $$;
create or replace function basalto.membro_no_ambiente(p integer) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if p is not null and not exists (select 1 from basalto.papeis q join basalto.membros m using (registro) where q.registro = p and q.empresa = basalto.emp() and q.revogado_em is null and m.ativo) then
    perform basalto.recusa('Esta pessoa não tem acesso a este ambiente.', 'responsavel'); end if;
end $$;
create or replace function basalto.toca_projeto(p uuid) returns void language sql security definer set search_path = '' as $$ update basalto.projetos set movido_em = now() where id = p $$;

-- ---------- atividades ----------
create or replace function basalto.atividade_criar(p_titulo text, p_dados jsonb default '{}'::jsonb) returns basalto.atividades
language plpgsql security definer set search_path = '' as $$
declare v_pref text; r basalto.atividades; x text; k integer := 0;
begin
  select prefixo_atividade into v_pref from basalto.empresas where chave = basalto.emp();
  insert into basalto.atividades (empresa, codigo, projeto_id, titulo, descricao, estado, ordem, responsavel, projeto_parceiro_id, prazo, estimativa_min, urgente,
    esperando, esperando_quem, esperando_desde, origem_tipo, origem_id, ciclo_id, criado_por)
  values (basalto.emp(), v_pref || '-' || basalto.proximo(basalto.emp(), 'atividade'), basalto.u(p_dados, 'projeto_id'), left(p_titulo, 240), basalto.t(p_dados, 'descricao'),
    coalesce(basalto.t(p_dados, 'estado'), 'a_fazer'), extract(epoch from clock_timestamp()), basalto.i(p_dados, 'responsavel'), basalto.u(p_dados, 'projeto_parceiro_id'),
    basalto.d(p_dados, 'prazo'), basalto.i(p_dados, 'estimativa_min'), basalto.b(p_dados, 'urgente'),
    basalto.t(p_dados, 'esperando'), basalto.t(p_dados, 'esperando_quem'), case when basalto.t(p_dados, 'esperando') is not null then basalto.hoje() end,
    coalesce(basalto.t(p_dados, 'origem_tipo'), 'manual'), basalto.u(p_dados, 'origem_id'), basalto.u(p_dados, 'ciclo_id'), basalto.eu())
  returning * into r;
  foreach x in array basalto.lista(p_dados, 'itens') loop k := k + 1; insert into basalto.atividade_itens (atividade_id, ordem, texto) values (r.id, k, left(x, 400)); end loop;
  return r;
end $$;
-- a atividade nascida de uma origem se resolve com ela (RF-017)
create or replace function basalto.atividades_resolver(p_tipo text, p_id uuid) returns void language sql security definer set search_path = '' as $$
  update basalto.atividades set estado = 'concluida', concluida_em = now(), atualizado_em = now() where origem_tipo = p_tipo and origem_id = p_id and estado <> 'concluida' $$;

-- ============================================================================
-- Motor de automação
-- Cada causa tem chave única: a segunda vez não faz nada (RN-90). Há limite por
-- dia e um botão que desliga todas (RN-92). Efeito externo só prepara (9.1).
-- ============================================================================
create or replace function basalto.automacao_pode(p_motor text, p_unica text, p_alvo jsonb default '{}'::jsonb) returns basalto.automacoes
language plpgsql security definer set search_path = '' as $$
declare a basalto.automacoes; n integer;
begin
  select * into a from basalto.automacoes where empresa = basalto.emp() and motor = p_motor and ligada;
  if not found or coalesce((basalto.param('automacoes_pausadas'))::text, 'false') = 'true' then return null; end if;
  select count(*) into n from basalto.automacao_execucoes where empresa = a.empresa and automacao = a.chave and criado_em >= date_trunc('day', now() at time zone 'America/Sao_Paulo') at time zone 'America/Sao_Paulo';
  if n >= a.limite_dia then return null; end if;
  insert into basalto.automacao_execucoes (empresa, automacao, chave_unica, alvo) values (a.empresa, a.chave, p_unica, p_alvo) on conflict do nothing;
  if not found then return null; end if;
  return a;
end $$;

-- ---------- mensagens: modelo + variáveis; o que faltar fica entre colchetes ----------
create or replace function basalto.compor(p_texto text, p_vars jsonb) returns text language plpgsql immutable set search_path = '' as $$
declare k text; v text; r text := p_texto;
begin
  for k, v in select * from jsonb_each_text(p_vars) loop r := replace(r, '{' || k || '}', coalesce(nullif(v, ''), '[' || k || ']')); end loop;
  return regexp_replace(r, '\{([a-z_]+)\}', '[\1]', 'g');
end $$;
create or replace function basalto.contato_para(p_cliente uuid, p_para text default 'decide') returns basalto.contatos language sql stable security definer set search_path = '' as $$
  select c.* from basalto.contatos c where c.cliente_id = p_cliente
  order by case p_para when 'documento' then c.fornece_documento when 'cobranca' then c.recebe_cobranca when 'andamento' then c.recebe_andamento else c.decide end desc, c.decide desc, c.nome limit 1 $$;

create or replace function basalto.mensagem_preparar(p_modelo text, p_vars jsonb, p_alvo jsonb, p_automacao text default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare m basalto.modelos_mensagem; c basalto.contatos; v_cli basalto.clientes; v_id uuid; v_corpo text; v_canal text; v_para text; v_vars jsonb;
begin
  select * into m from basalto.modelos_mensagem where empresa = basalto.emp() and chave = p_modelo;
  if not found then return null; end if;
  select * into v_cli from basalto.clientes where id = basalto.u(p_alvo, 'cliente_id');
  if v_cli.situacao = 'nao_contatar' then return null; end if;                                                            -- RN-81, RN-91
  if p_automacao is not null and exists (select 1 from basalto.projetos where id = basalto.u(p_alvo, 'projeto_id') and situacao in ('paralisado','cancelado')) then return null; end if;
  if basalto.t(p_alvo, 'para') is null then
    if basalto.u(p_alvo, 'contato_id') is not null then select * into c from basalto.contatos where id = basalto.u(p_alvo, 'contato_id') and cliente_id = v_cli.id;
    else c := basalto.contato_para(v_cli.id, basalto.t(p_alvo, 'papel_contato')); end if;
  end if;
  v_canal := coalesce(basalto.t(p_alvo, 'canal'), m.canal);
  v_para := coalesce(basalto.t(p_alvo, 'para'), case v_canal when 'email' then c.email else c.telefone end);
  v_vars := jsonb_build_object('nome', coalesce(basalto.primeiro_nome(c.nome), '')) || p_vars;
  v_corpo := basalto.compor(m.corpo, v_vars);
  -- mensagens ao mesmo contato, no mesmo dia, saem juntas (RN-94)
  if p_automacao is not null and v_cli.id is not null then
    update basalto.comunicacoes set corpo = corpo || E'\n\n' || v_corpo where id = (select id from basalto.comunicacoes where empresa = basalto.emp() and cliente_id = v_cli.id and estado = 'aguarda_aprovacao'
      and autor_tipo = 'automacao' and canal = v_canal and contato_id is not distinct from c.id and (criado_em at time zone 'America/Sao_Paulo')::date = basalto.hoje() limit 1) returning id into v_id;
    if v_id is not null then return v_id; end if;
  end if;
  insert into basalto.comunicacoes (empresa, cliente_id, contato_id, projeto_id, oportunidade_id, processo_id, canal, direcao, para, assunto, corpo, modelo, estado, autor_tipo, automacao, registro)
  values (basalto.emp(), v_cli.id, c.id, basalto.u(p_alvo, 'projeto_id'), basalto.u(p_alvo, 'oportunidade_id'), basalto.u(p_alvo, 'processo_id'), v_canal, 'saida', v_para,
    basalto.compor(m.assunto, v_vars), v_corpo, p_modelo, 'aguarda_aprovacao',
    case when p_automacao is not null then 'automacao' when basalto.conector_atual() is not null then 'agente' else 'pessoa' end, p_automacao, basalto.eu()) returning id into v_id;
  return v_id;
end $$;
