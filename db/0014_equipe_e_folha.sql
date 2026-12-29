-- ============================================================================
-- 0014 · EQUIPE E FOLHA DE PAGAMENTO
-- Uma lista de pessoas para as duas empresas. Cada uma tem quem a contrata e em
-- quais atua. Salário, CPF e conta só para sócia e financeiro; cada pessoa vê o
-- que é dela; a contadora vê a folha fechada.
-- O sistema calcula e registra: não transmite eSocial, FGTS Digital nem DCTFWeb,
-- e não paga ninguém. Quem confere e transmite é a contabilidade.
-- ============================================================================

-- ---------- uma pessoa jurídica só ----------
-- A Basalto é marca da Vitalis: quem contrata, paga, recebe e emite nota é a Vitalis.
-- Razão social, CNPJ e Pix da marca são sempre os de quem emite por ela. Se um dia
-- uma marca tiver CNPJ próprio, basta limpar emite_por.
alter table basalto.empresas add column emite_por text references basalto.empresas(chave), add constraint empresas_emite_ck check (emite_por <> chave);
create or replace function basalto.emissora(p text default null) returns text language sql stable security definer set search_path = '' as $$ select coalesce(emite_por, chave) from basalto.empresas where chave = coalesce(p, basalto.emp()) $$;
create or replace function basalto.marca_segue_emissora() returns trigger language plpgsql security definer set search_path = '' as $$
declare e basalto.empresas;
begin
  if new.emite_por is null then return new; end if;
  select * into e from basalto.empresas where chave = new.emite_por; new.razao_social := e.razao_social; new.documento := e.documento;
  new.dados := (new.dados - 'pix') || jsonb_strip_nulls(jsonb_build_object('pix', e.dados -> 'pix')); return new;
