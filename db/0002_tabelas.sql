-- ============================================================================
-- 0002 · TABELAS
-- Capítulo 13 da especificação, com a coluna "empresa" (o ambiente) nas raízes,
-- mais as tabelas da seção 13.2 e as da Basalto (ciclos, versões, chamados,
-- ambientes técnicos, componentes, contratos).
-- ============================================================================

-- ============================================================================
-- 1. Referências
-- ============================================================================
create table basalto.feriados (
  data date not null, nome text not null, municipio text not null default '',   -- vazio: nacional
  primary key (data, municipio)
);

create table basalto.orgaos (
  id            uuid primary key default gen_random_uuid(),
  nome          text not null unique,
  tipo          text not null check (tipo in ('visa_municipal','visa_estadual','prefeitura','bombeiros','ambiental','transito','outro')),
  municipio     text,
  uf            char(2),
  portal_url    text check (portal_url is null or portal_url ~ '^https?://'),
  canais        jsonb not null default '[]'::jsonb,
  regras        jsonb not null default '{}'::jsonb,         -- nome de arquivo, formato, assinatura, tamanho
  regras_fonte  text,
  regras_conferidas_em date,
  prazo_silencio_dias integer not null default 30 check (prazo_silencio_dias between 5 and 365),
  impedimento   boolean not null default false,             -- a sócia atua como autoridade aqui (capítulo 5)
  ativo         boolean not null default true
);

create table basalto.tipologias (
  chave      text primary key check (chave ~ '^[a-z0-9_]{2,40}$'),
  empresa    text not null references basalto.empresas(chave),
  nome       text not null,
  briefing   jsonb not null default '[]'::jsonb,
  documentos jsonb not null default '[]'::jsonb,
  versao     integer not null default 1,
  ativo      boolean not null default true
);

create table basalto.normas (
  id           uuid primary key default gen_random_uuid(),
  empresa      text not null references basalto.empresas(chave),
  sigla        text not null,
  tema         text,
  ementa       text,
  ambito       text not null check (ambito in ('federal','estadual','municipal','abnt','outro')),
  vigente      boolean not null default true,
  substituida_por uuid references basalto.normas(id),
  url_oficial  text check (url_oficial is null or url_oficial ~ '^https?://'),
  conferida_em date,
  conferida_por integer references basalto.membros(registro),
  unique (empresa, sigla)
);

create table basalto.checklist_itens (
  id         uuid primary key default gen_random_uuid(),
  empresa    text not null references basalto.empresas(chave),
  tipologia  text references basalto.tipologias(chave),
  orgao_id   uuid references basalto.orgaos(id),
  momento    text not null check (momento in ('briefing','desenho','pre_protocolo','resposta','pre_publicacao','entrega')),
  ordem      integer not null default 0,
  texto      text not null,
  norma_id   uuid references basalto.normas(id),
  bloqueia   boolean not null default false,
  origem     text,
  estado     text not null default 'ativo' check (estado in ('sugerido','ativo','arquivado'))   -- sugerido: espera a aprovação da sócia (RF-085)
);

create table basalto.modelos_mensagem (
  empresa  text not null references basalto.empresas(chave),
  chave    text not null check (chave ~ '^[a-z0-9_]{3,40}$'),
  nome     text not null,
  canal    text not null check (canal in ('whatsapp','email')),
  assunto  text,
  corpo    text not null,
  versao   integer not null default 1,
  primary key (empresa, chave)
);

-- atividades que nascem com o projeto, por serviço (RF-014)
create table basalto.modelos_atividade (
  id       uuid primary key default gen_random_uuid(),
  empresa  text not null references basalto.empresas(chave),
  servico  text,                                            -- nulo: todo projeto
  ordem    integer not null default 0,
  titulo   text not null,
  itens    text[] not null default '{}',
  estimativa_min integer,
  dias     integer                                          -- prazo a contar da abertura
);

-- blocos da proposta (RF-033)
create table basalto.blocos_proposta (
  id       uuid primary key default gen_random_uuid(),
  empresa  text not null references basalto.empresas(chave),
  secao    text not null check (secao in ('escopo','responsabilidades','nao_incluidos','condicoes')),
  servico  text,                                            -- nulo: vale para todos
  ordem    integer not null default 0,
  titulo   text,
  texto    text not null
);

-- ============================================================================
-- 2. Clientes
-- ============================================================================
create table basalto.clientes (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  razao_social  text not null check (length(razao_social) between 2 and 200),
  nome_fantasia text,
  documento     text,
  grupo         text,
  papel         text not null default 'final' check (papel in ('final','contratante_tecnico','indicador')),
  origem        text,
  indicado_por  uuid references basalto.clientes(id),
  canal_preferido text check (canal_preferido in ('whatsapp','email','telefone','portal')),
  observacao    text,
  dados_fiscais jsonb not null default '{}'::jsonb,
  situacao      text not null default 'ativo' check (situacao in ('prospect','ativo','inativo','nao_contatar')),
  criado_em     timestamptz not null default now(),
  constraint clientes_documento_ck check (documento is null or documento ~ '^([0-9]{11}|[0-9A-Z]{12}[0-9]{2})$')
);
create unique index clientes_documento_uk on basalto.clientes (empresa, documento) where documento is not null;

