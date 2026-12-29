-- ============================================================================
-- 0001 · BASE
-- Um schema próprio (basalto), dois ambientes (vitalis e basalto), papéis por
-- ambiente e uma porta só para o navegador: public.basalto_api().
--
-- Nada aqui é lido direto pela API do Supabase: o schema não é exposto, as
-- tabelas têm RLS ligada e nenhuma concessão. Tabela nova sem política não vaza.
-- ============================================================================
create schema if not exists basalto;
revoke all on schema basalto from public;

-- ---------- tempo ----------
create or replace function basalto.hoje() returns date
language sql stable set search_path = '' as $$ select (now() at time zone 'America/Sao_Paulo')::date $$;

-- ---------- recusa com texto para a pessoa: vira { status:'recusado' } na porta ----------
create or replace function basalto.recusa(p_mensagem text, p_campo text default null) returns void
language plpgsql set search_path = '' as $$
begin raise exception using errcode = 'BS001', message = p_mensagem, detail = coalesce(p_campo, ''); end $$;

-- ============================================================================
-- Ambientes e vocabulário
-- ============================================================================
create table basalto.empresas (
  chave            text primary key check (chave ~ '^[a-z]{3,20}$'),
  ordem            integer not null default 0,
  nome             text not null,
  descricao        text,
  razao_social     text,
  documento        text,
  prefixo_proposta text not null check (prefixo_proposta ~ '^[A-Z]{3}$'),
  prefixo_projeto  text not null default '' check (prefixo_projeto ~ '^[A-Z]?$'),
  prefixo_atividade text not null check (prefixo_atividade ~ '^[A-Z]{1,3}$'),
  dados            jsonb not null default '{}'::jsonb,   -- contato, responsável, rodapé
  parametros       jsonb not null default '{}'::jsonb    -- calculadora, janela, prazos
);

-- O que muda de um ambiente para o outro é dado, não código: fases, modalidades,
-- serviços, tipos de hora, pastas, nomes dos papéis e das etapas do funil.
create table basalto.dominios (
  empresa  text not null references basalto.empresas(chave),
  tipo     text not null check (tipo in ('fase','modalidade','servico','hora','estagio','papel','pasta','categoria','momento')),
  chave    text not null check (chave ~ '^[a-zA-Z0-9_]{2,40}$'),
  nome     text not null,
  ordem    integer not null default 0,
  dados    jsonb not null default '{}'::jsonb,
  ativo    boolean not null default true,
  primary key (empresa, tipo, chave)
);

create table basalto.contadores (
  empresa text not null references basalto.empresas(chave),
  nome    text not null,
  ultimo  integer not null default 0,
  primary key (empresa, nome)
);
-- O número nasce no banco, em transação: dois registros nunca pegam o mesmo.
create or replace function basalto.proximo(p_empresa text, p_nome text) returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  insert into basalto.contadores as c (empresa, nome, ultimo) values (p_empresa, p_nome, 1)
    on conflict (empresa, nome) do update set ultimo = c.ultimo + 1 returning ultimo into n;
  return n;
end $$;

-- ============================================================================
-- Pessoas, papéis e convites
-- ============================================================================
create table basalto.membros (
  registro   integer generated always as identity primary key,
  usuario_id uuid unique,                                  -- auth.users
  nome       text not null check (length(nome) between 2 and 120),
  funcao     text,
  externo    boolean not null default false,               -- parceiro, contador
  ativo      boolean not null default true,
  criado_em  timestamptz not null default now()
);

create table basalto.papeis (
  registro      integer not null references basalto.membros(registro),
  empresa       text not null references basalto.empresas(chave),
  papel         text not null check (papel in ('socia','admin_tecnico','operacao','financeiro','contador','parceiro')),
  parceiro_id   uuid,                                      -- só no papel parceiro (chave em 0002)
  concedido_por integer references basalto.membros(registro),
  concedido_em  timestamptz not null default now(),
  motivo        text,
  vence_em      date,
  revogado_em   timestamptz,
  primary key (registro, empresa, papel),
  constraint papel_externo_tem_fim check (papel not in ('contador','parceiro') or vence_em is not null)
);

create table basalto.convites (
  id         uuid primary key default gen_random_uuid(),
  token_hash text not null unique,                         -- nunca o código em claro
  nome       text,
  acessos    jsonb not null,                               -- [{empresa, papel, vence_em, parceiro_id}]
  motivo     text,
  expira_em  timestamptz not null,
  criado_por integer references basalto.membros(registro),
  criado_em  timestamptz not null default now(),
  usado_em   timestamptz,
  usado_por  integer references basalto.membros(registro),
  revogado_em timestamptz
);