end $$;
create trigger empresas_marca before insert or update on basalto.empresas for each row execute function basalto.marca_segue_emissora();
create or replace function basalto.emissora_mudou() returns trigger language plpgsql security definer set search_path = '' as $$
begin update basalto.empresas set ordem = ordem where emite_por = new.chave; return null; end $$;
create trigger empresas_emissora after update on basalto.empresas for each row when (new.emite_por is null and (old.razao_social, old.documento, old.dados) is distinct from (new.razao_social, new.documento, new.dados)) execute function basalto.emissora_mudou();
update basalto.empresas set emite_por = 'vitalis' where chave = 'basalto';
alter function basalto.f_sessao(jsonb) rename to sessao_base;
create or replace function basalto.f_sessao(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select s || jsonb_build_object('empresas', coalesce((select jsonb_agg(x.e || jsonb_build_object('emite_por', m.emite_por) order by x.n) from jsonb_array_elements(s -> 'empresas') with ordinality x(e, n) join basalto.empresas m on m.chave = x.e ->> 'chave'), '[]')) from basalto.sessao_base(p) s $$;

-- ---------- o que a lei manda é dado, com fonte e data de conferência ----------
create table basalto.referencias (
  id            uuid primary key default gen_random_uuid(),
  tipo          text not null check (tipo in ('inss','irrf')),
  vigente_de    date not null, vigente_ate date,
  dados         jsonb not null,
  fonte         text not null, endereco text,
  conferida_em  date not null, conferida_por integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  constraint referencias_uma_por_inicio unique (tipo, vigente_de),
  check (vigente_ate is null or vigente_ate >= vigente_de)
);
create table basalto.vinculos (
  chave    text primary key check (chave ~ '^[a-z]{2,20}$'),
  nome     text not null, ordem integer not null,
  inss     text not null check (inss in ('progressivo','individual','nao')),   -- individual: 11% até o teto
  irrf     boolean not null,
  fgts     numeric(5,2) not null default 0 check (fgts between 0 and 8),
  fonte    text not null, endereco text, conferida_em date not null,
  pendente text                                                                -- o que a contabilidade ainda precisa confirmar
);
insert into basalto.vinculos (chave, nome, ordem, inss, irrf, fgts, fonte, endereco, conferida_em, pendente) values
  ('prolabore','Pró-labore',1,'individual',true,0,'Decreto 3.048/1999, art. 216, I, "a" e § 26','https://www2.camara.leg.br/legin/fed/decret/1999/decreto-3048-6-maio-1999-368532-normaatualizada-pe.html','2026-12-29',null),
  ('clt','CLT',2,'progressivo',true,8,'Lei 8.036/1990, art. 15; tabela de contribuição do INSS','https://www2.camara.leg.br/legin/fed/lei/1990/lei-8036-11-maio-1990-365155-normaatualizada-pl.html','2026-12-29',null),
  ('aprendiz','Aprendiz',3,'progressivo',true,2,'Lei 8.036/1990, art. 15, § 7º','https://www2.camara.leg.br/legin/fed/lei/1990/lei-8036-11-maio-1990-365155-normaatualizada-pl.html','2026-12-29',null),
  ('estagio','Estágio',4,'nao',true,0,'Receita Federal, Perguntas e Respostas IRPF 2026, pergunta 182','https://www.gov.br/receitafederal/pt-br','2026-12-29','Confirmar com a contabilidade que a bolsa segue sem INSS e sem FGTS.'),
  ('autonomo','Autônomo',5,'individual',true,0,'Decreto 3.048/1999, art. 216, I, "a" e § 26','https://www2.camara.leg.br/legin/fed/decret/1999/decreto-3048-6-maio-1999-368532-normaatualizada-pe.html','2026-12-29','Confirmar com a contabilidade se há ISS a reter na cidade.'),
  ('pj','Pessoa jurídica',6,'nao',false,0,'Pagamento contra nota fiscal, sem folha',null,'2026-12-29','Confirmar com a contabilidade se há retenção na nota.');
insert into basalto.referencias (tipo, vigente_de, vigente_ate, dados, fonte, endereco, conferida_em) values
  ('inss','2026-01-01','2026-12-31','{"faixas":[{"ate":1621.00,"aliquota":7.5},{"ate":2902.84,"aliquota":9},{"ate":4354.27,"aliquota":12},{"ate":8475.55,"aliquota":14}],"individual":11}',
    'Portaria Interministerial MPS/MF nº 13, de 9 de janeiro de 2026','https://www.gov.br/inss/pt-br/direitos-e-deveres/inscricao-e-contribuicao/tabela-de-contribuicao-mensal','2026-12-29'),
  ('irrf','2026-01-01',null,'{"faixas":[{"ate":2428.80,"aliquota":0,"deducao":0},{"ate":2826.65,"aliquota":7.5,"deducao":182.16},{"ate":3751.05,"aliquota":15,"deducao":394.16},{"ate":4664.68,"aliquota":22.5,"deducao":675.49},{"ate":null,"aliquota":27.5,"deducao":908.73}],"dependente":189.59,"simplificado":607.20,"reducao":{"zera_ate":5000,"maximo":312.89,"ate":7350,"fixo":978.62,"fator":0.133145}}',
    'Leis 15.191/2025 e 15.270/2025; tabela da Receita Federal para 2026','https://www.gov.br/receitafederal/pt-br/assuntos/meu-imposto-de-renda/tabelas/2026','2026-12-29');
create or replace function basalto.referencia_de(p_tipo text, p_dia date) returns basalto.referencias language sql stable security definer set search_path = '' as $$
  select * from basalto.referencias where tipo = p_tipo and vigente_de <= p_dia and (vigente_ate is null or vigente_ate >= p_dia) order by vigente_de desc limit 1 $$;

-- ---------- as contas, puras: entra número, sai número ----------
create or replace function basalto.inss_progressivo(p_valor numeric, r jsonb) returns numeric language sql immutable set search_path = '' as $$
  select coalesce(round(sum(greatest(least(p_valor, z.ate) - z.de, 0) * z.aliquota / 100), 2), 0) from (
    select (x ->> 'ate')::numeric ate, (x ->> 'aliquota')::numeric aliquota, coalesce(lag((x ->> 'ate')::numeric) over (order by n), 0) de from jsonb_array_elements(r -> 'faixas') with ordinality f(x, n)) z $$;
create or replace function basalto.inss_individual(p_valor numeric, r jsonb) returns numeric language sql immutable set search_path = '' as $$
  select round(least(p_valor, (r #>> '{faixas,-1,ate}')::numeric) * (r ->> 'individual')::numeric / 100, 2) $$;
create or replace function basalto.irrf_mensal(p_rendimento numeric, p_inss numeric, p_dependentes integer, r jsonb) returns jsonb language plpgsql immutable set search_path = '' as $$
declare v_legal numeric := p_inss + p_dependentes * (r ->> 'dependente')::numeric; v_simples numeric := (r ->> 'simplificado')::numeric; v_base numeric; v_imposto numeric; v_red numeric := 0; q jsonb := r -> 'reducao';
begin
  v_base := greatest(p_rendimento - greatest(v_legal, v_simples), 0);
  select greatest(round(v_base * (x ->> 'aliquota')::numeric / 100 - (x ->> 'deducao')::numeric, 2), 0) into v_imposto
    from jsonb_array_elements(r -> 'faixas') with ordinality f(x, n) where x ->> 'ate' is null or v_base <= (x ->> 'ate')::numeric order by n limit 1;
  if q is not null then
    if p_rendimento <= (q ->> 'zera_ate')::numeric then v_red := least(v_imposto, (q ->> 'maximo')::numeric);
    elsif p_rendimento <= (q ->> 'ate')::numeric then v_red := least(v_imposto, greatest(round((q ->> 'fixo')::numeric - (q ->> 'fator')::numeric * p_rendimento, 2), 0)); end if;
  end if;
  return jsonb_build_object('base', v_base, 'desconto', case when v_legal >= v_simples then 'legal' else 'simplificado' end, 'imposto', v_imposto, 'reducao', v_red, 'valor', v_imposto - v_red);
end $$;
-- salário: até o quinto dia útil do mês seguinte (CLT, art. 459, § 1º). O sábado conta; caindo nele, adianta para sexta.
create or replace function basalto.quinto_dia_util(p_mes date) returns date language plpgsql stable security definer set search_path = '' as $$
declare d date := (date_trunc('month', p_mes) + interval '1 month')::date - 1; n integer := 0;
begin
  while n < 5 loop d := d + 1; if extract(isodow from d) < 7 and not exists (select 1 from basalto.feriados f where f.data = d and f.municipio = '') then n := n + 1; end if; end loop;
  return basalto.util_ate(d);
end $$;
-- guia que vence em dia sem banco sai no dia útil anterior
create or replace function basalto.util_ate(p_dia date) returns date language plpgsql stable security definer set search_path = '' as $$
declare d date := p_dia; begin while not basalto.dia_util(d) loop d := d - 1; end loop; return d; end $$;

-- ---------- pessoas ----------
create table basalto.colaboradores (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),              -- quem contrata e paga
  atua_em       text[] not null,
  registro      integer references basalto.membros(registro),                  -- se entra no sistema
  nome          text not null check (length(nome) between 2 and 120),
  vinculo       text not null references basalto.vinculos(chave),
  cargo         text not null, conselho text,                                  -- CAU, CREA
  situacao      text not null default 'ativo' check (situacao in ('ativo','afastado','desligado')),
  documento     text, nascimento date, email text, telefone text, endereco text,
  razao_social  text, documento_pj text,
  admissao      date not null, desligamento date, desligamento_motivo text,
  carga_semanal numeric(4,1) check (carga_semanal between 1 and 44),
  dependentes   integer not null default 0 check (dependentes between 0 and 20),
  calculo       text not null default 'sistema' check (calculo in ('sistema','contadora')),
  ferias_ajuste integer not null default 0 check (ferias_ajuste between -400 and 400),   -- dias tirados antes de usar o sistema
  pix           text, observacao text,
  centro_id     uuid not null default basalto.centro_padrao() references basalto.centros_custo(id),
  criado_em     timestamptz not null default now(),
  constraint colab_documento_ck check (documento is null or documento ~ '^[0-9]{11}$'),
  constraint colab_documento_pj_ck check (documento_pj is null or documento_pj ~ '^[0-9A-Z]{12}[0-9]{2}$'),
  constraint colab_desligado_ck check ((situacao = 'desligado') = (desligamento is not null)),
  constraint colab_datas_ck check (desligamento is null or desligamento >= admissao)
);
create unique index colab_documento_uk on basalto.colaboradores (documento) where documento is not null and situacao <> 'desligado';
create unique index colab_registro_uk on basalto.colaboradores (registro) where registro is not null and situacao <> 'desligado';
create table basalto.remuneracoes (
  id uuid primary key default gen_random_uuid(),
  colaborador_id uuid not null references basalto.colaboradores(id),
  desde date not null, valor numeric(14,2) not null check (valor > 0), motivo text,
  registrada_por integer references basalto.membros(registro), criado_em timestamptz not null default now(),
  constraint remuneracao_uma_por_dia unique (colaborador_id, desde)
);
create table basalto.ausencias (
  id uuid primary key default gen_random_uuid(),
  colaborador_id uuid not null references basalto.colaboradores(id),
  tipo text not null check (tipo in ('ferias','licenca','atestado','folga','falta')),
  inicio date not null, fim date not null,
  situacao text not null default 'pedida' check (situacao in ('pedida','aprovada','recusada','cancelada')),
  nota text, resposta text,
  pedida_por integer references basalto.membros(registro), decidida_por integer references basalto.membros(registro), decidida_em timestamptz,
  criado_em timestamptz not null default now(),
  constraint ausencia_datas_ck check (fim >= inicio and fim - inicio < 366)
);
create index ausencias_pessoa_ix on basalto.ausencias (colaborador_id, inicio desc);
create table basalto.colaborador_documentos (
  id uuid primary key default gen_random_uuid(),
  colaborador_id uuid not null references basalto.colaboradores(id),
  nome text not null, link text, emitido_em date, vence_em date, nota text, criado_em timestamptz not null default now()
);
create index colab_documentos_ix on basalto.colaborador_documentos (colaborador_id);

-- ---------- folha ----------
create table basalto.folhas (
  id uuid primary key default gen_random_uuid(),
  empresa text not null references basalto.empresas(chave),
  competencia date not null check (extract(day from competencia) = 1),
  tipo text not null default 'mensal' check (tipo in ('mensal','decimo','ferias','rescisao')),
  estado text not null default 'aberta' check (estado in ('aberta','fechada')),
  pagar_em date not null,
  guias jsonb not null default '[]'::jsonb,                                    -- o que a contadora informou: [{nome, valor, vence_em}]
  referencias jsonb,                                                           -- tabelas usadas, congeladas no fechamento
  fechada_por integer references basalto.membros(registro), fechada_em timestamptz,
  criado_em timestamptz not null default now(),
  constraint folha_unica unique (empresa, competencia, tipo),
  constraint folha_fechada_ck check ((estado = 'fechada') = (fechada_por is not null))
);
create table basalto.folha_itens (
  id uuid primary key default gen_random_uuid(),
  folha_id uuid not null references basalto.folhas(id),
  colaborador_id uuid not null references basalto.colaboradores(id),
  vinculo text not null references basalto.vinculos(chave), cargo text, dependentes integer not null default 0,
  origem text not null default 'sistema' check (origem in ('sistema','contadora')),
  base numeric(14,2) not null default 0 check (base >= 0),
  extras jsonb not null default '[]'::jsonb,                                   -- [{nome, tipo: provento|desconto, valor, incide}]
  bruto numeric(14,2) not null default 0, inss numeric(14,2) not null default 0 check (inss >= 0), irrf numeric(14,2) not null default 0 check (irrf >= 0),
  fgts numeric(14,2) not null default 0 check (fgts >= 0), outros numeric(14,2) not null default 0, liquido numeric(14,2) not null default 0,
  detalhe jsonb not null default '{}'::jsonb, aviso text, nota text,
  constraint folha_uma_vez_por_pessoa unique (folha_id, colaborador_id)
);
create index folha_itens_pessoa_ix on basalto.folha_itens (colaborador_id);
alter table basalto.lancamentos add column folha_id uuid references basalto.folhas(id), add column folha_item_id uuid references basalto.folha_itens(id);
create index lancamentos_folha_ix on basalto.lancamentos (folha_id) where folha_id is not null;
create unique index lancamentos_folha_item_uk on basalto.lancamentos (folha_item_id) where folha_item_id is not null and situacao not in ('cancelado','estornado');
insert into basalto.dominios (empresa, tipo, chave, nome, ordem) values ('vitalis','categoria','pessoal','Pessoal',12), ('basalto','categoria','pessoal','Pessoal',12);

-- ---------- quem pode ver o quê ----------
-- dado pessoal e salário não saem por assistente nem automação
create or replace function basalto.so_pessoa() returns void language plpgsql stable security definer set search_path = '' as $$
begin if not basalto.ato_humano() then perform basalto.recusa('Dado de colaborador só aparece para uma pessoa, na tela.'); end if; end $$;
create or replace function basalto.colaborador_de(p_id uuid) returns basalto.colaboradores language plpgsql security definer set search_path = '' as $$
declare r basalto.colaboradores;
begin select * into r from basalto.colaboradores where id = p_id for update; if not found then perform basalto.recusa('Pessoa não encontrada.'); end if;
  perform set_config('basalto.empresa', r.empresa, true); return r; end $$;
create or replace function basalto.folha_de(p_id uuid, p_aberta boolean default false) returns basalto.folhas language plpgsql security definer set search_path = '' as $$
declare r basalto.folhas;
begin select * into r from basalto.folhas where id = p_id for update; if not found then perform basalto.recusa('Folha não encontrada.'); end if;
  if p_aberta and r.estado <> 'aberta' then perform basalto.recusa('Esta folha está fechada. Reabra para mudar.'); end if;
  perform set_config('basalto.empresa', r.empresa, true); return r; end $$;
create or replace function basalto.remuneracao_em(p_id uuid, p_dia date) returns numeric language sql stable security definer set search_path = '' as $$
  select valor from basalto.remuneracoes where colaborador_id = p_id and desde <= p_dia order by desde desc limit 1 $$;
-- férias (CLT, arts. 129, 130 e 134): 30 dias a cada 12 meses, tirados nos 12 seguintes. Falta que reduz o direito é com a contabilidade.
create or replace function basalto.ferias_de(c basalto.colaboradores) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare n integer; v_tirados integer; v_saldo integer;
begin
  if c.vinculo not in ('clt','aprendiz') or c.situacao = 'desligado' then return null; end if;
  n := extract(year from age(basalto.hoje(), c.admissao)); v_tirados := c.ferias_ajuste + coalesce((select sum(fim - inicio + 1) from basalto.ausencias where colaborador_id = c.id and tipo = 'ferias' and situacao = 'aprovada'), 0); v_saldo := n * 30 - v_tirados;
  return jsonb_build_object('saldo', v_saldo, 'proximo', (c.admissao + make_interval(years => n + 1))::date,
    'limite', case when v_saldo > 0 then (c.admissao + make_interval(years => n - ((v_saldo - 1) / 30) + 1))::date end);
end $$;
create or replace function basalto.demonstrativo(i basalto.folha_itens) returns jsonb language sql stable security definer set search_path = '' as $$
  select to_jsonb(i) || jsonb_build_object('nome', c.nome, 'vinculo_nome', v.nome, 'competencia', f.competencia, 'tipo', f.tipo, 'empresa', f.empresa, 'pagar_em', f.pagar_em, 'documento', c.documento, 'razao_social', c.razao_social, 'documento_pj', c.documento_pj,
      'pago_em', (select l.pago_em from basalto.lancamentos l where l.folha_item_id = i.id and l.situacao = 'pago'))
  from basalto.folhas f, basalto.colaboradores c, basalto.vinculos v where f.id = i.folha_id and c.id = i.colaborador_id and v.chave = i.vinculo $$;

create or replace function basalto.f_equipe(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_din boolean := basalto.ve_dinheiro() and basalto.ato_humano(); h date := basalto.hoje(); eu basalto.colaboradores;
begin
  select * into eu from basalto.colaboradores where registro = basalto.eu() and situacao <> 'desligado';
  return jsonb_build_object('hoje', h,
    'pessoas', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'cargo', c.cargo, 'conselho', c.conselho, 'empresa', c.empresa, 'atua_em', c.atua_em, 'situacao', c.situacao, 'email', c.email, 'registro', c.registro, 'eu', c.id is not distinct from eu.id,
        'fora', (select jsonb_build_object('inicio', a.inicio, 'fim', a.fim) from basalto.ausencias a where a.colaborador_id = c.id and a.situacao = 'aprovada' and a.fim >= h order by a.inicio limit 1))
      || case when v_din then jsonb_build_object('vinculo', c.vinculo, 'vinculo_nome', v.nome, 'admissao', c.admissao, 'desligamento', c.desligamento, 'remuneracao', basalto.remuneracao_em(c.id, h), 'ferias', basalto.ferias_de(c)) else '{}' end order by c.situacao = 'desligado', c.nome)
      from basalto.colaboradores c join basalto.vinculos v on v.chave = c.vinculo where v_din or c.situacao <> 'desligado'), '[]'),
    -- o motivo da ausência é da pessoa e de quem cuida da folha; o resto da equipe só sabe quando ela volta
    'ausencias', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'colaborador_id', a.colaborador_id, 'nome', c.nome, 'empresa', c.empresa, 'inicio', a.inicio, 'fim', a.fim, 'dias', a.fim - a.inicio + 1, 'situacao', a.situacao, 'minha', a.colaborador_id is not distinct from eu.id)
      || case when v_din or a.colaborador_id = eu.id then jsonb_build_object('tipo', a.tipo, 'nota', a.nota, 'resposta', a.resposta) else '{}' end order by a.situacao = 'pedida' desc, a.inicio desc)
      from basalto.ausencias a join basalto.colaboradores c on c.id = a.colaborador_id where v_din or a.colaborador_id = eu.id or (a.situacao = 'aprovada' and a.fim >= h)), '[]'),
    'eu', case when eu.id is not null and basalto.ato_humano() then jsonb_build_object('id', eu.id, 'nome', eu.nome, 'ferias', basalto.ferias_de(eu),
      'pagamentos', coalesce((select jsonb_agg(basalto.demonstrativo(i) order by f.competencia desc) from basalto.folha_itens i join basalto.folhas f on f.id = i.folha_id where i.colaborador_id = eu.id and f.estado = 'fechada'), '[]')) end,
    'vinculos', (select jsonb_agg(to_jsonb(v) order by v.ordem) from basalto.vinculos v), 'centros', case when v_din then (select jsonb_agg(jsonb_build_object('id', k.id, 'nome', k.nome) order by k.ordem) from basalto.centros_custo k where k.ativo) end,
    'acessos', case when v_din then (select jsonb_agg(jsonb_build_object('registro', m.registro, 'nome', m.nome) order by m.nome) from basalto.membros m where m.ativo and not m.externo) end);