create table basalto.contatos (
  id         uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references basalto.clientes(id) on delete cascade,
  nome       text not null,
  funcao     text,
  email      text,
  telefone   text,
  decide     boolean not null default false,
  fornece_documento boolean not null default false,
  recebe_andamento  boolean not null default false,
  recebe_cobranca   boolean not null default false,
  observacao text
);
create index contatos_cliente_ix on basalto.contatos (cliente_id);

create table basalto.estabelecimentos (
  id         uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references basalto.clientes(id) on delete cascade,
  nome       text not null,
  documento  text,
  tipologia  text references basalto.tipologias(chave),
  cnaes      text[] not null default '{}',
  endereco   text,
  municipio  text not null,
  uf         char(2) not null,
  area_m2    numeric(12,2),
  situacao_imovel text check (situacao_imovel in ('proprio','alugado','a_adquirir','cedido')),
  licenca_vence_em date
);
create index estabelecimentos_cliente_ix on basalto.estabelecimentos (cliente_id);

-- ============================================================================
-- 3. Comercial
-- ============================================================================
create table basalto.oportunidades (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  numero        integer not null,
  codigo        text generated always as ('OPP-' || numero) stored,
  cliente_id    uuid not null references basalto.clientes(id),
  estabelecimento_id uuid references basalto.estabelecimentos(id),
  orgao_id      uuid references basalto.orgaos(id),
  tipologia     text references basalto.tipologias(chave),
  modalidade    text,
  titulo        text not null,
  servicos      text[] not null default '{}',
  estagio       text not null default 'nova'
                check (estagio in ('nova','briefing','visita','precificacao','proposta_enviada','negociacao','ganha','perdida','suspensa')),
  estagio_desde timestamptz not null default now(),
  motivo_perda  text,
  origem        text,
  valor_estimado numeric(14,2) check (valor_estimado is null or valor_estimado >= 0),
  proximo_passo text,
  proximo_em    date,
  impedimento   text not null default 'nao_avaliado'
                check (impedimento in ('nao_avaliado','sem_impedimento','impedida','liberada_por_escrito')),
  liberacao     jsonb,                                       -- { por, documento, data, registrado_por }
  responsavel   integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  unique (empresa, numero),
  constraint opp_perda_ck check (estagio <> 'perdida' or motivo_perda is not null),
  constraint opp_liberacao_ck check (impedimento <> 'liberada_por_escrito'
    or (coalesce(liberacao ->> 'por', '') <> '' and coalesce(liberacao ->> 'documento', '') <> ''))
);

-- A regra de impedimento mora no banco (RN-03, RN-04): vale para tela, função e conector.
create or replace function basalto.oportunidade_confere_impedimento() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_impede boolean;
begin
  new.atualizado_em := now();
  if tg_op = 'UPDATE' and new.estagio is distinct from old.estagio then new.estagio_desde := now(); end if;
  if new.empresa <> 'vitalis' then return new; end if;
  select o.impedimento into v_impede from basalto.orgaos o where o.id = new.orgao_id;
  if new.orgao_id is null then
    if new.impedimento in ('sem_impedimento') then new.impedimento := 'nao_avaliado'; end if;
  elsif v_impede and new.impedimento in ('nao_avaliado','sem_impedimento') then new.impedimento := 'impedida';
  elsif not v_impede and new.impedimento in ('nao_avaliado','impedida') then new.impedimento := 'sem_impedimento';
  end if;
  if new.impedimento = 'impedida' and new.estagio not in ('nova','perdida','suspensa') then
    perform basalto.recusa('Oportunidade impedida: o órgão analisador tem impedimento. Só avança com liberação por escrito.', 'orgao_id');
  end if;
  if new.estagio in ('precificacao','proposta_enviada','negociacao','ganha') and new.orgao_id is null then
    perform basalto.recusa('Informe o município e o órgão que analisa antes de seguir para preço e proposta.', 'orgao_id');
  end if;
  return new;
end $$;
create trigger oportunidade_impedimento before insert or update on basalto.oportunidades
  for each row execute function basalto.oportunidade_confere_impedimento();

create table basalto.briefings (
  id            uuid primary key default gen_random_uuid(),
  oportunidade_id uuid not null unique references basalto.oportunidades(id) on delete cascade,
  tipologia     text references basalto.tipologias(chave),
  versao_modelo integer not null default 1,
  respostas     jsonb not null default '{}'::jsonb,
  enviado_em    timestamptz,
  salvo_em      timestamptz,
  concluido_em  timestamptz
);

-- PDF gerado pelo sistema: pequeno, guardado com o hash que o banco calcula
create table basalto.gerados (
  id        uuid primary key default gen_random_uuid(),
  empresa   text not null references basalto.empresas(chave),
  tipo      text not null check (tipo in ('proposta','tap','recibo','carta','nota')),
  nome      text not null,
  bytes     bytea not null check (octet_length(bytes) between 100 and 3000000),
  sha256    text generated always as (encode(sha256(bytes), 'hex')) stored,
  criado_por integer references basalto.membros(registro),
  criado_em timestamptz not null default now()
);

