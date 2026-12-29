-- ============================================================================
-- 0016 · EXTRATO DO BANCO
-- As linhas do extrato ficam guardadas e cada uma termina de um jeito: ligada a
-- um lançamento, ou deixada de fora com motivo. Trazer o mesmo arquivo de novo
-- não repete nada. O sistema só lê: não paga, não transfere, não guarda senha.
-- Hoje a linha chega pelo arquivo que a pessoa baixa no banco. Quem um dia ler o
-- Open Finance entrega na mesma função (extrato_receber).
-- ============================================================================
create table basalto.contas (
  id uuid primary key default gen_random_uuid(), titular text not null references basalto.empresas(chave),
  nome text not null check (length(nome) between 2 and 60), saldo numeric(14,2), saldo_em date, ativa boolean not null default true, criada_em timestamptz not null default now(), unique (titular, nome)
);
create table basalto.extrato_linhas (
  id uuid primary key default gen_random_uuid(), conta_id uuid not null references basalto.contas(id),
  data date not null, valor numeric(14,2) not null check (valor <> 0), texto text not null default '' check (length(texto) <= 500),
  referencia text not null check (length(referencia) between 1 and 140),        -- o identificador do banco; sem ele, 'r:' e um número nosso
  origem text not null default 'arquivo' check (origem in ('arquivo','open_finance')),
  situacao text not null default 'pendente' check (situacao in ('pendente','conferida','fora')),
  lancamento_id uuid references basalto.lancamentos(id), motivo text, recebida_em timestamptz not null default now(), recebida_por integer, conferida_por integer, conferida_em timestamptz,
  constraint extrato_uma_vez unique (conta_id, referencia),
  constraint extrato_ligada_ck check ((situacao = 'conferida') = (lancamento_id is not null)),
  constraint extrato_motivo_ck check (situacao <> 'fora' or motivo is not null)
);
create unique index extrato_lancamento_uk on basalto.extrato_linhas (lancamento_id) where lancamento_id is not null;
create index extrato_dia_ix on basalto.extrato_linhas (conta_id, data);
create index extrato_pendentes_ix on basalto.extrato_linhas (data) where situacao = 'pendente';
create table basalto.extrato_regras (
  id uuid primary key default gen_random_uuid(), contem text not null check (length(contem) between 3 and 80), entrada boolean not null,
  empresa text not null references basalto.empresas(chave), categoria text not null, descricao text not null, centro_id uuid references basalto.centros_custo(id), criada_por integer, criada_em timestamptz not null default now(),
  constraint regra_uma_vez unique (contem, entrada)
);

-- lançamento cancelado ou estornado solta a linha: ela volta a pedir conferência
create or replace function basalto.extrato_solta() returns trigger language plpgsql security definer set search_path = '' as $$
begin update basalto.extrato_linhas set situacao = 'pendente', lancamento_id = null, conferida_por = null, conferida_em = null where lancamento_id = new.id; return null; end $$;
create trigger lancamentos_extrato after update of situacao on basalto.lancamentos for each row when (new.situacao in ('cancelado','estornado') and old.situacao is distinct from new.situacao) execute function basalto.extrato_solta();

create or replace function basalto.extrato_regra(l basalto.extrato_linhas) returns basalto.extrato_regras language sql stable security definer set search_path = '' as $$
  select r from basalto.extrato_regras r where r.entrada = (l.valor > 0) and strpos(lower(l.texto), r.contem) > 0 order by length(r.contem) desc, r.criada_em limit 1 $$;
create or replace function basalto.linha_de(p uuid) returns basalto.extrato_linhas language plpgsql security definer set search_path = '' as $$
declare l basalto.extrato_linhas;
begin
  select * into l from basalto.extrato_linhas where id = p for update; if l.id is null then perform basalto.recusa('Linha do extrato não encontrada.'); end if; return l;
end $$;