end $$;
create or replace function basalto.f_colaborador(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores;
begin
  perform basalto.so_pessoa(); select * into c from basalto.colaboradores where id = basalto.u(p, 'id'); if not found then perform basalto.recusa('Pessoa não encontrada.'); end if;
  return jsonb_build_object('hoje', basalto.hoje(), 'pessoa', to_jsonb(c) || jsonb_build_object('remuneracao', basalto.remuneracao_em(c.id, basalto.hoje()), 'ferias', basalto.ferias_de(c), 'acesso', basalto.nome_de(c.registro), 'centro', (select nome from basalto.centros_custo where id = c.centro_id)),
    'vinculo', (select to_jsonb(v) from basalto.vinculos v where v.chave = c.vinculo),
    'remuneracoes', coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object('quem', basalto.nome_de(r.registrada_por)) order by r.desde desc) from basalto.remuneracoes r where r.colaborador_id = c.id), '[]'),
    'ausencias', coalesce((select jsonb_agg(to_jsonb(a) || jsonb_build_object('dias', a.fim - a.inicio + 1) order by a.inicio desc) from basalto.ausencias a where a.colaborador_id = c.id), '[]'),
    'documentos', coalesce((select jsonb_agg(to_jsonb(d) order by d.vence_em nulls last, d.nome) from basalto.colaborador_documentos d where d.colaborador_id = c.id), '[]'),
    'pagamentos', coalesce((select jsonb_agg(basalto.demonstrativo(i) order by f.competencia desc) from basalto.folha_itens i join basalto.folhas f on f.id = i.folha_id where i.colaborador_id = c.id and f.estado = 'fechada'), '[]'));
end $$;

create or replace function basalto.cpf_ok(p text) returns boolean language plpgsql immutable set search_path = '' as $$
declare s integer; r integer; k integer;
begin
  if p !~ '^[0-9]{11}$' or p ~ '^(.)\1{10}$' then return false; end if;
  for k in 9..10 loop select sum(substr(p, i, 1)::integer * (k + 2 - i)) into s from generate_series(1, k) i; r := (s * 10) % 11 % 10; if r <> substr(p, k + 1, 1)::integer then return false; end if; end loop;
  return true;