create table basalto.propostas (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  oportunidade_id uuid not null references basalto.oportunidades(id),
  numero        text not null check (numero ~ '^[A-Z]{3}-[0-9]{6}-[0-9]{2}$'),
  revisao       integer not null default 0 check (revisao >= 0),
  estado        text not null default 'rascunho'
                check (estado in ('rascunho','em_revisao','aprovada','enviada','vista','aceita','recusada','expirada','substituida')),
  conteudo      jsonb not null default '{}'::jsonb,
  condicoes     jsonb not null default '{}'::jsonb,          -- parcelas: [{nome, percentual, gatilho}]
  valida_ate    date,
  prazo_dias    integer check (prazo_dias is null or prazo_dias between 1 and 1000),
  prazo_tipo    text not null default 'uteis' check (prazo_tipo in ('uteis','corridos')),
  gerado_id     uuid references basalto.gerados(id),
  pdf_sha256    text,
  aprovada_por  integer references basalto.membros(registro),
  aprovada_em   timestamptz,
  enviada_em    timestamptz,
  vista_em      timestamptz,
  aceita_em     timestamptz,
  aceite        jsonb,
  motivo_recusa text,
  substitui_id  uuid references basalto.propostas(id),
  criado_por    integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  unique (numero, revisao),
  constraint proposta_envio_ck check (estado not in ('enviada','vista','aceita') or (aprovada_por is not null and pdf_sha256 is not null)),
  constraint proposta_aceite_ck check (estado <> 'aceita' or (aceita_em is not null and aceite is not null))
);
create unique index propostas_uma_aceita on basalto.propostas (oportunidade_id) where estado = 'aceita';

create table basalto.proposta_itens (
  id          uuid primary key default gen_random_uuid(),
  proposta_id uuid not null references basalto.propostas(id) on delete cascade,
  ordem       integer not null default 0,
  descricao   text not null,
  tipo        text not null default 'servico' check (tipo in ('servico','opcional','abatimento')),
  valor       numeric(14,2) not null,
  constraint proposta_item_sinal check ((tipo = 'abatimento') = (valor < 0))
);

create table basalto.proposta_custos (                        -- INTERNO: nunca vai ao cliente
  proposta_id   uuid primary key references basalto.propostas(id) on delete cascade,
  horas_previstas numeric(8,1) not null default 0,
  valor_hora    numeric(10,2) not null default 0,
  parceiros     numeric(14,2) not null default 0,
  taxas         numeric(14,2) not null default 0,
  deslocamento  numeric(14,2) not null default 0,
  aliquota      numeric(6,4) not null default 0 check (aliquota >= 0 and aliquota < 1),
  reserva_h     numeric(8,1) not null default 0,
  margem        numeric(6,4) not null default 0 check (margem >= 0 and margem < 1)
);

-- links de uma tarefa só (RNF-25): código longo, guardado só como hash, com prazo
create table basalto.links (
  id         uuid primary key default gen_random_uuid(),
  empresa    text not null references basalto.empresas(chave),
  tipo       text not null check (tipo in ('briefing','proposta')),
  alvo_id    uuid not null,
  token_hash text not null unique,
  contato    text,
  expira_em  timestamptz not null,
  usos       integer not null default 0,
  ultimo_uso timestamptz,
  criado_por integer references basalto.membros(registro),
  criado_em  timestamptz not null default now(),
  revogado_em timestamptz
);
create table basalto.link_tentativas (em timestamptz not null default now(), origem text not null);
create index link_tentativas_ix on basalto.link_tentativas (origem, em);

-- ============================================================================
-- 4. Projetos
-- ============================================================================
create table basalto.parceiros (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  nome          text not null,
  especialidade text not null,
  registro_profissional text,
  tipo_fiscal   text check (tipo_fiscal in ('pf','mei','pj')),
  email         text,
  telefone      text,
  acordo_ref    text,
  sigilo_assinado_em date,
  observacao    text,
  ativo         boolean not null default true
);
alter table basalto.papeis add constraint papeis_parceiro_fk foreign key (parceiro_id) references basalto.parceiros(id);
alter table basalto.papeis add constraint papel_parceiro_ck check ((papel = 'parceiro') = (parceiro_id is not null));

create table basalto.projetos (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  codigo        text not null unique check (codigo ~ '^B?[0-9]{4}-[0-9]{3}$'),
  apelidos      text[] not null default '{}',               -- código antigo, para achar pela busca
  nome          text not null,
  cliente_id    uuid references basalto.clientes(id),
  estabelecimento_id uuid references basalto.estabelecimentos(id),
  orgao_id      uuid references basalto.orgaos(id),
  proposta_id   uuid unique references basalto.propostas(id),
  tipologia     text references basalto.tipologias(chave),
  servicos      text[] not null default '{}',
  modalidade    text not null,
  codigo_externo text,
  fase          text not null,
  situacao      text not null default 'em_andamento'
    check (situacao in ('em_andamento','aguarda_cliente','aguarda_orgao','aguarda_terceiro','aguarda_parceiro','paralisado','concluido','cancelado')),
  situacao_desde timestamptz not null default now(),
  situacao_motivo text,
  proximo_passo text,
  proximo_em    date,
  proximo_dono  integer references basalto.membros(registro),
  prazo_dias    integer,
  prazo_tipo    text not null default 'uteis' check (prazo_tipo in ('uteis','corridos')),
  prazo_inicia_em date,                                      -- só quando as condições fecham (RN: capítulo 7.2)
  prazo_contratual date,
  escopo        text,
  escopo_congelado_em timestamptz,
  sigiloso      boolean not null default false,
  pasta_url     text check (pasta_url is null or pasta_url ~ '^https?://'),
  tap           jsonb not null default '{}'::jsonb,
  licoes        jsonb,                                       -- { atrasou, pediram, cobrar_diferente }
  responsavel   integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  movido_em     timestamptz not null default now(),          -- último movimento de verdade
  encerrado_em  timestamptz,
  constraint projetos_paralisado_ck check (situacao <> 'paralisado' or situacao_motivo is not null)
);
create index projetos_empresa_ix on basalto.projetos (empresa, situacao);