-- ---------- quem chama, em que ambiente ----------
create or replace function basalto.emp() returns text
language sql stable set search_path = '' as $$ select nullif(current_setting('basalto.empresa', true), '') $$;
create or replace function basalto.eu() returns integer
language sql stable set search_path = '' as $$ select nullif(current_setting('basalto.registro', true), '')::integer $$;
create or replace function basalto.papeis_atuais() returns text[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(p.papel order by p.papel), '{}') from basalto.papeis p join basalto.membros m using (registro)
  where p.registro = basalto.eu() and p.empresa = basalto.emp() and m.ativo and p.revogado_em is null
    and (p.vence_em is null or p.vence_em >= basalto.hoje())
$$;
create or replace function basalto.tem(variadic p text[]) returns boolean
language sql stable security definer set search_path = '' as $$ select basalto.papeis_atuais() && p $$;

-- Herdado do SOMA: o conector (assistente de IA por OAuth) usa o token da pessoa
-- e traz client_id. Ato humano é recusado aqui, não só escondido na tela.
create or replace function basalto.conector_atual() returns text
language sql stable set search_path = '' as $$
  select nullif(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'client_id', '')
$$;
create or replace function basalto.ato_humano() returns boolean
language sql stable set search_path = '' as $$ select basalto.conector_atual() is null $$;

-- ============================================================================
-- Trilha: só de acrescentar
-- ============================================================================
create table basalto.trilha (
  id        bigint generated always as identity primary key,
  em        timestamptz not null default now(),
  empresa   text references basalto.empresas(chave),
  registro  integer references basalto.membros(registro),
  ator      text not null,
  via       text not null default 'portal',
  acao      text not null,
  objeto    text not null,
  objeto_id text not null,
  resumo    text,
  antes     jsonb,
  depois    jsonb
);
create index trilha_objeto_ix on basalto.trilha (objeto, objeto_id, id desc);
create index trilha_empresa_ix on basalto.trilha (empresa, id desc);
create or replace function basalto.trilha_imutavel() returns trigger
language plpgsql set search_path = '' as $$ begin raise exception 'a trilha só aceita acréscimo'; end $$;
create trigger trilha_so_acrescenta before update or delete on basalto.trilha
  for each row execute function basalto.trilha_imutavel();