end $$;
create or replace function basalto.f_colaborador_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores; v_doc text := basalto.digitos(basalto.t(p, 'documento')); v_pj text := basalto.digitos(basalto.t(p, 'documento_pj')); v_aqui text := coalesce(basalto.t(p, 'empresa'), basalto.emp()); v_emp text := basalto.emissora(v_aqui); v_atua text[] := basalto.lista(p, 'atua_em'); v_novo boolean := basalto.u(p, 'id') is null;
begin
  perform basalto.so_pessoa();
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Informe o nome.', 'nome'); end if;
  if basalto.t(p, 'cargo') is null then perform basalto.recusa('Informe o cargo ou a função.', 'cargo'); end if;
  if basalto.d(p, 'admissao') is null then perform basalto.recusa('Informe quando começou.', 'admissao'); end if;
  if not exists (select 1 from basalto.vinculos where chave = basalto.t(p, 'vinculo')) then perform basalto.recusa('Escolha o vínculo.', 'vinculo'); end if;
  if v_emp is null then perform basalto.recusa('Escolha quem contrata.', 'empresa'); end if;
  if v_doc is not null and not basalto.cpf_ok(v_doc) then perform basalto.recusa('Este CPF não confere.', 'documento'); end if;
  -- quem contrata é a pessoa jurídica; onde a pessoa atua é outra coisa
  select array_agg(distinct x) into v_atua from unnest(case when coalesce(cardinality(v_atua), 0) = 0 then array[v_aqui] else v_atua end) x where x in (select chave from basalto.empresas);
  if v_novo then
    insert into basalto.colaboradores (empresa, atua_em, nome, vinculo, cargo, admissao) values (v_emp, v_atua, basalto.t(p, 'nome'), basalto.t(p, 'vinculo'), basalto.t(p, 'cargo'), basalto.d(p, 'admissao')) returning * into c; perform set_config('basalto.empresa', v_emp, true);
  else
    c := basalto.colaborador_de(basalto.u(p, 'id'));
    if c.empresa <> v_emp and exists (select 1 from basalto.folha_itens i join basalto.folhas f on f.id = i.folha_id where i.colaborador_id = c.id and f.estado = 'aberta') then perform basalto.recusa('Há folha aberta com esta pessoa. Feche a folha antes de trocar a empresa.', 'empresa'); end if;
  end if;
  update basalto.colaboradores set empresa = v_emp, atua_em = v_atua, registro = basalto.i(p, 'registro'), nome = basalto.t(p, 'nome'), vinculo = basalto.t(p, 'vinculo'), cargo = basalto.t(p, 'cargo'), conselho = basalto.t(p, 'conselho'), documento = v_doc, nascimento = basalto.d(p, 'nascimento'), email = lower(basalto.t(p, 'email')),
    telefone = basalto.t(p, 'telefone'), endereco = basalto.t(p, 'endereco'), razao_social = basalto.t(p, 'razao_social'), documento_pj = v_pj, admissao = basalto.d(p, 'admissao'), carga_semanal = basalto.n(p, 'carga_semanal'), dependentes = coalesce(basalto.i(p, 'dependentes'), 0), calculo = coalesce(basalto.t(p, 'calculo'), 'sistema'),
    ferias_ajuste = coalesce(basalto.i(p, 'ferias_ajuste'), 0), pix = basalto.t(p, 'pix'), observacao = basalto.t(p, 'observacao'), centro_id = coalesce(basalto.u(p, 'centro_id'), centro_id), situacao = case when situacao = 'desligado' then situacao when basalto.b(p, 'afastado') then 'afastado' else 'ativo' end where id = c.id;
  if v_novo and basalto.n(p, 'remuneracao') is not null then
    if not basalto.tem('socia') then perform basalto.recusa('Só a sócia define a remuneração. Salve sem o valor.', 'remuneracao'); end if;
    insert into basalto.remuneracoes (colaborador_id, desde, valor, motivo, registrada_por) values (c.id, basalto.d(p, 'admissao'), basalto.n(p, 'remuneracao'), 'Valor de entrada', basalto.eu());
  end if;
  -- a trilha diz quem mexeu, sem repetir CPF, conta nem valor
  perform basalto.registrar('colaborador.salvar', 'colaborador', c.id::text, case when v_novo then 'Cadastro de ' else 'Ficha atualizada: ' end || basalto.t(p, 'nome')); return jsonb_build_object('id', c.id);
end $$;
create or replace function basalto.f_remuneracao_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores := basalto.colaborador_de(basalto.u(p, 'id')); v date := basalto.d(p, 'desde');
begin
  if v is null then perform basalto.recusa('Informe desde quando vale.', 'desde'); end if;
  if coalesce(basalto.n(p, 'valor'), 0) <= 0 then perform basalto.recusa('Informe o valor por mês.', 'valor'); end if;
  if v < c.admissao then perform basalto.recusa('A data é anterior à entrada da pessoa.', 'desde'); end if;
  if exists (select 1 from basalto.folha_itens i join basalto.folhas f on f.id = i.folha_id where i.colaborador_id = c.id and f.estado = 'fechada' and f.tipo = 'mensal' and (f.competencia + interval '1 month')::date > v) then perform basalto.recusa('Já há folha fechada neste período. Use uma data depois dela, ou lance a diferença na próxima folha.', 'desde'); end if;
  insert into basalto.remuneracoes (colaborador_id, desde, valor, motivo, registrada_por) values (c.id, v, basalto.n(p, 'valor'), basalto.t(p, 'motivo'), basalto.eu()) on conflict (colaborador_id, desde) do update set valor = excluded.valor, motivo = excluded.motivo, registrada_por = excluded.registrada_por;
  perform basalto.registrar('colaborador.remuneracao', 'colaborador', c.id::text, 'Remuneração de ' || c.nome || ' alterada a partir de ' || basalto.fmt_d(v)); return '{}';
end $$;
create or replace function basalto.f_colaborador_desligar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores := basalto.colaborador_de(basalto.u(p, 'id'));
begin
  if basalto.b(p, 'voltar') then
    if c.situacao <> 'desligado' then perform basalto.recusa('Esta pessoa está ativa.'); end if;
    update basalto.colaboradores set situacao = 'ativo', desligamento = null, desligamento_motivo = null where id = c.id; perform basalto.registrar('colaborador.voltar', 'colaborador', c.id::text, c.nome || ' voltou à equipe'); return '{}';
  end if;
  if c.situacao = 'desligado' then perform basalto.recusa('Esta pessoa já saiu.'); end if;
  if basalto.d(p, 'desligamento') is null then perform basalto.recusa('Informe o último dia.', 'desligamento'); end if;
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
  update basalto.colaboradores set situacao = 'desligado', desligamento = basalto.d(p, 'desligamento'), desligamento_motivo = basalto.t(p, 'motivo') where id = c.id;
  update basalto.ausencias set situacao = 'cancelada' where colaborador_id = c.id and inicio > basalto.d(p, 'desligamento') and situacao in ('pedida','aprovada');
  perform basalto.registrar('colaborador.desligar', 'colaborador', c.id::text, c.nome || ' saiu em ' || basalto.fmt_d(basalto.d(p, 'desligamento'))); return '{}';
end $$;
create or replace function basalto.f_ausencia_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores; v_id uuid; v_din boolean := basalto.ve_dinheiro(); a basalto.ausencias;
begin
  perform basalto.so_pessoa();
  if basalto.u(p, 'cancelar') is not null then
    select * into a from basalto.ausencias where id = basalto.u(p, 'cancelar') for update; if a.id is null then perform basalto.recusa('Ausência não encontrada.'); end if; c := basalto.colaborador_de(a.colaborador_id);
    if not v_din and (c.registro is distinct from basalto.eu() or a.situacao <> 'pedida') then perform basalto.recusa('Só dá para cancelar o próprio pedido, antes da resposta.'); end if;
    if a.situacao not in ('pedida','aprovada') then perform basalto.recusa('Este pedido já foi encerrado.'); end if;
    update basalto.ausencias set situacao = 'cancelada' where id = a.id; perform basalto.registrar('ausencia.cancelar', 'colaborador', c.id::text, 'Ausência cancelada: ' || c.nome); return '{}';
  end if;
  if v_din and basalto.u(p, 'colaborador_id') is not null then c := basalto.colaborador_de(basalto.u(p, 'colaborador_id'));
  else select * into c from basalto.colaboradores where registro = basalto.eu() and situacao <> 'desligado'; if c.id is null then perform basalto.recusa('O seu acesso ainda não está ligado a uma ficha da equipe. Peça a quem administra.'); end if; perform set_config('basalto.empresa', c.empresa, true); end if;
  if basalto.d(p, 'inicio') is null then perform basalto.recusa('Informe o primeiro dia.', 'inicio'); end if;
  if coalesce(basalto.d(p, 'fim'), basalto.d(p, 'inicio')) < basalto.d(p, 'inicio') then perform basalto.recusa('O último dia vem depois do primeiro.', 'fim'); end if;
  if basalto.d(p, 'inicio') < c.admissao then perform basalto.recusa('A data é anterior à entrada da pessoa.', 'inicio'); end if;
  if exists (select 1 from basalto.ausencias where colaborador_id = c.id and situacao in ('pedida','aprovada') and inicio <= coalesce(basalto.d(p, 'fim'), basalto.d(p, 'inicio')) and fim >= basalto.d(p, 'inicio')) then perform basalto.recusa('Já há uma ausência nestes dias.', 'inicio'); end if;
  insert into basalto.ausencias (colaborador_id, tipo, inicio, fim, nota, pedida_por) values (c.id, coalesce(basalto.t(p, 'tipo'), 'ferias'), basalto.d(p, 'inicio'), coalesce(basalto.d(p, 'fim'), basalto.d(p, 'inicio')), basalto.t(p, 'nota'), basalto.eu()) returning id into v_id;
  perform basalto.registrar('ausencia.pedir', 'colaborador', c.id::text, 'Ausência de ' || c.nome || ' pedida para ' || basalto.fmt_d(basalto.d(p, 'inicio'))); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_ausencia_decidir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.ausencias; c basalto.colaboradores; v text := basalto.t(p, 'situacao');