create table basalto.projeto_situacoes (                      -- o relógio por situação (RF-053)
  id         bigint generated always as identity primary key,
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  situacao   text not null, motivo text,
  desde      timestamptz not null default now(), ate timestamptz,
  registro   integer references basalto.membros(registro)
);
create index projeto_situacoes_ix on basalto.projeto_situacoes (projeto_id, desde);

create table basalto.condicoes_inicio (
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  chave      text not null check (chave in ('aceite','primeira_parcela','documentos')),
  nome       text not null,
  cumprida_em date,
  como       text,
  primary key (projeto_id, chave)
);

create table basalto.projeto_requisitos (                     -- o que o cliente precisa mandar (RF-072)
  id         uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  nome       text not null,
  obrigatorio boolean not null default true,
  estado     text not null default 'falta' check (estado in ('falta','recebido','ilegivel','vencido','aceito','dispensado')),
  pedido_em  date not null default (now() at time zone 'America/Sao_Paulo')::date,
  recebido_em date,
  valido_ate date,
  observacao text
);
create index projeto_requisitos_ix on basalto.projeto_requisitos (projeto_id);

create table basalto.decisoes (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  em date not null default (now() at time zone 'America/Sao_Paulo')::date,
  titulo text not null, decidiu text not null, motivo text not null, norma text, descartado text,
  tipo text not null default 'decisao' check (tipo in ('decisao','premissa')),
  registro integer references basalto.membros(registro), criado_em timestamptz not null default now()
);

create table basalto.aditivos (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  numero integer not null, pedido text not null, motivo text,
  valor numeric(14,2) not null default 0 check (valor >= 0), prazo_dias integer not null default 0 check (prazo_dias >= 0),
  estado text not null default 'proposto' check (estado in ('proposto','aceito','recusado')),
  prova text, decidido_em timestamptz, registro integer references basalto.membros(registro),
  criado_em timestamptz not null default now(), unique (projeto_id, numero),
  constraint aditivo_aceito_ck check (estado <> 'aceito' or prova is not null)
);

create table basalto.projeto_parceiros (
  id            uuid primary key default gen_random_uuid(),
  projeto_id    uuid not null references basalto.projetos(id) on delete cascade,
  parceiro_id   uuid not null references basalto.parceiros(id),
  escopo        text not null,
  regra         text not null check (regra in ('por_prancha','percentual','fechado','por_hora')),
  base_acordada numeric(14,2),
  percentual    numeric(6,4) check (percentual is null or (percentual > 0 and percentual <= 1)),
  valor_total   numeric(14,2) not null check (valor_total > 0),
  gatilho       text not null default 'recebimento_cliente' check (gatilho in ('recebimento_cliente','entrega','protocolo','aprovacao','data')),
  prazo         date,
  entregas      text,
  convidado_em  timestamptz not null default now(),
  aceito_em     timestamptz,
  aceite_como   text,
  entregue_em   timestamptz,
  encerrado_em  timestamptz,
  unique (projeto_id, parceiro_id, escopo)
);

create table basalto.pranchas (                               -- lista de pranchas (RF-059)
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  folha text not null, titulo text not null, escala text, formato text,
  revisao integer not null default 0 check (revisao >= 0),
  estado text not null default 'planejada' check (estado in ('planejada','desenho','conferencia','pronta','protocolada')),
  unique (projeto_id, folha)
);

create table basalto.projeto_documentos (                     -- índice: o arquivo mora no Drive
  id            uuid primary key default gen_random_uuid(),
  projeto_id    uuid not null references basalto.projetos(id) on delete cascade,
  pasta         text not null,
  tipo          text not null,
  titulo        text not null,
  folha         text,
  nome_arquivo  text not null,
  revisao       integer not null default 0,
  estado        text not null default 'trabalho' check (estado in ('recebido','trabalho','conferencia','liberado','protocolado','carimbado','substituido')),
  visibilidade  text not null default 'interno' check (visibilidade in ('interno','parceiro','cliente')),
  url           text check (url is null or url ~ '^https?://'),
  gerado_id     uuid references basalto.gerados(id),
  sha256        text,
  substitui_id  uuid references basalto.projeto_documentos(id),
  conferido_por integer references basalto.membros(registro),
  conferido_em  timestamptz,
  criado_por    integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  constraint doc_proposta_nunca_externa check (pasta <> '00_Proposta' or visibilidade = 'interno'),
  constraint doc_liberado_conferido_ck check (estado not in ('liberado','protocolado') or conferido_por is not null)
);
create index projeto_documentos_ix on basalto.projeto_documentos (projeto_id, pasta);