create or replace function basalto.registrar(p_acao text, p_objeto text, p_id text, p_resumo text default null, p_antes jsonb default null, p_depois jsonb default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into basalto.trilha (empresa, registro, ator, via, acao, objeto, objeto_id, resumo, antes, depois)
  values (basalto.emp(), basalto.eu(),
    coalesce((select nome from basalto.membros where registro = basalto.eu()), current_setting('basalto.ator', true), 'sistema'),
    coalesce(basalto.conector_atual(), nullif(current_setting('basalto.via', true), ''), 'portal'),
    p_acao, p_objeto, p_id, regexp_replace(p_resumo, '#[0-9a-f]{24,}', '#…', 'g'), p_antes, p_depois);  -- o código do link do cliente não fica na trilha
end $$;

-- ============================================================================
-- A porta
-- Cada ação está nesta lista, com o papel que a pode chamar. É a matriz do
-- capítulo 6 escrita como dado: o teste percorre linha por linha.
-- ============================================================================
create table basalto.api_acoes (
  acao    text primary key check (acao ~ '^[a-z][a-z_]{2,48}$'),
  tipo    text not null check (tipo in ('sessao','leitura','escrita','humano')),   -- humano: conector e automação não chamam
  papeis  text[] not null default '{}'
);

create or replace function public.basalto_api(p_acao text, p_empresa text default null, p_dados jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a basalto.api_acoes; r jsonb; v_reg integer; v_uid uuid := auth.uid(); v_msg text; v_det text; v_con text;
begin
  perform set_config('basalto.empresa', '', true), set_config('basalto.registro', '', true), set_config('basalto.via', '', true);
  if v_uid is null then return jsonb_build_object('status', 'sem_sessao'); end if;
  select * into a from basalto.api_acoes where acao = p_acao;
  if not found then return jsonb_build_object('status', 'desconhecida'); end if;
  select registro into v_reg from basalto.membros where usuario_id = v_uid and ativo;
  perform set_config('basalto.registro', coalesce(v_reg::text, ''), true);
  if a.tipo <> 'sessao' then
    if v_reg is null then return jsonb_build_object('status', 'sem_acesso'); end if;
    perform set_config('basalto.empresa', coalesce((select chave from basalto.empresas where chave = p_empresa), ''), true);
    if not basalto.papeis_atuais() && a.papeis then return jsonb_build_object('status', 'sem_permissao'); end if;
  end if;
  if a.tipo = 'humano' and not basalto.ato_humano() then
    return jsonb_build_object('status', 'ato_humano', 'mensagem', 'Este ato é de uma pessoa. O assistente prepara, quem decide é você.');
  end if;
  execute format('select basalto.f_%s($1)', a.acao) into r using coalesce(p_dados, '{}'::jsonb);
  return jsonb_build_object('status', 'ok') || coalesce(r, '{}'::jsonb);
exception
  when sqlstate 'BS001' then
    get stacked diagnostics v_msg = message_text, v_det = pg_exception_detail;
    return jsonb_strip_nulls(jsonb_build_object('status', 'recusado', 'mensagem', v_msg, 'campo', nullif(v_det, '')));
  when check_violation or not_null_violation or unique_violation or foreign_key_violation or invalid_text_representation
    or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then
    get stacked diagnostics v_msg = message_text, v_con = constraint_name;
    return jsonb_build_object('status', 'recusado', 'mensagem', basalto.traduz_erro(v_con, v_msg), 'regra', v_con);
end $$;
comment on function public.basalto_api(text, text, jsonb) is 'Porta única do sistema Vitalis/Basalto. Confere sessão, papel no ambiente e ato humano antes de chamar basalto.f_<ação>.';

create or replace function basalto.traduz_erro(p_regra text, p_msg text) returns text
language sql immutable set search_path = '' as $$
  select case p_regra
    when 'clientes_documento_ck' then 'CPF ou CNPJ inválido: use 11 ou 14 caracteres.'
    when 'clientes_documento_uk' then 'Já existe um cliente com este documento.'
    when 'opp_perda_ck' then 'Diga o motivo da perda.'
    when 'propostas_uma_aceita' then 'Esta oportunidade já tem uma proposta aceita.'
    when 'proposta_envio_ck' then 'A proposta precisa estar aprovada e com o PDF gerado antes do envio.'
    when 'proposta_item_sinal' then 'Abatimento tem valor negativo; os outros itens, positivo.'
    when 'projetos_paralisado_ck' then 'Diga por que o projeto está paralisado.'
    when 'processos_protocolo_uk' then 'Este protocolo já está registrado neste órgão.'
    when 'papel_externo_tem_fim' then 'Acesso externo precisa de data de fim.'
    when 'doc_proposta_nunca_externa' then 'Documento da pasta da proposta é sempre interno.'
    else 'Não foi possível salvar: confira os campos.' || case when p_regra is null or p_regra = '' then ' (' || left(p_msg, 140) || ')' else ' (' || p_regra || ')' end
  end
$$;

revoke all on function public.basalto_api(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.basalto_api(text, text, jsonb) to authenticated;

-- ---------- utilidades das funções ----------
-- texto limpo de um campo do pedido: vazio vira nulo
create or replace function basalto.t(p jsonb, k text) returns text
language sql immutable set search_path = '' as $$ select nullif(btrim(p ->> k), '') $$;
create or replace function basalto.digitos(p text) returns text
language sql immutable set search_path = '' as $$ select nullif(upper(regexp_replace(coalesce(p, ''), '[^0-9A-Za-z]', '', 'g')), '') $$;
create or replace function basalto.nome_de(p integer) returns text
language sql stable security definer set search_path = '' as $$ select nome from basalto.membros where registro = p $$;
create or replace function basalto.segredo() returns text
language sql volatile set search_path = '' as $$
  select substr(encode(sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text || gen_random_uuid()::text, 'UTF8')), 'hex'), 1, 48)
$$;
create or replace function basalto.resumo_de(p text) returns text
language sql immutable set search_path = '' as $$ select encode(sha256(convert_to(p, 'UTF8')), 'hex') $$;
create or replace function basalto.valida(p_tipo text, p_chave text, p_campo text default null) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if p_chave is not null and not exists (select 1 from basalto.dominios where (empresa = basalto.emp() or p_tipo = 'categoria') and tipo = p_tipo and chave = p_chave) then
    perform basalto.recusa(format('Opção desconhecida: %s.', p_chave), coalesce(p_campo, p_tipo));
  end if;
end $$;