begin
  select * into a from basalto.ausencias where id = basalto.u(p, 'id') for update; if a.id is null then perform basalto.recusa('Ausência não encontrada.'); end if; c := basalto.colaborador_de(a.colaborador_id);
  if a.situacao <> 'pedida' then perform basalto.recusa('Este pedido já foi respondido.'); end if;
  if v not in ('aprovada','recusada') or v is null then perform basalto.recusa('Escolha aprovar ou recusar.'); end if;
  if v = 'recusada' and basalto.t(p, 'resposta') is null then perform basalto.recusa('Diga o motivo da recusa.', 'resposta'); end if;
  update basalto.ausencias set situacao = v, resposta = basalto.t(p, 'resposta'), decidida_por = basalto.eu(), decidida_em = now() where id = a.id;
  perform basalto.registrar('ausencia.' || v, 'colaborador', c.id::text, 'Ausência de ' || c.nome || ' ' || v); return '{}';
end $$;
create or replace function basalto.f_colaborador_documento(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores; v_id uuid := basalto.u(p, 'id');
begin
  perform basalto.so_pessoa(); c := basalto.colaborador_de(coalesce(basalto.u(p, 'colaborador_id'), (select colaborador_id from basalto.colaborador_documentos where id = v_id)));
  if basalto.b(p, 'remover') then delete from basalto.colaborador_documentos where id = v_id and colaborador_id = c.id; perform basalto.registrar('colaborador.documento', 'colaborador', c.id::text, 'Documento retirado da ficha de ' || c.nome); return '{}'; end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome ao documento.', 'nome'); end if;
  if basalto.t(p, 'link') is not null and basalto.t(p, 'link') !~* '^https?://' then perform basalto.recusa('O endereço começa com https://', 'link'); end if;
  if v_id is null then insert into basalto.colaborador_documentos (colaborador_id, nome) values (c.id, basalto.t(p, 'nome')) returning id into v_id; end if;
  update basalto.colaborador_documentos set nome = basalto.t(p, 'nome'), link = basalto.t(p, 'link'), emitido_em = basalto.d(p, 'emitido_em'), vence_em = basalto.d(p, 'vence_em'), nota = basalto.t(p, 'nota') where id = v_id and colaborador_id = c.id;
  perform basalto.registrar('colaborador.documento', 'colaborador', c.id::text, 'Documento na ficha de ' || c.nome || ': ' || basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;

-- ============================================================================
-- Folha
-- ============================================================================
create or replace function basalto.folha_calcular(p_item uuid) returns void language plpgsql security definer set search_path = '' as $$
declare i basalto.folha_itens; f basalto.folhas; v basalto.vinculos; ri jsonb; rr jsonb; v_trib numeric; v_livre numeric; v_desc numeric; v_inss numeric := 0; v_ir jsonb := '{"valor":0}';
begin
  select * into i from basalto.folha_itens where id = p_item; select * into f from basalto.folhas where id = i.folha_id; select * into v from basalto.vinculos where chave = i.vinculo;
  if i.origem = 'contadora' then update basalto.folha_itens set liquido = bruto - inss - irrf - outros where id = i.id; return; end if;
  select i.base + coalesce(sum(case when (x ->> 'incide')::boolean then case x ->> 'tipo' when 'provento' then 1 else -1 end * (x ->> 'valor')::numeric end), 0),
    coalesce(sum((x ->> 'valor')::numeric) filter (where x ->> 'tipo' = 'provento' and not (x ->> 'incide')::boolean), 0), coalesce(sum((x ->> 'valor')::numeric) filter (where x ->> 'tipo' = 'desconto' and not (x ->> 'incide')::boolean), 0)
    into v_trib, v_livre, v_desc from jsonb_array_elements(i.extras) x;
  if v_trib < 0 then perform basalto.recusa('Os descontos passam do valor da pessoa.', 'extras'); end if;
  if v.inss <> 'nao' then
    ri := (basalto.referencia_de('inss', f.competencia)).dados; if ri is null then perform basalto.recusa('Não há tabela do INSS para ' || to_char(f.competencia, 'MM/YYYY') || '. Cadastre a nova em Folha, aba Tabelas.', 'competencia'); end if;
    v_inss := case v.inss when 'progressivo' then basalto.inss_progressivo(v_trib, ri) else basalto.inss_individual(v_trib, ri) end;
  end if;
  if v.irrf then
    rr := (basalto.referencia_de('irrf', f.competencia)).dados; if rr is null then perform basalto.recusa('Não há tabela do imposto de renda para ' || to_char(f.competencia, 'MM/YYYY') || '. Cadastre a nova em Folha, aba Tabelas.', 'competencia'); end if;
    v_ir := basalto.irrf_mensal(v_trib, v_inss, i.dependentes, rr);
  end if;
  update basalto.folha_itens set bruto = v_trib + v_livre, inss = v_inss, irrf = (v_ir ->> 'valor')::numeric, fgts = round(v_trib * v.fgts / 100, 2), outros = v_desc, liquido = v_trib + v_livre - v_inss - (v_ir ->> 'valor')::numeric - v_desc,
    detalhe = jsonb_strip_nulls(jsonb_build_object('tributavel', v_trib, 'irrf', case when v.irrf then v_ir end)) where id = i.id;
end $$;
-- traz para a folha quem ainda não está nela e recalcula o resto
create or replace function basalto.folha_completar(f basalto.folhas) returns void language plpgsql security definer set search_path = '' as $$
declare c basalto.colaboradores; v_fim date := (f.competencia + interval '1 month')::date - 1; v_val numeric; v_id uuid;
begin
  if f.tipo = 'mensal' then
    for c in select * from basalto.colaboradores x where x.empresa = f.empresa and x.admissao <= v_fim and (x.desligamento is null or x.desligamento >= f.competencia) and not exists (select 1 from basalto.folha_itens i where i.folha_id = f.id and i.colaborador_id = x.id) order by x.nome loop
      v_val := basalto.remuneracao_em(c.id, v_fim); continue when v_val is null;
      insert into basalto.folha_itens (folha_id, colaborador_id, vinculo, cargo, dependentes, origem, base, bruto, aviso) values (f.id, c.id, c.vinculo, c.cargo, c.dependentes, c.calculo, v_val, case c.calculo when 'contadora' then v_val else 0 end,
        nullif(concat_ws(' ', case when c.admissao > f.competencia then 'Entrou em ' || basalto.fmt_d(c.admissao) || ': confira o valor do mês.' end, case when c.desligamento <= v_fim then 'Saiu em ' || basalto.fmt_d(c.desligamento) || ': confira o valor do mês.' end, case when c.situacao = 'afastado' then 'Está afastada ou afastado: confira o valor do mês.' end,
          case when c.calculo = 'contadora' then 'Preencha com os valores da contabilidade.' end), '')) returning id into v_id;
    end loop;
  end if;
  for v_id in select id from basalto.folha_itens where folha_id = f.id loop perform basalto.folha_calcular(v_id); end loop;
end $$;
create or replace function basalto.f_folha_abrir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_mes date; f basalto.folhas; v_tipo text := coalesce(basalto.t(p, 'tipo'), 'mensal'); n integer;
begin
  perform basalto.so_pessoa();
  if coalesce(basalto.t(p, 'competencia'), '') !~ '^[0-9]{4}-(0[1-9]|1[0-2])(-[0-9]{2})?$' then perform basalto.recusa('Escolha o mês.', 'competencia'); end if;
  v_mes := (left(basalto.t(p, 'competencia'), 7) || '-01')::date;
  if v_mes > basalto.hoje() then perform basalto.recusa('Este mês ainda não começou.', 'competencia'); end if;
  select * into f from basalto.folhas where empresa = basalto.emissora() and competencia = v_mes and tipo = v_tipo; if f.id is not null then return jsonb_build_object('id', f.id, 'ja_existia', true); end if;
  insert into basalto.folhas (empresa, competencia, tipo, pagar_em) values (basalto.emissora(), v_mes, v_tipo, coalesce(basalto.d(p, 'pagar_em'), basalto.quinto_dia_util(v_mes))) returning * into f;
  perform basalto.folha_completar(f); select count(*) into n from basalto.folha_itens where folha_id = f.id;
  if v_tipo = 'mensal' and n = 0 then perform basalto.recusa('Ninguém com remuneração cadastrada neste mês. Cadastre a equipe antes.', 'competencia'); end if;
  perform basalto.registrar('folha.abrir', 'folha', f.id::text, 'Folha de ' || to_char(v_mes, 'MM/YYYY') || ' aberta'); return jsonb_build_object('id', f.id);
end $$;
create or replace function basalto.f_folha(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_cont boolean := not basalto.ve_dinheiro(); f basalto.folhas; h date := basalto.hoje(); v_mes date := date_trunc('month', basalto.hoje())::date;
begin
  perform basalto.so_pessoa();
  if basalto.u(p, 'id') is not null then select * into f from basalto.folhas where id = basalto.u(p, 'id') and (not v_cont or estado = 'fechada'); if f.id is null then perform basalto.recusa('Folha não encontrada.'); end if; end if;
  return jsonb_build_object('hoje', h,
    'folhas', coalesce((select jsonb_agg(to_jsonb(z) order by z.competencia desc, z.empresa = basalto.emp() desc, z.tipo) from (select x.id, x.empresa, x.competencia, x.tipo, x.estado, x.pagar_em, x.fechada_em, count(i.id) pessoas, coalesce(sum(i.bruto), 0) bruto, coalesce(sum(i.liquido), 0) liquido, coalesce(sum(i.inss), 0) inss, coalesce(sum(i.irrf), 0) irrf, coalesce(sum(i.fgts), 0) fgts,
        (select count(*) from basalto.lancamentos l where l.folha_id = x.id and l.situacao in ('previsto','a_vencer')) a_pagar from basalto.folhas x left join basalto.folha_itens i on i.folha_id = x.id where not v_cont or x.estado = 'fechada' group by x.id) z), '[]'),
    'folha', case when f.id is not null then to_jsonb(f) || jsonb_build_object('fechada_por_nome', basalto.nome_de(f.fechada_por),
      'itens', coalesce((select jsonb_agg(basalto.demonstrativo(i) order by c.nome) from basalto.folha_itens i join basalto.colaboradores c on c.id = i.colaborador_id where i.folha_id = f.id), '[]'),
      'lancamentos', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'descricao', l.descricao, 'valor', l.valor, 'vence_em', l.vence_em, 'situacao', l.situacao, 'pago_em', l.pago_em) order by l.vence_em, l.descricao) from basalto.lancamentos l where l.folha_id = f.id and l.situacao <> 'cancelado'), '[]'),
      'faltam', case when v_cont or f.estado = 'fechada' then '[]' else coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'sem_valor', basalto.remuneracao_em(c.id, (f.competencia + interval '1 month')::date - 1) is null) order by c.nome) from basalto.colaboradores c where c.empresa = f.empresa and c.admissao < (f.competencia + interval '1 month')::date and (c.desligamento is null or c.desligamento >= f.competencia) and not exists (select 1 from basalto.folha_itens i where i.folha_id = f.id and i.colaborador_id = c.id)), '[]') end,
      'usadas', coalesce(f.referencias, jsonb_strip_nulls(jsonb_build_object('inss', to_jsonb(basalto.referencia_de('inss', f.competencia)), 'irrf', to_jsonb(basalto.referencia_de('irrf', f.competencia)))))) end,
    'referencias', (select jsonb_agg(to_jsonb(r) || jsonb_build_object('conferida_por_nome', basalto.nome_de(r.conferida_por)) order by r.vigente_de desc, r.tipo) from basalto.referencias r), 'vinculos', (select jsonb_agg(to_jsonb(v) order by v.ordem) from basalto.vinculos v),
    'falta_tabela', (basalto.referencia_de('inss', v_mes)).id is null or (basalto.referencia_de('irrf', v_mes)).id is null);