-- ============================================================================
-- 5. Processos nos órgãos (Vitalis)
-- ============================================================================
create table basalto.processos (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null default 'vitalis' references basalto.empresas(chave),
  projeto_id    uuid not null references basalto.projetos(id),
  orgao_id      uuid not null references basalto.orgaos(id),
  assunto       text not null default 'Análise de projeto',
  protocolo     text,
  estado        text not null default 'preparacao'
                check (estado in ('preparacao','protocolado','em_analise','com_exigencia','aprovado','indeferido','arquivado')),
  protocolado_em date,
  consultar_a_cada_dias integer not null default 7 check (consultar_a_cada_dias between 1 and 90),
  ultima_consulta date,
  responde_ate  date,
  criado_em     timestamptz not null default now()
);
create unique index processos_protocolo_uk on basalto.processos (orgao_id, protocolo) where protocolo is not null;

create table basalto.processo_consultas (
  id bigint generated always as identity primary key,
  processo_id uuid not null references basalto.processos(id) on delete cascade,
  em date not null default (now() at time zone 'America/Sao_Paulo')::date,
  canal text not null default 'portal' check (canal in ('portal','email','telefone','presencial')),
  novidade boolean not null default false, texto text,
  registro integer references basalto.membros(registro)
);

create table basalto.pareceres (
  id            uuid primary key default gen_random_uuid(),
  processo_id   uuid not null references basalto.processos(id) on delete cascade,
  numero        text not null,
  resultado     text not null check (resultado in ('aprovado','aprovado_condicionado','indeferido','exigencia')),
  emitido_em    date not null,
  protocolado_em date,                                        -- o protocolo que este parecer analisou
  documento_id  uuid references basalto.projeto_documentos(id),
  documento_ref text,
  respondido_em date,
  unique (processo_id, numero),
  constraint parecer_aprovado_tem_documento check (resultado not in ('aprovado','aprovado_condicionado') or documento_id is not null or documento_ref is not null)
);

create table basalto.exigencias (
  id            uuid primary key default gen_random_uuid(),
  parecer_id    uuid not null references basalto.pareceres(id) on delete cascade,
  item          text not null,
  ordem         integer not null default 0,
  texto         text not null,
  norma_id      uuid references basalto.normas(id),
  norma_texto   text,
  classe        text not null default 'nova' check (classe in ('nova','reincidente','causada_por_alteracao')),
  caminho       text check (caminho in ('corrigir_projeto','justificar','ressalva','questionar','cliente_responde')),
  estado        text not null default 'aberta' check (estado in ('aberta','em_correcao','em_conferencia','atendida','aceita_pelo_orgao')),
  resposta      text,
  prancha       text,
  responsavel   integer references basalto.membros(registro),
  atividade_id  uuid,
  causa_raiz    text,
  checklist_id  uuid references basalto.checklist_itens(id),
  unique (parecer_id, item)
);

-- ============================================================================
-- 6. Desenvolvimento de software (Basalto)
-- ============================================================================
create table basalto.ciclos (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  numero integer not null, objetivo text not null,
  inicio date not null, fim date not null,
  estado text not null default 'planejado' check (estado in ('planejado','ativo','encerrado')),
  horas_previstas numeric(7,1),
  resultado text, aprendizado text,
  unique (projeto_id, numero), constraint ciclo_datas_ck check (fim >= inicio)
);
create unique index ciclos_um_ativo on basalto.ciclos (projeto_id) where estado = 'ativo';

create table basalto.ambientes_tecnicos (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  tipo text not null check (tipo in ('desenvolvimento','homologacao','producao')),
  nome text not null,
  url text check (url is null or url ~ '^https?://'),
  repositorio text check (repositorio is null or repositorio ~ '^https?://'),
  hospedagem text, titular text,                              -- em nome de quem está a conta
  versao_atual text, custo_mensal numeric(12,2), vence_em date,
  cofre_ref text,                                             -- ONDE está a credencial, nunca a credencial
  copia_em date,                                              -- última cópia de segurança conferida
  observacao text
);