create or replace function basalto.f_extrato(p jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_mes date; v_fim date;
begin
  if not basalto.ato_humano() then perform basalto.recusa('O extrato só aparece para uma pessoa, na tela.'); end if;      -- traz nome de quem pagou e recebeu
  if basalto.t(p, 'mes') is not null and basalto.t(p, 'mes') !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then perform basalto.recusa('Escolha o mês.', 'mes'); end if;
  v_mes := coalesce((basalto.t(p, 'mes') || '-01')::date, (select date_trunc('month', max(data))::date from basalto.extrato_linhas), date_trunc('month', basalto.hoje())::date); v_fim := (v_mes + interval '1 month')::date;
  return jsonb_build_object('hoje', basalto.hoje(), 'mes', to_char(v_mes, 'YYYY-MM'),
    'contas', coalesce((select jsonb_agg(to_jsonb(c) || jsonb_build_object('ate', (select max(data) from basalto.extrato_linhas where conta_id = c.id)) order by c.ativa desc, c.nome) from basalto.contas c), '[]'),
    'meses', coalesce((select jsonb_agg(m order by m desc) from (select distinct to_char(data, 'YYYY-MM') m from basalto.extrato_linhas) z), '[]'),
    'pendentes', coalesce((select jsonb_agg(to_jsonb(x) - 'recebida_por' || jsonb_build_object('regra', to_jsonb(basalto.extrato_regra(x)),
        'sugestoes', coalesce((select jsonb_agg(to_jsonb(s)) from (select a.id, a.descricao, a.valor, coalesce(a.pago_em, a.vence_em) dia, a.situacao, coalesce(c.nome_fantasia, c.razao_social) cliente from basalto.lancamentos a left join basalto.clientes c on c.id = a.cliente_id
            where a.valor = abs(x.valor) and a.natureza = case when x.valor > 0 then 'receita' else 'despesa' end and a.situacao in ('previsto','a_vencer','pago') and not exists (select 1 from basalto.extrato_linhas o where o.lancamento_id = a.id)
              and abs(coalesce(a.pago_em, a.vence_em, x.data) - x.data) <= case a.situacao when 'pago' then 20 else 60 end order by case a.situacao when 'pago' then 0 when 'a_vencer' then 3 else 90 end + abs(coalesce(a.pago_em, a.vence_em, x.data) - x.data), a.criado_em limit 4) s), '[]')) order by x.data desc, x.id)
      from (select * from basalto.extrato_linhas where situacao = 'pendente' order by data desc, id limit 200) x), '[]'),
    'n_pendentes', (select count(*) from basalto.extrato_linhas where situacao = 'pendente'),
    'linhas', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'data', x.data, 'valor', x.valor, 'texto', x.texto, 'situacao', x.situacao, 'motivo', x.motivo, 'lancamento_id', x.lancamento_id, 'descricao', l.descricao, 'categoria', l.categoria, 'empresa', l.empresa) order by x.data desc, x.id)
      from basalto.extrato_linhas x left join basalto.lancamentos l on l.id = x.lancamento_id where x.data >= v_mes and x.data < v_fim), '[]'),
    'resumo', (select jsonb_build_object('entrou', coalesce(sum(valor) filter (where valor > 0), 0), 'saiu', coalesce(-sum(valor) filter (where valor < 0), 0)) from basalto.extrato_linhas where data >= v_mes and data < v_fim and situacao <> 'fora'),
    'saidas', coalesce((select jsonb_agg(to_jsonb(z) order by z.valor desc) from (select l.categoria, -sum(x.valor) valor from basalto.extrato_linhas x left join basalto.lancamentos l on l.id = x.lancamento_id where x.valor < 0 and x.situacao <> 'fora' and x.data >= v_mes and x.data < v_fim group by l.categoria) z), '[]'),
    'regras', coalesce((select jsonb_agg(to_jsonb(r) order by r.contem) from basalto.extrato_regras r), '[]'));
end $$;