end $$;
create or replace function basalto.f_folha_item_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare i basalto.folha_itens; f basalto.folhas; c basalto.colaboradores; x jsonb; v_extras jsonb := '[]'; v_origem text;
begin
  perform basalto.so_pessoa();
  if basalto.u(p, 'id') is not null then select * into i from basalto.folha_itens where id = basalto.u(p, 'id'); if i.id is null then perform basalto.recusa('Pagamento não encontrado.'); end if; end if;
  f := basalto.folha_de(coalesce(i.folha_id, basalto.u(p, 'folha_id')), true);
  if basalto.b(p, 'remover') then delete from basalto.folha_itens where id = i.id; perform basalto.registrar('folha.item', 'folha', f.id::text, 'Pessoa retirada da folha de ' || to_char(f.competencia, 'MM/YYYY')); return '{}'; end if;
  if i.id is null then
    select * into c from basalto.colaboradores where id = basalto.u(p, 'colaborador_id') and empresa = f.empresa; if c.id is null then perform basalto.recusa('Escolha uma pessoa contratada por esta empresa.', 'colaborador_id'); end if;
    insert into basalto.folha_itens (folha_id, colaborador_id, vinculo, cargo, dependentes, origem) values (f.id, c.id, c.vinculo, c.cargo, c.dependentes, case when f.tipo = 'mensal' then c.calculo else 'contadora' end) returning * into i;
  end if;
  -- 13º, férias e rescisão têm regra própria: aqui entram só com os valores da contabilidade
  v_origem := case when f.tipo <> 'mensal' then 'contadora' else coalesce(basalto.t(p, 'origem'), i.origem) end;
  if v_origem = 'contadora' then
    if coalesce(basalto.n(p, 'bruto'), 0) <= 0 then perform basalto.recusa('Informe o valor bruto.', 'bruto'); end if;
    update basalto.folha_itens set origem = v_origem, base = basalto.n(p, 'bruto'), extras = '[]', bruto = basalto.n(p, 'bruto'), inss = coalesce(basalto.n(p, 'inss'), 0), irrf = coalesce(basalto.n(p, 'irrf'), 0), fgts = coalesce(basalto.n(p, 'fgts'), 0), outros = coalesce(basalto.n(p, 'outros'), 0), detalhe = '{}', nota = basalto.t(p, 'nota'), aviso = null where id = i.id;
  else
    if coalesce(basalto.n(p, 'base'), 0) <= 0 then perform basalto.recusa('Informe o valor do mês.', 'base'); end if;
    for x in select * from jsonb_array_elements(coalesce(p -> 'extras', '[]')) loop
      continue when basalto.t(x, 'nome') is null and basalto.n(x, 'valor') is null;
      if basalto.t(x, 'nome') is null or coalesce(basalto.n(x, 'valor'), 0) <= 0 then perform basalto.recusa('Cada linha pede nome e valor maior que zero.', 'extras'); end if;
      v_extras := v_extras || jsonb_build_object('nome', left(basalto.t(x, 'nome'), 80), 'tipo', case when basalto.t(x, 'tipo') = 'desconto' then 'desconto' else 'provento' end, 'valor', round(basalto.n(x, 'valor'), 2), 'incide', basalto.b(x, 'incide'));
    end loop;
    update basalto.folha_itens set origem = v_origem, base = basalto.n(p, 'base'), extras = v_extras, dependentes = coalesce(basalto.i(p, 'dependentes'), dependentes), nota = basalto.t(p, 'nota'), aviso = null where id = i.id;
  end if;
  perform basalto.folha_calcular(i.id); select * into i from basalto.folha_itens where id = i.id;
  if i.liquido < 0 then perform basalto.recusa('Os descontos passam do valor da pessoa.', case when v_origem = 'contadora' then 'outros' else 'extras' end); end if;
  perform basalto.registrar('folha.item', 'folha', f.id::text, 'Pagamento conferido na folha de ' || to_char(f.competencia, 'MM/YYYY')); return jsonb_build_object('id', i.id, 'liquido', i.liquido);
end $$;
create or replace function basalto.f_folha_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f basalto.folhas; x jsonb; v jsonb := '[]';
begin
  perform basalto.so_pessoa(); f := basalto.folha_de(basalto.u(p, 'id'), true);
  if basalto.b(p, 'atualizar') then perform basalto.folha_completar(f); return '{}'; end if;
  if basalto.b(p, 'apagar') then
    if exists (select 1 from basalto.lancamentos where folha_id = f.id) then perform basalto.recusa('Esta folha já foi fechada uma vez e fica no histórico.'); end if;
    delete from basalto.folha_itens where folha_id = f.id; delete from basalto.folhas where id = f.id; perform basalto.registrar('folha.apagar', 'folha', f.id::text, 'Folha aberta de ' || to_char(f.competencia, 'MM/YYYY') || ' apagada'); return '{}'; end if;
  if basalto.d(p, 'pagar_em') is null then perform basalto.recusa('Informe o dia do pagamento.', 'pagar_em'); end if;
  for x in select * from jsonb_array_elements(coalesce(p -> 'guias', '[]')) loop
    continue when basalto.t(x, 'nome') is null and basalto.n(x, 'valor') is null;
    if basalto.t(x, 'nome') is null or coalesce(basalto.n(x, 'valor'), 0) <= 0 then perform basalto.recusa('Cada guia pede nome e valor.', 'guias'); end if;
    v := v || jsonb_build_object('nome', left(basalto.t(x, 'nome'), 80), 'valor', round(basalto.n(x, 'valor'), 2), 'vence_em', coalesce(basalto.d(x, 'vence_em'), basalto.util_ate((f.competencia + interval '1 month')::date + 19)));
  end loop;
  update basalto.folhas set pagar_em = basalto.d(p, 'pagar_em'), guias = v where id = f.id; perform basalto.registrar('folha.salvar', 'folha', f.id::text, 'Datas e guias da folha de ' || to_char(f.competencia, 'MM/YYYY')); return '{}';