create table basalto.versoes (
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  ciclo_id uuid references basalto.ciclos(id),
  numero text not null check (numero ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  titulo text not null, notas text,
  estado text not null default 'planejada' check (estado in ('planejada','em_construcao','em_homologacao','aprovada','publicada','revertida')),
  prevista_em date, homologar_ate date,
  aprovada_em timestamptz, aprovacao jsonb,                   -- { nome, como, prova }: quem aceitou pelo cliente
  publicada_em timestamptz, publicada_por integer references basalto.membros(registro),
  plano_volta text, revertida_motivo text,
  unique (projeto_id, numero),
  constraint versao_publicada_aprovada_ck check (estado <> 'publicada' or (aprovacao is not null and publicada_por is not null and plano_volta is not null))
);

create table basalto.chamados (
  id uuid primary key default gen_random_uuid(),
  empresa text not null default 'basalto' references basalto.empresas(chave),
  numero integer not null, codigo text generated always as ('CH-' || numero) stored,
  projeto_id uuid not null references basalto.projetos(id),
  tipo text not null check (tipo in ('defeito','incidente','melhoria','duvida')),
  severidade text not null default 'media' check (severidade in ('critica','alta','media','baixa')),
  titulo text not null, descricao text, relator text,
  estado text not null default 'novo' check (estado in ('novo','em_andamento','aguarda_cliente','resolvido','fechado')),
  cobravel boolean not null default false,
  versao_id uuid references basalto.versoes(id),              -- em qual versão se resolve
  atividade_id uuid,
  aberto_em timestamptz not null default now(),
  responder_ate timestamptz, resolver_ate timestamptz,
  respondido_em timestamptz, resolvido_em timestamptz,
  causa text, solucao text,
  unique (empresa, numero),
  constraint chamado_resolvido_ck check (estado not in ('resolvido','fechado') or solucao is not null)
);

create table basalto.componentes (                            -- o que veio de fora, e com que direito
  id uuid primary key default gen_random_uuid(),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  nome text not null, origem text not null, versao text, licenca text,
  uso text, autorizado boolean not null default false, autorizacao_ref text
);

-- ============================================================================
-- 7. Atividades (kanban), conferência, agenda, horas
-- ============================================================================
create table basalto.atividades (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  codigo        text not null unique,
  projeto_id    uuid references basalto.projetos(id),
  titulo        text not null check (length(titulo) between 2 and 240),
  descricao     text,
  estado        text not null default 'a_fazer' check (estado in ('backlog','a_fazer','em_andamento','em_revisao','concluida')),
  ordem         double precision not null default 0,
  responsavel   integer references basalto.membros(registro),
  projeto_parceiro_id uuid references basalto.projeto_parceiros(id),
  prazo         date,
  estimativa_min integer check (estimativa_min is null or estimativa_min between 5 and 60000),
  urgente       boolean not null default false,
  esperando     text check (esperando in ('cliente','parceiro','orgao','terceiro','pessoa')),   -- RF-013
  esperando_quem text,
  esperando_desde date,
  origem_tipo   text not null default 'manual' check (origem_tipo in ('manual','modelo','exigencia','requisito','parcela','conferencia','chamado','versao','norma','automacao','reuniao')),
  origem_id     uuid,
  ciclo_id      uuid references basalto.ciclos(id),
  arquivada     boolean not null default false,
  concluida_em  timestamptz,
  criado_por    integer references basalto.membros(registro),
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index atividades_empresa_ix on basalto.atividades (empresa, estado) where not arquivada;
create index atividades_projeto_ix on basalto.atividades (projeto_id);
create index atividades_origem_ix on basalto.atividades (origem_tipo, origem_id);
alter table basalto.exigencias add constraint exigencias_atividade_fk foreign key (atividade_id) references basalto.atividades(id);
alter table basalto.chamados add constraint chamados_atividade_fk foreign key (atividade_id) references basalto.atividades(id);

create table basalto.atividade_itens (
  id uuid primary key default gen_random_uuid(),
  atividade_id uuid not null references basalto.atividades(id) on delete cascade,
  ordem integer not null default 0, texto text not null, feito boolean not null default false
);
create index atividade_itens_ix on basalto.atividade_itens (atividade_id);
create table basalto.comentarios (
  id bigint generated always as identity primary key,
  atividade_id uuid not null references basalto.atividades(id) on delete cascade,
  registro integer references basalto.membros(registro), via text not null default 'portal',
  texto text not null check (length(texto) between 1 and 5000), criado_em timestamptz not null default now()
);

create table basalto.conferencias (
  id uuid primary key default gen_random_uuid(),
  empresa text not null references basalto.empresas(chave),
  projeto_id uuid not null references basalto.projetos(id) on delete cascade,
  processo_id uuid references basalto.processos(id) on delete cascade,
  versao_id uuid references basalto.versoes(id) on delete cascade,
  momento text not null, criado_em timestamptz not null default now(),
  concluida_em timestamptz, concluida_por integer references basalto.membros(registro)
);
create table basalto.conferencia_respostas (
  id uuid primary key default gen_random_uuid(),
  conferencia_id uuid not null references basalto.conferencias(id) on delete cascade,
  item_id uuid references basalto.checklist_itens(id),
  ordem integer not null default 0, texto text not null, norma text, bloqueia boolean not null default false,
  resposta text not null default 'nao_conferi' check (resposta in ('nao_conferi','atende','nao_atende','nao_se_aplica')),
  evidencia text, atividade_id uuid references basalto.atividades(id),
  registro integer references basalto.membros(registro), em timestamptz
);
create index conferencia_respostas_ix on basalto.conferencia_respostas (conferencia_id);

create table basalto.agenda_itens (
  id uuid primary key default gen_random_uuid(),
  empresa text not null references basalto.empresas(chave),
  tipo text not null check (tipo in ('visita','reuniao','prazo','outro')),
  titulo text not null, dia date not null, inicio time, fim time,
  local text, contato text,
  projeto_id uuid references basalto.projetos(id), oportunidade_id uuid references basalto.oportunidades(id),
  valor numeric(12,2) check (valor is null or valor >= 0),     -- visita cobrada (RF-128)
  abatimento numeric(12,2), abate_ate date, lancamento_id uuid,
  estado text not null default 'marcada' check (estado in ('marcada','realizada','cancelada')),
  relato text, observacao text,
  responsavel integer references basalto.membros(registro), criado_em timestamptz not null default now(),
  constraint agenda_horas_ck check (fim is null or (inicio is not null and fim > inicio)),
  constraint agenda_abatimento_ck check (abatimento is null or (valor is not null and abatimento between 0 and valor))
);
create index agenda_itens_ix on basalto.agenda_itens (empresa, dia);

create table basalto.horas (
  id         uuid primary key default gen_random_uuid(),
  empresa    text not null references basalto.empresas(chave),
  projeto_id uuid references basalto.projetos(id),
  oportunidade_id uuid references basalto.oportunidades(id),
  atividade_id uuid references basalto.atividades(id),
  chamado_id uuid references basalto.chamados(id),
  registro   integer not null references basalto.membros(registro),
  dia        date not null,
  minutos    integer not null check (minutos between 1 and 1440),
  tipo       text not null,
  nota       text,
  origem     text not null default 'manual' check (origem in ('manual','cronometro','sugerida')),
  confirmada boolean not null default true,
  criado_em  timestamptz not null default now()
);
create index horas_projeto_ix on basalto.horas (projeto_id, dia);

-- ============================================================================
-- 8. Financeiro
-- ============================================================================
-- O dinheiro é um só para as duas empresas, resumido em centros de custo. "empresa"
-- nas tabelas abaixo diz de onde o valor veio (quem vendeu, quem emite a nota).
create table basalto.centros_custo (
  id        uuid primary key default gen_random_uuid(),
  codigo    text not null unique check (codigo ~ '^[A-Z0-9][A-Z0-9-]{1,11}$'),
  nome      text not null unique,
  ordem     integer not null default 0,
  ativo     boolean not null default true,
  criado_em timestamptz not null default now()
);
create or replace function basalto.centro_padrao() returns uuid language sql stable security definer set search_path = '' as $$
  select id from basalto.centros_custo where ativo order by ordem, criado_em limit 1 $$;
create table basalto.contratos (                              -- recorrentes: sustentação, ferramentas, aluguel (RF-130)
  id uuid primary key default gen_random_uuid(),
  empresa text not null references basalto.empresas(chave),
  natureza text not null check (natureza in ('receita','despesa')),
  nome text not null, categoria text not null,
  cliente_id uuid references basalto.clientes(id), projeto_id uuid references basalto.projetos(id),
  valor numeric(14,2) not null check (valor > 0),
  dia_vencimento integer not null check (dia_vencimento between 1 and 28),
  horas_mes numeric(7,1),                                      -- banco de horas da sustentação
  inicio date not null, fim date, ativo boolean not null default true,
  centro_id uuid not null default basalto.centro_padrao() references basalto.centros_custo(id)
);

create table basalto.notas_fiscais (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  projeto_id    uuid references basalto.projetos(id),
  cliente_id    uuid not null references basalto.clientes(id),
  lancamento_id uuid not null,
  chave_idempotencia text not null unique,
  estado        text not null default 'rascunho' check (estado in ('rascunho','aprovada','emitida','rejeitada','cancelada','substituida')),
  numero        text, chave_acesso text unique,
  competencia   date not null,
  valor         numeric(14,2) not null check (valor > 0),
  codigo_servico text, tomador jsonb not null default '{}'::jsonb,
  descricao     text not null,
  arquivo_ref   text, motivo text,
  aprovada_por  integer references basalto.membros(registro),
  emitida_em    timestamptz, criado_em timestamptz not null default now(),
  constraint nf_emitida_ck check (estado <> 'emitida' or (numero is not null and aprovada_por is not null))
);

create table basalto.lancamentos (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  natureza      text not null check (natureza in ('receita','despesa')),
  categoria     text not null,
  descricao     text not null,
  projeto_id    uuid references basalto.projetos(id),
  cliente_id    uuid references basalto.clientes(id),
  projeto_parceiro_id uuid references basalto.projeto_parceiros(id),
  contrato_id   uuid references basalto.contratos(id),
  aditivo_id    uuid references basalto.aditivos(id),
  parcela       integer, competencia date,
  valor         numeric(14,2) not null check (valor > 0),
  vence_em      date,
  gatilho       text check (gatilho in ('aceite','protocolo','entrega','homologacao','publicacao','aprovacao','data','recebimento_cliente')),
  liberado_em   timestamptz,
  cobrado_em    timestamptz,
  situacao      text not null default 'previsto' check (situacao in ('previsto','a_vencer','pago','cancelado','estornado')),
  pago_em       date,
  reembolsavel  boolean not null default false,
  estorno_de    uuid references basalto.lancamentos(id), estorno_motivo text,
  conciliacao   text not null default 'pendente' check (conciliacao in ('pendente','conciliado','divergente')),
  comprovante_ref text,
  centro_id     uuid not null default basalto.centro_padrao() references basalto.centros_custo(id),
  criado_em     timestamptz not null default now(),
  constraint lanc_pago_ck check ((situacao in ('pago','estornado')) = (pago_em is not null))
);
create index lancamentos_centro_ix on basalto.lancamentos (centro_id);
create index lancamentos_vencer on basalto.lancamentos (empresa, vence_em) where situacao in ('previsto','a_vencer');
create unique index lancamentos_contrato_uk on basalto.lancamentos (contrato_id, competencia) where contrato_id is not null;
alter table basalto.notas_fiscais add constraint notas_lancamento_fk foreign key (lancamento_id) references basalto.lancamentos(id);
alter table basalto.agenda_itens add constraint agenda_lancamento_fk foreign key (lancamento_id) references basalto.lancamentos(id);
-- uma parcela não gera duas notas (RN-70)
create unique index notas_uma_por_parcela on basalto.notas_fiscais (lancamento_id) where estado not in ('cancelada','substituida','rejeitada');

-- lançamento pago não se apaga nem muda de valor: estorna (RN-62)
create or replace function basalto.lancamento_protege() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    if old.situacao in ('pago','estornado') then perform basalto.recusa('Lançamento pago não se apaga: faça o estorno.'); end if;
    return old;
  end if;
  if old.situacao = 'estornado' then perform basalto.recusa('Lançamento estornado não muda.'); end if;
  if old.situacao = 'pago' and (new.valor <> old.valor or new.natureza <> old.natureza or new.situacao not in ('pago','estornado')) then
    perform basalto.recusa('Lançamento pago não muda de valor: faça o estorno e lance de novo.');
  end if;
  return new;
end $$;
create trigger lancamento_protegido before update or delete on basalto.lancamentos
  for each row execute function basalto.lancamento_protege();

-- ============================================================================
-- 9. Comunicação, automações, caixa
-- ============================================================================
create table basalto.comunicacoes (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  cliente_id    uuid references basalto.clientes(id),
  contato_id    uuid references basalto.contatos(id) on delete set null,
  projeto_id    uuid references basalto.projetos(id),
  oportunidade_id uuid references basalto.oportunidades(id),
  processo_id   uuid references basalto.processos(id),
  canal         text not null check (canal in ('email','whatsapp','telefone','reuniao','portal')),
  direcao       text not null check (direcao in ('entrada','saida','interna')),
  para          text, assunto text, corpo text, modelo text,
  estado        text not null default 'rascunho'
                check (estado in ('rascunho','aguarda_aprovacao','aprovada','enviada','falhou','cancelada','registrada')),
  autor_tipo    text not null default 'pessoa' check (autor_tipo in ('pessoa','automacao','agente')),
  automacao     text,
  registro      integer references basalto.membros(registro),
  aprovada_por  integer references basalto.membros(registro),
  ocorreu_em    timestamptz not null default now(),
  criado_em     timestamptz not null default now(),
  constraint com_aprovacao_ck check (
    direcao <> 'saida' or autor_tipo = 'pessoa' or estado not in ('aprovada','enviada') or aprovada_por is not null)
);
create index comunicacoes_ix on basalto.comunicacoes (empresa, estado);

create table basalto.automacoes (
  empresa    text not null references basalto.empresas(chave),
  chave      text not null check (chave ~ '^[AB]-[0-9]{2}$'),
  nome       text not null,
  gatilho    text not null,
  acao       text not null,
  autonomia  text not null default 'sugere' check (autonomia in ('sugere','prepara','executa')),
  efeito_externo boolean not null default false,
  ligada     boolean not null default false,
  motor      text,                                            -- a rotina que a executa; nulo: desenhada, ainda sem motor
  limite_dia integer not null default 20 check (limite_dia between 1 and 200),
  parametros jsonb not null default '{}'::jsonb,
  primary key (empresa, chave), unique (empresa, motor),
  constraint automacao_ligada_ck check (not ligada or motor is not null),
  -- efeito externo nunca é "executa" nesta versão (9.1)
  constraint automacao_externa_ck check (not (efeito_externo and autonomia = 'executa'))
);
create table basalto.automacao_execucoes (
  id          bigint generated always as identity primary key,
  empresa     text not null, automacao text not null,
  chave_unica text not null,                                  -- a mesma causa não dispara duas vezes (RN-90)
  alvo        jsonb not null default '{}'::jsonb,
  resultado   text not null default 'ok' check (resultado in ('ok','erro','ignorada')),
  detalhe     text, criado_em timestamptz not null default now(),
  unique (empresa, automacao, chave_unica),
  foreign key (empresa, automacao) references basalto.automacoes (empresa, chave)
);
create table basalto.adiamentos (                             -- adiar um item da caixa (RF-004)
  registro integer not null references basalto.membros(registro),
  empresa text not null references basalto.empresas(chave),
  item text not null, ate date not null, criado_em timestamptz not null default now(),
  primary key (registro, empresa, item)
);

-- ============================================================================
-- 10. RLS: tudo fechado. Nenhuma política e nenhuma concessão: só a porta lê.
-- ============================================================================
create or replace function basalto.fechar_tudo() returns integer
language plpgsql set search_path = '' as $$
declare t record; n integer := 0;
begin
  for t in select c.relname from pg_catalog.pg_class c join pg_catalog.pg_namespace s on s.oid = c.relnamespace where s.nspname = 'basalto' and c.relkind in ('r','p') loop
    execute format('alter table basalto.%I enable row level security', t.relname);
    execute format('revoke all on basalto.%I from public, anon, authenticated', t.relname);
    n := n + 1;
  end loop;
  execute 'revoke execute on all functions in schema basalto from public, anon, authenticated';
  execute 'revoke all on all sequences in schema basalto from public, anon, authenticated';
  return n;
end $$;
select basalto.fechar_tudo();
alter default privileges in schema basalto revoke execute on functions from public;