-- a porta de entrada das linhas, venha o extrato de onde vier
create or replace function basalto.f_extrato_receber(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.contas; v_n integer; v_total integer := coalesce(jsonb_array_length(case when jsonb_typeof(p -> 'linhas') = 'array' then p -> 'linhas' end), 0); v_fora integer; r record; v uuid; v_usadas uuid[] := '{}';
begin
  if v_total = 0 then perform basalto.recusa('Não há lançamentos neste arquivo.'); end if;
  if v_total > 3000 then perform basalto.recusa('O arquivo tem mais de três mil linhas. Traga um período menor.'); end if;
  if basalto.u(p, 'conta_id') is not null then select * into c from basalto.contas where id = basalto.u(p, 'conta_id') and ativa; if c.id is null then perform basalto.recusa('Escolha a conta.', 'conta_id'); end if;
  else
    select count(*) into v_n from basalto.contas where ativa; if v_n > 1 then perform basalto.recusa('Escolha a conta.', 'conta_id'); end if;
    select * into c from basalto.contas where ativa;
    if c.id is null then insert into basalto.contas (titular, nome) values (basalto.emissora(), coalesce(left(basalto.t(p, 'banco'), 60), 'Conta da empresa')) returning * into c; end if;
  end if;
  perform 1 from basalto.contas where id = c.id for update;                     -- dois arquivos ao mesmo tempo: um de cada vez
  select count(*) into v_fora from jsonb_array_elements(p -> 'linhas') x where coalesce(x ->> 'data', '') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' or coalesce(x ->> 'valor', '') !~ '^-?[0-9]{1,12}(\.[0-9]+)?$';
  if v_fora > 0 then perform basalto.recusa('Há linhas sem data ou sem valor. Baixe o extrato em OFX.'); end if;
  if exists (select 1 from jsonb_array_elements(p -> 'linhas') x where (x ->> 'data')::date > basalto.hoje() + 1) then perform basalto.recusa('O arquivo traz datas futuras. Confira se é o extrato, e não os agendamentos.'); end if;
  v_n := 0;
  for r in select z.*, case when count(*) over (partition by z.ref) = 1 then z.ref end unica from (select (x ->> 'data')::date data, round((x ->> 'valor')::numeric, 2) valor, left(btrim(regexp_replace(coalesce(x ->> 'texto', ''), '\s+', ' ', 'g')), 500) texto, left(nullif(btrim(x ->> 'referencia'), ''), 120) ref, n
      from jsonb_array_elements(p -> 'linhas') with ordinality y(x, n)) z where z.valor <> 0 order by z.n loop
    v := null;
    if r.unica is not null then select id into v from basalto.extrato_linhas where conta_id = c.id and referencia = r.unica; end if;
    if v is null then
      -- o mesmo dia e o mesmo valor, quando um dos lados não tem identificador do banco: é a mesma linha
      select id into v from basalto.extrato_linhas o where conta_id = c.id and data = r.data and valor = r.valor and (r.unica is null or referencia like 'r:%') and o.id <> all (v_usadas) order by (o.texto = r.texto) desc, o.recebida_em, o.id limit 1;
      if v is not null and r.unica is not null then update basalto.extrato_linhas set referencia = r.unica where id = v; end if;
    end if;
    if v is null then
      insert into basalto.extrato_linhas (conta_id, data, valor, texto, referencia, origem, recebida_por) values (c.id, r.data, r.valor, r.texto, coalesce(r.unica, 'r:' || gen_random_uuid()), case when basalto.t(p, 'origem') = 'open_finance' then 'open_finance' else 'arquivo' end, basalto.eu()) returning id into v; v_n := v_n + 1;
    end if;
    v_usadas := v_usadas || v;
  end loop;
  update basalto.contas set saldo = basalto.n(p, 'saldo'), saldo_em = basalto.d(p, 'saldo_em') where id = c.id and basalto.n(p, 'saldo') is not null and basalto.d(p, 'saldo_em') is not null and (saldo_em is null or saldo_em <= basalto.d(p, 'saldo_em'));
  if v_n > 0 then perform basalto.registrar('extrato.receber', 'conta', c.id::text, c.nome || ': ' || v_n || case v_n when 1 then ' linha nova' else ' linhas novas' end); end if;
  return jsonb_build_object('novas', v_n, 'repetidas', v_total - v_n, 'conta_id', c.id);
end $$;

-- esta linha é este lançamento. Se estava em aberto, fica pago na data do banco
create or replace function basalto.f_extrato_conferir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.extrato_linhas := basalto.linha_de(basalto.u(p, 'id')); l basalto.lancamentos; r jsonb := '{}';
begin
  if x.situacao <> 'pendente' then perform basalto.recusa('Esta linha já foi conferida.'); end if;
  l := basalto.lancamento_de(basalto.u(p, 'lancamento_id'));
  if l.situacao not in ('previsto','a_vencer','pago') then perform basalto.recusa('Este lançamento foi cancelado ou estornado.'); end if;
  if (l.natureza = 'receita') <> (x.valor > 0) then perform basalto.recusa('Entrada só se liga a valor a receber, e saída a conta a pagar.'); end if;
  if l.valor <> abs(x.valor) then
    -- conta que varia de um mês para o outro (luz, guia com juros): a pessoa confirma o valor novo. Parcela, repasse e folha têm conta própria
    if not basalto.b(p, 'ajustar') or l.situacao = 'pago' or l.parcela is not null or l.folha_id is not null or l.projeto_parceiro_id is not null or exists (select 1 from basalto.notas_fiscais where lancamento_id = l.id and estado not in ('cancelada','substituida','rejeitada')) then
      perform basalto.recusa('O valor lançado é ' || basalto.fmt_rs(l.valor) || ', e o do banco é ' || basalto.fmt_rs(abs(x.valor)) || '.', 'lancamento_id'); end if;
    update basalto.lancamentos set valor = abs(x.valor) where id = l.id; perform basalto.registrar('lancamento.salvar', 'lancamento', l.id::text, l.descricao || ': de ' || basalto.fmt_rs(l.valor) || ' para ' || basalto.fmt_rs(abs(x.valor)) || ', como saiu no banco'); l.valor := abs(x.valor);
  end if;
  if exists (select 1 from basalto.extrato_linhas where lancamento_id = l.id) then perform basalto.recusa('Este lançamento já está ligado a outra linha do extrato.'); end if;
  if l.situacao <> 'pago' then r := basalto.f_lancamento_baixar(jsonb_build_object('id', l.id, 'pago_em', x.data)); end if;
  update basalto.lancamentos set conciliacao = 'conciliado' where id = l.id;
  update basalto.extrato_linhas set situacao = 'conferida', lancamento_id = l.id, motivo = null, conferida_por = basalto.eu(), conferida_em = now() where id = x.id;
  perform basalto.registrar('extrato.conferir', 'lancamento', l.id::text, l.descricao || ' ' || basalto.fmt_rs(l.valor) || ', conferido com o banco'); return r;
end $$;

-- saiu ou entrou no banco e não estava lançado
create or replace function basalto.f_extrato_lancar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.extrato_linhas := basalto.linha_de(basalto.u(p, 'id')); v uuid; v_marca text := coalesce(basalto.t(p, 'empresa'), basalto.emp()); v_contem text := lower(btrim(coalesce(basalto.t(p, 'contem'), '')));
begin
  if x.situacao <> 'pendente' then perform basalto.recusa('Esta linha já foi conferida.'); end if;
  if basalto.t(p, 'categoria') is null then perform basalto.recusa('Escolha a categoria.', 'categoria'); end if;
  if not exists (select 1 from basalto.empresas where chave = v_marca) then perform basalto.recusa('Escolha de qual marca é.', 'empresa'); end if;
  if basalto.b(p, 'lembrar') then
    if length(v_contem) < 3 then perform basalto.recusa('Escreva pelo menos três letras do texto que se repete.', 'contem'); end if;
    if strpos(lower(x.texto), v_contem) = 0 then perform basalto.recusa('Este trecho não aparece no texto do banco.', 'contem'); end if;
  end if;
  perform set_config('basalto.empresa', v_marca, true);
  v := (basalto.f_lancamento_salvar(jsonb_build_object('natureza', case when x.valor > 0 then 'receita' else 'despesa' end, 'descricao', coalesce(basalto.t(p, 'descricao'), left(x.texto, 120)), 'valor', abs(x.valor), 'vence_em', x.data, 'categoria', basalto.t(p, 'categoria'), 'centro_id', basalto.t(p, 'centro_id'), 'projeto', basalto.t(p, 'projeto'), 'cliente_id', basalto.t(p, 'cliente_id'))) ->> 'id')::uuid;
  perform basalto.f_extrato_conferir(jsonb_build_object('id', x.id, 'lancamento_id', v));
  if basalto.b(p, 'lembrar') then
    insert into basalto.extrato_regras (contem, entrada, empresa, categoria, descricao, centro_id, criada_por) values (v_contem, x.valor > 0, v_marca, basalto.t(p, 'categoria'), coalesce(basalto.t(p, 'descricao'), left(x.texto, 120)), basalto.u(p, 'centro_id'), basalto.eu())
      on conflict (contem, entrada) do update set empresa = excluded.empresa, categoria = excluded.categoria, descricao = excluded.descricao, centro_id = excluded.centro_id;
  end if;
  return jsonb_build_object('id', v);
end $$;
-- de uma vez, o que a pessoa viu na lista: pares já achados e linhas que uma regra reconhece
create or replace function basalto.f_extrato_lote(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare k jsonb; x basalto.extrato_linhas; r basalto.extrato_regras; n integer := 0; v_aqui text := basalto.emp();
begin
  for k in select * from jsonb_array_elements(case when jsonb_typeof(p -> 'pares') = 'array' then p -> 'pares' else '[]' end) loop
    perform basalto.f_extrato_conferir(jsonb_build_object('id', k ->> 'id', 'lancamento_id', k ->> 'lancamento_id')); n := n + 1; perform set_config('basalto.empresa', v_aqui, true);
  end loop;
  for x in select * from basalto.extrato_linhas where situacao = 'pendente' and id::text = any (basalto.lista(p, 'ids')) order by data for update loop
    r := basalto.extrato_regra(x); continue when r.id is null;
    perform basalto.f_extrato_lancar(jsonb_build_object('id', x.id, 'categoria', r.categoria, 'descricao', r.descricao, 'empresa', r.empresa, 'centro_id', r.centro_id)); n := n + 1; perform set_config('basalto.empresa', v_aqui, true);
  end loop;
  if n = 0 then perform basalto.recusa('Nenhuma linha foi reconhecida agora.'); end if; return jsonb_build_object('n', n);
end $$;
create or replace function basalto.f_extrato_fora(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.extrato_linhas := basalto.linha_de(basalto.u(p, 'id'));
begin
  if basalto.b(p, 'voltar') then
    if x.situacao = 'pendente' then perform basalto.recusa('Esta linha já espera conferência.'); end if;
    -- o lançamento continua pago; quem desfaz pagamento é o estorno, com motivo
    if x.lancamento_id is not null then update basalto.lancamentos set conciliacao = 'pendente' where id = x.lancamento_id; end if;
    update basalto.extrato_linhas set situacao = 'pendente', motivo = null, lancamento_id = null, conferida_por = null, conferida_em = null where id = x.id;
  else
    if x.situacao <> 'pendente' then perform basalto.recusa('Esta linha já foi conferida.'); end if;
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga por que ela fica de fora.', 'motivo'); end if;
    update basalto.extrato_linhas set situacao = 'fora', motivo = basalto.t(p, 'motivo'), conferida_por = basalto.eu(), conferida_em = now() where id = x.id;
  end if;
  perform basalto.registrar('extrato.fora', 'extrato', x.id::text, basalto.fmt_rs(x.valor) || ' de ' || basalto.fmt_d(x.data) || case when basalto.b(p, 'voltar') then ' voltou para conferir' else ' de fora: ' || basalto.t(p, 'motivo') end); return '{}';
end $$;
create or replace function basalto.f_extrato_regra_apagar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r basalto.extrato_regras;
begin
  delete from basalto.extrato_regras where id = basalto.u(p, 'id') returning * into r; if r.id is null then perform basalto.recusa('Regra não encontrada.'); end if;
  perform basalto.registrar('extrato.regra', 'extrato', r.id::text, 'Regra apagada: ' || r.contem); return '{}';
end $$;
create or replace function basalto.f_conta_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'id');
begin
  if length(coalesce(basalto.t(p, 'nome'), '')) not between 2 and 60 then perform basalto.recusa('Dê um nome de 2 a 60 letras.', 'nome'); end if;
  if exists (select 1 from basalto.contas where titular = basalto.emissora() and nome = basalto.t(p, 'nome') and id is distinct from v) then perform basalto.recusa('Já existe uma conta com este nome.', 'nome'); end if;
  if v is null then insert into basalto.contas (titular, nome) values (basalto.emissora(), basalto.t(p, 'nome')) returning id into v;
  else update basalto.contas set nome = basalto.t(p, 'nome'), ativa = basalto.b(p, 'ativa', true) where id = v; if not found then perform basalto.recusa('Conta não encontrada.'); end if; end if;
  perform basalto.registrar('conta.salvar', 'conta', v::text, basalto.t(p, 'nome')); return jsonb_build_object('id', v);
end $$;

-- a conferência antiga, que não guardava nada, sai
delete from basalto.api_acoes where acao in ('conciliar_sugerir','conciliar'); drop function basalto.f_conciliar_sugerir(jsonb); drop function basalto.f_conciliar(jsonb);

-- o resumo do financeiro mostra o que o banco disse por último
alter function basalto.f_financeiro(jsonb) rename to financeiro_base;
create or replace function basalto.f_financeiro(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select basalto.financeiro_base(p) || case when basalto.ve_dinheiro() then jsonb_build_object('banco', (select jsonb_build_object('saldo', sum(saldo), 'saldo_em', min(saldo_em), 'contas', count(*), 'pendentes', (select count(*) from basalto.extrato_linhas where situacao = 'pendente')) from basalto.contas where ativa)) else '{}' end $$;

-- órgão novo sempre diz de que tipo é: vigilância municipal não é o padrão de ninguém
alter function basalto.f_orgao_salvar(jsonb) rename to orgao_salvar_base;
create or replace function basalto.f_orgao_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if basalto.u(p, 'id') is null and basalto.t(p, 'nome') is not null and basalto.t(p, 'tipo') is null then perform basalto.recusa('Escolha o tipo do órgão.', 'tipo'); end if; return basalto.orgao_salvar_base(p);
end $$;

create or replace function basalto.itens_caixa_extrato() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb) language plpgsql stable security definer set search_path = '' as $$
declare n integer; v date; h date := basalto.hoje();
begin
  if not basalto.ve_dinheiro() or not basalto.cuida(basalto.emissora()) then return; end if;      -- a conta é uma só: o aviso também
  select count(*), min(data) into n, v from basalto.extrato_linhas where situacao = 'pendente';
  if n > 0 then return query select 'extrato:pendentes', 'fazer', 'Conferir o extrato do banco', n || case n when 1 then ' linha' else ' linhas' end || ' desde ' || basalto.fmt_d(v), 'Conferir', 'financeiro/extrato', null::date, 46, 'neutro', null::jsonb; end if;
  return query select 'extrato-velho:' || c.id, 'avisos', 'Trazer o extrato do banco', c.nome || ' · o último vai até ' || basalto.fmt_d(z.ate), 'Trazer', 'financeiro/extrato', null::date, 30, 'neutro', null::jsonb from basalto.contas c, lateral (select max(data) ate from basalto.extrato_linhas where conta_id = c.id) z where c.ativa and z.ate < h - 20;
end $$;
alter function basalto.itens_caixa() rename to itens_caixa_ate_nota;
create or replace function basalto.itens_caixa() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb) language sql stable security definer set search_path = '' as $$
  select * from basalto.itens_caixa_ate_nota() union all select * from basalto.itens_caixa_extrato() $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('extrato','leitura','{socia,financeiro}'), ('extrato_receber','escrita','{socia,financeiro}'), ('extrato_conferir','humano','{socia,financeiro}'), ('extrato_lancar','humano','{socia,financeiro}'), ('extrato_lote','humano','{socia,financeiro}'),
  ('extrato_fora','humano','{socia,financeiro}'), ('extrato_regra_apagar','escrita','{socia,financeiro}'), ('conta_salvar','escrita','{socia,financeiro}');
select basalto.fechar_tudo();