end $$;
-- Ato humano, da sócia: fechar cria as contas a pagar, uma vez só. Reabrir as cancela, se nada foi pago.
create or replace function basalto.f_folha_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare f basalto.folhas := basalto.folha_de(basalto.u(p, 'id')); m text := to_char(f.competencia, 'MM/YYYY'); v_guia date := basalto.util_ate((f.competencia + interval '1 month')::date + 19); n integer; v_r text; r record;
begin
  if basalto.t(p, 'estado') = 'fechada' and f.estado = 'aberta' then
    perform basalto.folha_completar(f);
    select count(*) into n from basalto.folha_itens where folha_id = f.id; if n = 0 then perform basalto.recusa('A folha está vazia.'); end if;
    select c.nome into v_r from basalto.folha_itens i join basalto.colaboradores c on c.id = i.colaborador_id where i.folha_id = f.id and (i.liquido < 0 or i.bruto <= 0) limit 1; if v_r is not null then perform basalto.recusa('Confira o pagamento de ' || v_r || ': o valor não fecha.'); end if;
    select c.nome into v_r from basalto.folha_itens i join basalto.colaboradores c on c.id = i.colaborador_id where i.folha_id = f.id and i.aviso is not null limit 1; if v_r is not null then perform basalto.recusa('Falta conferir o pagamento de ' || v_r || '. Abra, confira o valor e salve.'); end if;
    insert into basalto.lancamentos (empresa, natureza, categoria, descricao, competencia, valor, vence_em, gatilho, liberado_em, situacao, centro_id, folha_id, folha_item_id)
      select f.empresa, 'despesa', 'pessoal', c.nome || ' · ' || case f.tipo when 'mensal' then lower(v.nome) when 'decimo' then '13º' when 'ferias' then 'férias' else 'rescisão' end || ' ' || m, f.competencia, i.liquido, f.pagar_em, 'data', now(), 'a_vencer', c.centro_id, f.id, i.id from basalto.folha_itens i join basalto.colaboradores c on c.id = i.colaborador_id join basalto.vinculos v on v.chave = i.vinculo where i.folha_id = f.id and i.liquido > 0;
    for r in select * from (select 'INSS descontado da folha' nome, sum(inss) valor, v_guia dia, 'imposto' cat from basalto.folha_itens where folha_id = f.id union all select 'Imposto de renda descontado da folha', sum(irrf), v_guia, 'imposto' from basalto.folha_itens where folha_id = f.id union all select 'FGTS', sum(fgts), v_guia, 'pessoal' from basalto.folha_itens where folha_id = f.id
        union all select basalto.t(x, 'nome'), basalto.n(x, 'valor'), basalto.d(x, 'vence_em'), 'imposto' from jsonb_array_elements(f.guias) x) z where z.valor > 0 loop
      insert into basalto.lancamentos (empresa, natureza, categoria, descricao, competencia, valor, vence_em, gatilho, liberado_em, situacao, folha_id) values (f.empresa, 'despesa', r.cat, r.nome || ' · ' || m, f.competencia, r.valor, r.dia, 'data', now(), 'a_vencer', f.id);
    end loop;
    update basalto.folhas set estado = 'fechada', fechada_por = basalto.eu(), fechada_em = now(), referencias = jsonb_strip_nulls(jsonb_build_object('inss', to_jsonb(basalto.referencia_de('inss', f.competencia)), 'irrf', to_jsonb(basalto.referencia_de('irrf', f.competencia)))) where id = f.id;
    perform basalto.registrar('folha.fechar', 'folha', f.id::text, 'Folha de ' || m || ' fechada com ' || n || case n when 1 then ' pessoa' else ' pessoas' end);
  elsif basalto.t(p, 'estado') = 'aberta' and f.estado = 'fechada' then
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
    if exists (select 1 from basalto.lancamentos where folha_id = f.id and situacao = 'pago') then perform basalto.recusa('Já há pagamento registrado desta folha. Estorne antes, ou acerte a diferença na próxima.'); end if;
    update basalto.lancamentos set situacao = 'cancelado', folha_item_id = null, estorno_motivo = 'Folha reaberta: ' || basalto.t(p, 'motivo') where folha_id = f.id and situacao in ('previsto','a_vencer');
    update basalto.folhas set estado = 'aberta', fechada_por = null, fechada_em = null, referencias = null where id = f.id; perform basalto.registrar('folha.reabrir', 'folha', f.id::text, 'Folha de ' || m || ' reaberta: ' || basalto.t(p, 'motivo'));
  else perform basalto.recusa('Esta folha não pode ir para esse estado agora.'); end if;
  return '{}';
end $$;
-- tabela nova (INSS todo janeiro): quem cadastra declara a fonte e fica como quem conferiu
create or replace function basalto.f_referencia_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_tipo text := basalto.t(p, 'tipo'); v_de date := basalto.d(p, 'vigente_de'); x jsonb; v_ant numeric := 0; v_fx jsonb := '[]'; v_dados jsonb; n integer := 0; v_total integer := jsonb_array_length(coalesce(p -> 'faixas', '[]')); r basalto.referencias;
begin
  if v_tipo is null or v_tipo not in ('inss','irrf') then perform basalto.recusa('Escolha a tabela.', 'tipo'); end if;
  if v_de is null or extract(day from v_de) <> 1 then perform basalto.recusa('A tabela começa no dia primeiro de um mês.', 'vigente_de'); end if;
  if basalto.t(p, 'fonte') is null then perform basalto.recusa('Informe a portaria ou a lei.', 'fonte'); end if;
  if v_total < 2 then perform basalto.recusa('Preencha as faixas.', 'faixas'); end if;
  if exists (select 1 from basalto.folhas where estado = 'fechada' and competencia >= v_de and (basalto.d(p, 'vigente_ate') is null or competencia <= basalto.d(p, 'vigente_ate'))) then perform basalto.recusa('Já há folha fechada neste período com outra tabela.', 'vigente_de'); end if;
  for x in select * from jsonb_array_elements(p -> 'faixas') loop
    n := n + 1;
    if basalto.n(x, 'aliquota') is null or basalto.n(x, 'aliquota') not between 0 and 40 then perform basalto.recusa('Confira a alíquota da faixa ' || n || '.', 'faixas'); end if;
    if basalto.n(x, 'ate') is null and (v_tipo = 'inss' or n < v_total) then perform basalto.recusa('Falta o limite da faixa ' || n || '.', 'faixas'); end if;
    if basalto.n(x, 'ate') <= v_ant then perform basalto.recusa('As faixas vão do menor para o maior valor.', 'faixas'); end if;
    v_ant := coalesce(basalto.n(x, 'ate'), v_ant); v_fx := v_fx || (jsonb_build_object('ate', basalto.n(x, 'ate'), 'aliquota', basalto.n(x, 'aliquota')) || case v_tipo when 'irrf' then jsonb_build_object('deducao', coalesce(basalto.n(x, 'deducao'), 0)) else '{}' end);
  end loop;
  if v_tipo = 'inss' then
    if coalesce(basalto.n(p, 'individual'), 0) <= 0 then perform basalto.recusa('Informe o percentual do pró-labore e do autônomo.', 'individual'); end if; v_dados := jsonb_build_object('faixas', v_fx, 'individual', basalto.n(p, 'individual'));
  else
    if basalto.n(x, 'ate') is not null then perform basalto.recusa('A última faixa do imposto de renda não tem limite.', 'faixas'); end if;
    if basalto.n(p, 'dependente') is null or basalto.n(p, 'simplificado') is null then perform basalto.recusa('Informe o desconto por dependente e o simplificado.', 'dependente'); end if;
    v_dados := jsonb_build_object('faixas', v_fx, 'dependente', basalto.n(p, 'dependente'), 'simplificado', basalto.n(p, 'simplificado')) || case when basalto.n(p, 'red_ate') is not null then jsonb_build_object('reducao', jsonb_build_object('zera_ate', coalesce(basalto.n(p, 'red_zera'), 0), 'maximo', coalesce(basalto.n(p, 'red_maximo'), 0), 'ate', basalto.n(p, 'red_ate'), 'fixo', coalesce(basalto.n(p, 'red_fixo'), 0), 'fator', coalesce(basalto.n(p, 'red_fator'), 0))) else '{}' end;
  end if;
  update basalto.referencias set vigente_ate = v_de - 1 where tipo = v_tipo and vigente_de < v_de and (vigente_ate is null or vigente_ate >= v_de);
  insert into basalto.referencias (tipo, vigente_de, vigente_ate, dados, fonte, endereco, conferida_em, conferida_por) values (v_tipo, v_de, basalto.d(p, 'vigente_ate'), v_dados, basalto.t(p, 'fonte'), basalto.t(p, 'endereco'), basalto.hoje(), basalto.eu())
    on conflict (tipo, vigente_de) do update set vigente_ate = excluded.vigente_ate, dados = excluded.dados, fonte = excluded.fonte, endereco = excluded.endereco, conferida_em = excluded.conferida_em, conferida_por = excluded.conferida_por returning * into r;
  perform basalto.registrar('referencia.salvar', 'referencia', r.id::text, case v_tipo when 'inss' then 'Tabela do INSS' else 'Tabela do imposto de renda' end || ' desde ' || basalto.fmt_d(v_de), null, v_dados); return jsonb_build_object('id', r.id);
end $$;

-- ---------- a caixa passa a avisar também disto ----------
alter function basalto.itens_caixa() rename to itens_caixa_trabalho;
create or replace function basalto.itens_caixa_equipe() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb)
language plpgsql stable security definer set search_path = '' as $$
declare h date := basalto.hoje(); s boolean := basalto.tem('socia'); f boolean := basalto.tem('financeiro'); m date := date_trunc('month', basalto.hoje())::date;
begin
  if s then
    return query select 'aus:' || a.id, 'decidir', 'Pedido de ausência', c.nome || ' · ' || basalto.fmt_d(a.inicio) || case when a.fim > a.inicio then ' a ' || basalto.fmt_d(a.fim) else '' end, 'Responder', 'equipe/ausencias', a.inicio, 66, 'neutro', null::jsonb from basalto.ausencias a join basalto.colaboradores c on c.id = a.colaborador_id where a.situacao = 'pedida' and basalto.cuida(c.empresa);
    return query select 'desl:' || c.id, 'fazer', 'Pessoa saiu e ainda tem acesso', c.nome || ' · saiu em ' || basalto.fmt_d(c.desligamento), 'Revogar o acesso', 'admin/acessos', c.desligamento, 90, 'perigo', null::jsonb from basalto.colaboradores c where c.situacao = 'desligado' and c.desligamento <= h and basalto.cuida(c.empresa)
      and exists (select 1 from basalto.papeis q join basalto.membros b using (registro) where q.registro = c.registro and b.ativo and q.revogado_em is null and (q.vence_em is null or q.vence_em >= h)) and not exists (select 1 from basalto.colaboradores o where o.registro = c.registro and o.situacao <> 'desligado');
  end if;
  if s or f then
    return query select 'folha:' || x.id, case when s then 'decidir' else 'fazer' end, 'Folha aberta para conferir e fechar', to_char(x.competencia, 'MM/YYYY') || case x.tipo when 'mensal' then '' when 'decimo' then ' · 13º' when 'ferias' then ' · férias' else ' · rescisão' end, 'Conferir', 'folha/' || x.id, x.pagar_em, 76, 'acento', null::jsonb from basalto.folhas x where x.estado = 'aberta' and basalto.cuida(x.empresa);
    -- a do mês entra na caixa a partir do dia 20, e a do mês anterior enquanto não existir
    return query select 'folha-nova:' || e.chave || to_char(q.mes, 'YYYYMM'), 'fazer', 'Preparar a folha', to_char(q.mes, 'MM/YYYY') || ' · ' || e.nome, 'Abrir a folha', 'folha', basalto.quinto_dia_util(q.mes), 70, 'neutro', null::jsonb from basalto.empresas e cross join (values (m), ((m - interval '1 month')::date)) q(mes)
      where basalto.cuida(e.chave) and (q.mes < m or h >= m + 19) and exists (select 1 from basalto.colaboradores c where c.empresa = e.chave and c.admissao < (q.mes + interval '1 month')::date and (c.desligamento is null or c.desligamento >= q.mes) and basalto.remuneracao_em(c.id, (q.mes + interval '1 month')::date - 1) is not null and c.criado_em < (q.mes + interval '1 month'))
        and not exists (select 1 from basalto.folhas x where x.empresa = e.chave and x.competencia = q.mes and x.tipo = 'mensal');
    if exists (select 1 from basalto.colaboradores c where c.situacao <> 'desligado' and c.vinculo <> 'pj') then
      return query select 'tabela:' || z.tipo || to_char(m, 'YYYYMM'), 'fazer', 'Falta a tabela ' || case z.tipo when 'inss' then 'do INSS' else 'do imposto de renda' end || ' de ' || to_char(m, 'YYYY'), 'Sem ela a folha do mês não fecha', 'Cadastrar', 'folha/tabelas', (m + interval '1 month')::date - 1, 74, 'atencao', null::jsonb from (values ('inss'), ('irrf')) z(tipo) where (basalto.referencia_de(z.tipo, m)).id is null; end if;
    return query select 'cdoc:' || d.id, 'avisos', d.nome || case when d.vence_em < h then ' venceu' else ' vence em ' || (d.vence_em - h) || ' dias' end, c.nome, 'Ver', 'equipe/pessoas/' || c.id, d.vence_em, 48, case when d.vence_em < h then 'perigo' else 'atencao' end, null::jsonb from basalto.colaborador_documentos d join basalto.colaboradores c on c.id = d.colaborador_id where c.situacao <> 'desligado' and d.vence_em <= h + 30 and basalto.cuida(c.empresa);
    return query select 'ferias:' || c.id, 'avisos', 'Férias perto do limite', c.nome || ' · ' || (z.v ->> 'saldo') || ' dias até ' || basalto.fmt_d((z.v ->> 'limite')::date), 'Combinar', 'equipe/pessoas/' || c.id, (z.v ->> 'limite')::date, 56, case when (z.v ->> 'limite')::date < h then 'perigo' else 'atencao' end, null::jsonb from basalto.colaboradores c cross join lateral (select basalto.ferias_de(c) v) z where (z.v ->> 'limite')::date <= h + 90 and basalto.cuida(c.empresa);
  end if;
end $$;
create or replace function basalto.itens_caixa() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb)
language sql stable security definer set search_path = '' as $$ select * from basalto.itens_caixa_trabalho() union all select * from basalto.itens_caixa_equipe() $$;

alter function basalto.traduz_erro(text, text) rename to traduz_erro_trabalho;
create or replace function basalto.traduz_erro(p_regra text, p_msg text) returns text language sql immutable set search_path = '' as $$
  select case p_regra
    when 'colab_documento_uk' then 'Já existe uma pessoa ativa com este CPF.' when 'colab_registro_uk' then 'Este acesso já está ligado a outra pessoa da equipe.' when 'colab_documento_ck' then 'O CPF tem 11 números.' when 'colab_documento_pj_ck' then 'O CNPJ tem 14 caracteres.'
    when 'colab_datas_ck' then 'A saída não pode ser antes da entrada.' when 'folha_unica' then 'Já existe esta folha neste mês.' when 'folha_uma_vez_por_pessoa' then 'Esta pessoa já está na folha.' when 'ausencia_datas_ck' then 'Confira as datas: o período vai de um dia a um ano.'
    when 'colaboradores_carga_semanal_check' then 'A carga por semana vai de 1 a 44 horas.' when 'colaboradores_dependentes_check' then 'Confira o número de dependentes.'
    else basalto.traduz_erro_trabalho(p_regra, p_msg) end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('equipe','leitura','{socia,financeiro,operacao,admin_tecnico}'), ('colaborador','leitura','{socia,financeiro}'), ('colaborador_salvar','escrita','{socia,financeiro}'), ('remuneracao_salvar','humano','{socia}'), ('colaborador_desligar','humano','{socia}'),
  ('ausencia_salvar','escrita','{socia,financeiro,operacao}'), ('ausencia_decidir','humano','{socia}'), ('colaborador_documento','escrita','{socia,financeiro}'),
  ('folha','leitura','{socia,financeiro,contador}'), ('folha_abrir','escrita','{socia,financeiro}'), ('folha_item_salvar','escrita','{socia,financeiro}'), ('folha_salvar','escrita','{socia,financeiro}'), ('folha_mover','humano','{socia}'), ('referencia_salvar','humano','{socia,financeiro}');
select basalto.fechar_tudo();
