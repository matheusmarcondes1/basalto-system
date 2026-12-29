-- ============================================================================
-- 0015 · NOTA FISCAL DE SERVIÇO, padrão nacional (NFS-e, leiaute 1.02).
-- O sistema guarda os dados fiscais de cada empresa, monta a DPS (a declaração
-- que vira a nota), aponta o que falta e guarda a nota que voltou.
--   Etapa assistida: a pessoa emite no portal e traz o XML de volta.
--   Envio direto: a função basalto-nfse assina com o certificado da empresa.
-- Código de serviço, NBS e classificação de IBS e CBS são da contabilidade: o
-- sistema não sugere nenhum. Aprovar, enviar e cancelar é ato de pessoa.
-- ============================================================================

-- o que a regra oficial fixa por data mora com as outras tabelas oficiais
alter table basalto.referencias drop constraint referencias_tipo_check;
alter table basalto.referencias add constraint referencias_tipo_check check (tipo in ('inss','irrf','nfse'));
insert into basalto.referencias (tipo, vigente_de, dados, fonte, endereco, conferida_em) values
  ('nfse', '2026-12-08', '{"versao":"1.02","ibscbs_nao_optante":"2026-10-01","ibscbs_simples":"2027-01-01"}', 'Anexo I da documentação técnica da NFS-e nacional, leiaute 1.02 (regras E0855 e E0235) e Nota Técnica 009', 'https://www.gov.br/nfse/pt-br/biblioteca/documentacao-tecnica', '2026-12-29');

create table basalto.fiscal (
  empresa         text primary key references basalto.empresas(chave),
  inscricao_municipal text check (inscricao_municipal ~ '^[0-9A-Za-z]{1,15}$'),
  municipio       char(7) check (municipio ~ '^[0-9]{7}$'), municipio_nome text, uf char(2),
  simples         smallint check (simples in (1,2,3)),                          -- 1 não optante, 2 MEI, 3 ME ou EPP
  regime_apuracao smallint not null default 1 check (regime_apuracao in (1,2,3)),
  regime_especial smallint not null default 0 check (regime_especial in (0,1,2,3,4,5,6,9)),
  tributos_simples numeric(4,2) check (tributos_simples between 0 and 99.99),   -- total aproximado, para o Simples
  tributos_federal numeric(5,2) check (tributos_federal between 0 and 100), tributos_estadual numeric(5,2) check (tributos_estadual between 0 and 100), tributos_municipal numeric(5,2) check (tributos_municipal between 0 and 100),
  serie           text not null default '1' check (serie ~ '^([1-9][0-9]{0,3}|[1-4][0-9]{4})$'),   -- até 49999 é de aplicativo próprio
  ambiente        smallint not null default 2 check (ambiente in (1,2)),        -- 1 produção, 2 produção restrita (sem valor fiscal)
  direto          boolean not null default false,
  certificado_ate date,
  conferido_com   text, conferido_em date,
  atualizado_em   timestamptz not null default now()
);
create table basalto.fiscal_servicos (
  id            uuid primary key default gen_random_uuid(),
  empresa       text not null references basalto.empresas(chave),
  nome          text not null check (length(nome) between 3 and 120),
  cod_nacional  char(6) not null, cod_municipal char(3), nbs char(9),
  cst           char(3), class_trib char(6), ind_op char(6),
  padrao        boolean not null default false, ativo boolean not null default true,
  conferido_em  date not null default current_date,
  constraint servico_nacional_ck check (cod_nacional ~ '^[0-9]{6}$'), constraint servico_municipal_ck check (cod_municipal ~ '^[0-9]{3}$' and cod_municipal <> '000'),
  constraint servico_nbs_ck check (nbs ~ '^[0-9]{9}$'), constraint servico_ibs_ck check (cst ~ '^[0-9]{3}$' and class_trib ~ '^[0-9]{6}$' and left(class_trib, 3) = cst),
  constraint servico_ibs_par_ck check ((cst is null) = (class_trib is null)), constraint servico_indop_ck check (ind_op ~ '^[0-9]{6}$')
);
create unique index fiscal_um_padrao on basalto.fiscal_servicos (empresa) where padrao and ativo;

alter table basalto.notas_fiscais
  add column servico_id uuid references basalto.fiscal_servicos(id), add column local_municipio char(7) check (local_municipio ~ '^[0-9]{7}$'), add column local_nome text,
  add column retem_iss boolean not null default false, add column aliquota numeric(3,2) check (aliquota > 0 and aliquota <= 5), add column doc_tecnico text check (length(doc_tecnico) <= 40),
  add column dps_id text, add column dps_serie text, add column dps_numero integer, add column ambiente smallint, add column enviada_em timestamptz, add column testada_em timestamptz;
-- a identificação não diz o ambiente: o nº 1 de teste e o nº 1 de verdade são o mesmo texto
create unique index notas_dps_uk on basalto.notas_fiscais (ambiente, dps_id);
-- o arquivo fica à parte: a lista do financeiro não carrega o XML de todas
create table basalto.nota_arquivos (
  nota_id uuid primary key references basalto.notas_fiscais(id), dps_xml text, nfse_xml text, teste_xml text, retorno jsonb, atualizado_em timestamptz not null default now()
);

-- ---------- peças ----------
create or replace function basalto.cnpj_ok(p text) returns boolean language sql immutable set search_path = '' as $$
  -- vale também para o CNPJ com letras: cada posição conta pelo código do caractere menos 48
  select p ~ '^[0-9A-Z]{12}[0-9]{2}$' and p !~ '^(.)\1{13}$' and (
    select bool_and(substr(p, 12 + k, 1)::int = case when s % 11 < 2 then 0 else 11 - s % 11 end) from (
      select k, sum((ascii(substr(p, i, 1)) - 48) * (2 + (11 + k - i) % 8)) s from generate_series(1, 2) k cross join lateral generate_series(1, 11 + k) i group by k) z) $$;
-- texto como o leiaute aceita: só Latin-1, uma linha, sem espaço nas pontas, com escape
create or replace function basalto.xml_txt(t text, p_max integer) returns text language sql immutable set search_path = '' as $$
  select nullif(replace(replace(replace(btrim(left(btrim(regexp_replace(regexp_replace(replace(translate(normalize(coalesce(t, ''), NFC), '–—−“”„‘’•' || chr(160), '---"""''''- '), '…', '...'), '[^ -ÿ]|[\u007F-\u009F]', ' ', 'g'), ' +', ' ', 'g')), p_max)), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '') $$;
create or replace function basalto.tag(nome text, conteudo text) returns text language sql immutable set search_path = '' as $$ select case when coalesce(conteudo, '') = '' then '' else '<' || nome || '>' || conteudo || '</' || nome || '>' end $$;
create or replace function basalto.xml_n(v numeric) returns text language sql immutable set search_path = '' as $$ select to_char(v, 'FM999999999999990.00') $$;
create or replace function basalto.xml_le(x text, p text) returns text language sql immutable set search_path = '' as $$ select (regexp_match(x, p))[1] $$;
create or replace function basalto.nfse_regra() returns jsonb language sql stable security definer set search_path = '' as $$ select dados from basalto.referencias where tipo = 'nfse' order by vigente_de desc limit 1 $$;
create or replace function basalto.pede_ibscbs(p_simples smallint, p_dia date) returns boolean language sql stable security definer set search_path = '' as $$
  select p_dia >= (basalto.nfse_regra() ->> case when p_simples = 1 then 'ibscbs_nao_optante' else 'ibscbs_simples' end)::date $$;

create or replace function basalto.tomador_de(p_cliente uuid, p_projeto uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('nome', c.razao_social, 'documento', c.documento, 'municipio', x.municipio, 'uf', x.uf, 'documento_unidade', x.documento, 'endereco', nullif(c.dados_fiscais, '{}'))
  from basalto.clientes c left join basalto.projetos pr on pr.id = p_projeto left join basalto.estabelecimentos x on x.id = pr.estabelecimento_id where c.id = p_cliente $$;

-- o que impede a DPS de ser aceita, com o lugar onde se resolve
create or replace function basalto.nota_falta(n basalto.notas_fiscais) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare f basalto.fiscal; s basalto.fiscal_servicos; e basalto.empresas; r text[][] := '{}'; w jsonb := n.tomador -> 'endereco'; d text := coalesce(n.tomador ->> 'documento', '');
begin
  select * into f from basalto.fiscal where empresa = basalto.emissora(n.empresa); select * into s from basalto.fiscal_servicos where id = n.servico_id; select * into e from basalto.empresas where chave = n.empresa;
  if not coalesce(basalto.cnpj_ok(e.documento), false) then r := r || array[['empresa','CNPJ de quem emite']]; end if;
  if f.municipio is null then r := r || array[['empresa','Cidade de quem emite']]; end if;
  if f.simples is null then r := r || array[['empresa','Regime tributário']]; end if;
  if (f.simples = 3 and f.tributos_simples is null) or (f.simples = 1 and (f.tributos_federal is null or f.tributos_estadual is null or f.tributos_municipal is null)) then r := r || array[['empresa','Total aproximado de tributos']]; end if;
  if s.id is null then r := r || array[['nota','Serviço, com o código da contabilidade']];
  elsif s.cod_nacional in ('070201','070202','070401','070501','070502','070601','070602','070701','070801','071701','071901','141403','141404') then r := r || array[['portal','Este serviço exige os dados da obra: emita pelo portal']];   -- E0370
  end if;
  if f.simples is not null and s.id is not null and s.cst is null and basalto.pede_ibscbs(f.simples, n.competencia) then r := r || array[['servico','Classificação de IBS e CBS do serviço']]; end if;
  if n.local_municipio is null then r := r || array[['nota','Cidade onde o serviço foi prestado']]; end if;
  if n.competencia > basalto.hoje() then r := r || array[['nota','Competência que não seja futura']]; end if;
  if n.retem_iss and f.simples = 3 and n.aliquota is null then r := r || array[['nota','Alíquota do ISS retido']]; end if;
  if not (d ~ '^[0-9]{11}$' or basalto.cnpj_ok(d)) then r := r || array[['cliente','CPF ou CNPJ válido do cliente']]; end if;
  -- quem tem CNPJ precisa do endereço completo; com CPF, só quando o ISS é retido (E0235 e E0237)
  if (length(d) = 14 or n.retem_iss) and (w is null or coalesce(w ->> 'cep', '') = '' or coalesce(w ->> 'municipio', '') = '' or coalesce(w ->> 'logradouro', '') = '' or coalesce(w ->> 'numero', '') = '' or coalesce(w ->> 'bairro', '') = '') then r := r || array[['cliente','Endereço fiscal do cliente']]; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('onde', r[i][1], 'texto', r[i][2])) from generate_subscripts(r, 1) i), '[]');
end $$;

-- monta e guarda a DPS. O número é um por nota: refazer usa o mesmo, até a nota sair
create or replace function basalto.dps_montar(p_nota uuid) returns text language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais; f basalto.fiscal; s basalto.fiscal_servicos; e basalto.empresas; w jsonb; d text; v_id text; x text; em timestamptz := now() - interval '1 minute';
begin
  select * into n from basalto.notas_fiscais where id = p_nota for update; select * into f from basalto.fiscal where empresa = basalto.emissora(n.empresa); select * into s from basalto.fiscal_servicos where id = n.servico_id; select * into e from basalto.empresas where chave = n.empresa;
  if jsonb_array_length(basalto.nota_falta(n)) > 0 then return null; end if;
  if n.dps_numero is null or n.ambiente is distinct from f.ambiente or n.dps_serie is distinct from f.serie then
    n.ambiente := f.ambiente; n.dps_serie := f.serie; n.dps_numero := basalto.proximo(basalto.emissora(n.empresa), 'dps:' || f.ambiente || ':' || f.serie);
  end if;
  w := n.tomador -> 'endereco'; d := n.tomador ->> 'documento';
  v_id := 'DPS' || f.municipio || '2' || e.documento || lpad(n.dps_serie, 5, '0') || lpad(n.dps_numero::text, 15, '0');
  x := '<DPS xmlns="http://www.sped.fazenda.gov.br/nfse" versao="' || (basalto.nfse_regra() ->> 'versao') || '"><infDPS Id="' || v_id || '">'
    || basalto.tag('tpAmb', n.ambiente::text) || basalto.tag('dhEmi', to_char(em at time zone 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00') || basalto.tag('verAplic', 'basalto-1') || basalto.tag('serie', n.dps_serie) || basalto.tag('nDPS', n.dps_numero::text)
    || basalto.tag('dCompet', to_char(n.competencia, 'YYYY-MM-DD')) || basalto.tag('tpEmit', '1') || basalto.tag('finNFSe', '0') || basalto.tag('cLocEmi', f.municipio)
    || '<prest>' || basalto.tag('CNPJ', e.documento) || basalto.tag('IM', f.inscricao_municipal) || '<regTrib>' || basalto.tag('opSimpNac', f.simples::text) || case when f.simples = 3 then basalto.tag('regApTribSN', f.regime_apuracao::text) else '' end || basalto.tag('regEspTrib', f.regime_especial::text) || '</regTrib></prest>'
    || '<toma>' || basalto.tag(case when length(d) = 11 then 'CPF' else 'CNPJ' end, d) || basalto.tag('xNome', basalto.xml_txt(n.tomador ->> 'nome', 300))
      || case when w ? 'cep' then '<end><endNac>' || basalto.tag('cMun', w ->> 'municipio') || basalto.tag('CEP', w ->> 'cep') || '</endNac>' || basalto.tag('xLgr', basalto.xml_txt(w ->> 'logradouro', 255)) || basalto.tag('nro', basalto.xml_txt(w ->> 'numero', 60)) || basalto.tag('xCpl', basalto.xml_txt(w ->> 'complemento', 156)) || basalto.tag('xBairro', basalto.xml_txt(w ->> 'bairro', 60)) || '</end>' else '' end
      || basalto.tag('email', basalto.xml_txt(w ->> 'email', 80)) || '</toma>' || basalto.tag('indDest', '0')
    || '<serv><locPrest>' || basalto.tag('cLocPrestacao', n.local_municipio) || '</locPrest><cServ>' || basalto.tag('cTribNac', s.cod_nacional) || case when f.simples = 2 then '' else basalto.tag('cTribMun', s.cod_municipal) end || basalto.tag('cNBS', s.nbs) || basalto.tag('xDescServ', basalto.xml_txt(n.descricao, 2000)) || '</cServ>'
      || basalto.tag('infoCompl', basalto.tag('idDocTec', basalto.xml_txt(n.doc_tecnico, 40))) || '</serv>'
    || '<valores><vServPrest>' || basalto.tag('vServ', basalto.xml_n(n.valor)) || '</vServPrest><trib><tribMun>' || basalto.tag('tribISSQN', '1') || basalto.tag('tpRetISSQN', case when n.retem_iss then '2' else '1' end) || case when n.retem_iss and f.simples = 3 then basalto.tag('pAliq', basalto.xml_n(n.aliquota)) else '' end || '</tribMun>'
      || '<totTrib>' || case f.simples when 3 then basalto.tag('pTotTribSN', basalto.xml_n(f.tributos_simples)) when 1 then '<pTotTrib>' || basalto.tag('pTotTribFed', basalto.xml_n(f.tributos_federal)) || basalto.tag('pTotTribEst', basalto.xml_n(f.tributos_estadual)) || basalto.tag('pTotTribMun', basalto.xml_n(f.tributos_municipal)) || '</pTotTrib>' else basalto.tag('indTotTrib', '0') end || '</totTrib></trib></valores>'
    || case when s.cst is not null and basalto.pede_ibscbs(f.simples, n.competencia) then '<IBSCBS>' || basalto.tag('cIndOp', s.ind_op) || '<valores><trib>' || basalto.tag('CST', s.cst) || basalto.tag('cClassTrib', s.class_trib) || '</trib></valores></IBSCBS>' else '' end
    || '</infDPS></DPS>';
  update basalto.notas_fiscais set dps_id = v_id, dps_serie = n.dps_serie, dps_numero = n.dps_numero, ambiente = n.ambiente where id = n.id;
  insert into basalto.nota_arquivos (nota_id, dps_xml) values (n.id, x) on conflict (nota_id) do update set dps_xml = excluded.dps_xml, atualizado_em = now(); return x;
end $$;

-- lê a nota que voltou e confere se é mesmo esta
create or replace function basalto.nfse_ler(n basalto.notas_fiscais, x text, p_direto boolean) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_chave text := basalto.xml_le(x, '<infNFSe[^>]*[[:space:]]Id="NFS([0-9A-Z]{50})"'); v_num text := basalto.xml_le(x, '<nNFSe>([0-9]{1,13})</nNFSe>'); v_doc text; e basalto.empresas; v_val numeric := basalto.xml_le(x, '<vServ>([0-9.]{1,18})</vServ>')::numeric;
begin
  if v_chave is null or v_num is null or x !~ 'http://www\.sped\.fazenda\.gov\.br/nfse' then perform basalto.recusa('Este arquivo não é uma NFS-e nacional. Baixe o XML da nota no portal.', 'xml'); end if;
  select * into e from basalto.empresas where chave = n.empresa; v_doc := basalto.xml_le(x, '<emit>[^<]*<CNPJ>([0-9A-Z]{14})</CNPJ>');
  if e.documento is not null and v_doc is distinct from e.documento then perform basalto.recusa('Esta nota foi emitida por outro CNPJ.', 'xml'); end if;
  if v_val is distinct from n.valor then perform basalto.recusa('O valor da nota no arquivo é ' || coalesce(basalto.fmt_rs(v_val), 'ilegível') || ', e aqui é ' || basalto.fmt_rs(n.valor) || '.', 'xml'); end if;
  if strpos(x, '<CNPJ>' || (n.tomador ->> 'documento') || '</CNPJ>') = 0 and strpos(x, '<CPF>' || (n.tomador ->> 'documento') || '</CPF>') = 0 then perform basalto.recusa('O cliente da nota no arquivo não é este.', 'xml'); end if;
  if p_direto and strpos(x, 'Id="' || n.dps_id || '"') = 0 then perform basalto.recusa('A nota recebida não é a desta declaração.'); end if;
  return jsonb_build_object('chave', v_chave, 'numero', v_num, 'teste', basalto.xml_le(x, '<tpAmb>([12])</tpAmb>') = '2');
end $$;

-- ---------- dados fiscais ----------
create or replace function basalto.f_fiscal(p jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  return jsonb_build_object('hoje', basalto.hoje(), 'regra', (select to_jsonb(r) from basalto.referencias r where tipo = 'nfse' order by vigente_de desc limit 1),
    'empresa', (select jsonb_build_object('chave', chave, 'nome', nome, 'razao_social', razao_social, 'documento', documento) from basalto.empresas where chave = basalto.emissora()), 'marca', basalto.emp(), 'fiscal', (select to_jsonb(f) from basalto.fiscal f where empresa = basalto.emissora()),
    'servicos', coalesce((select jsonb_agg(to_jsonb(s) order by not s.ativo, not s.padrao, s.nome) from basalto.fiscal_servicos s where empresa = basalto.emp()), '[]'));
end $$;
create or replace function basalto.f_fiscal_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.fiscal; e text := basalto.emissora(); v_doc text := upper(regexp_replace(coalesce(basalto.t(p, 'documento'), ''), '[^0-9A-Za-z]', '', 'g')); v_amb smallint; v_dir boolean;
begin
  select * into a from basalto.fiscal where empresa = e for update; v_amb := coalesce(basalto.i(p, 'ambiente'), a.ambiente, 2); v_dir := coalesce(basalto.b(p, 'direto'), a.direto, false);
  if not coalesce(basalto.cnpj_ok(v_doc), false) then perform basalto.recusa('Confira o CNPJ.', 'documento'); end if;
  if basalto.t(p, 'razao_social') is null then perform basalto.recusa('Informe a razão social.', 'razao_social'); end if;
  if coalesce(basalto.t(p, 'municipio'), '') !~ '^[0-9]{7}$' then perform basalto.recusa('Escolha a cidade na lista.', 'municipio'); end if;
  if basalto.i(p, 'simples') is null then perform basalto.recusa('Escolha o regime.', 'simples'); end if;
  if (v_amb is distinct from coalesce(a.ambiente, 2) or v_dir is distinct from coalesce(a.direto, false)) and not basalto.tem('socia') then perform basalto.recusa('Só a sócia muda o envio.', 'ambiente'); end if;
  if (v_amb is distinct from a.ambiente or coalesce(basalto.t(p, 'serie'), a.serie) is distinct from a.serie) and exists (select 1 from basalto.notas_fiscais where basalto.emissora(empresa) = e and estado = 'aprovada' and ambiente = 1 and enviada_em is not null) then
    perform basalto.recusa('Há nota enviada sem resposta. Resolva antes de mudar a série ou o envio.', 'serie'); end if;
  if v_dir and v_amb = 1 and basalto.d(p, 'certificado_ate') is null then perform basalto.recusa('Informe até quando vale o certificado.', 'certificado_ate'); end if;
  update basalto.empresas set documento = v_doc, razao_social = basalto.t(p, 'razao_social') where chave = e;
  insert into basalto.fiscal (empresa, inscricao_municipal, municipio, municipio_nome, uf, simples, regime_apuracao, regime_especial, tributos_simples, tributos_federal, tributos_estadual, tributos_municipal, serie, ambiente, direto, certificado_ate, conferido_com, conferido_em)
  values (e, nullif(regexp_replace(coalesce(basalto.t(p, 'inscricao_municipal'), ''), '[^0-9A-Za-z]', '', 'g'), ''), basalto.t(p, 'municipio'), basalto.t(p, 'municipio_nome'), basalto.t(p, 'uf'), basalto.i(p, 'simples'), coalesce(basalto.i(p, 'regime_apuracao'), 1), coalesce(basalto.i(p, 'regime_especial'), 0), basalto.n(p, 'tributos_simples'), basalto.n(p, 'tributos_federal'), basalto.n(p, 'tributos_estadual'), basalto.n(p, 'tributos_municipal'),
    coalesce(basalto.t(p, 'serie'), a.serie, '1'), v_amb, v_dir, basalto.d(p, 'certificado_ate'), basalto.t(p, 'conferido_com'), case when basalto.t(p, 'conferido_com') is not null then basalto.hoje() end)
  on conflict (empresa) do update set inscricao_municipal = excluded.inscricao_municipal, municipio = excluded.municipio, municipio_nome = excluded.municipio_nome, uf = excluded.uf, simples = excluded.simples, regime_apuracao = excluded.regime_apuracao, regime_especial = excluded.regime_especial, tributos_simples = excluded.tributos_simples, tributos_federal = excluded.tributos_federal, tributos_estadual = excluded.tributos_estadual, tributos_municipal = excluded.tributos_municipal,
    serie = excluded.serie, ambiente = excluded.ambiente, direto = excluded.direto, certificado_ate = excluded.certificado_ate, conferido_com = excluded.conferido_com, conferido_em = excluded.conferido_em, atualizado_em = now();
  perform basalto.registrar('fiscal.salvar', 'fiscal', e, 'Dados fiscais' || case when v_amb is distinct from coalesce(a.ambiente, 2) then case v_amb when 1 then ', agora em produção' else ', de volta aos testes' end else '' end, to_jsonb(a), (select to_jsonb(f) from basalto.fiscal f where empresa = e)); return '{}';
end $$;
create or replace function basalto.f_fiscal_servico_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); e text := basalto.emp(); s basalto.fiscal_servicos; c record;
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome ao serviço.', 'nome'); end if;
  select basalto.digitos(basalto.t(p, 'cod_nacional')) nac, nullif(basalto.digitos(coalesce(basalto.t(p, 'cod_municipal'), '')), '') mun, nullif(basalto.digitos(coalesce(basalto.t(p, 'nbs'), '')), '') nbs, nullif(basalto.digitos(coalesce(basalto.t(p, 'cst'), '')), '') cst, nullif(basalto.digitos(coalesce(basalto.t(p, 'class_trib'), '')), '') cla, nullif(basalto.digitos(coalesce(basalto.t(p, 'ind_op'), '')), '') ind into c;
  if coalesce(c.nac, '') !~ '^[0-9]{6}$' then perform basalto.recusa('O código nacional tem 6 números.', 'cod_nacional'); end if;
  if c.nbs is not null and length(c.nbs) <> 9 then perform basalto.recusa('A NBS tem 9 números.', 'nbs'); end if;
  if (c.cst is null) <> (c.cla is null) then perform basalto.recusa('CST e classificação andam juntos.', case when c.cst is null then 'cst' else 'class_trib' end); end if;
  if c.cla is not null and (length(c.cla) <> 6 or left(c.cla, 3) <> c.cst) then perform basalto.recusa('A classificação tem 6 números e começa pelo CST.', 'class_trib'); end if;
  if v_id is not null then select * into s from basalto.fiscal_servicos where id = v_id and empresa = e for update; if not found then perform basalto.recusa('Serviço não encontrado.'); end if; end if;
  if basalto.b(p, 'padrao') then update basalto.fiscal_servicos set padrao = false where empresa = e and padrao; end if;
  if v_id is null then
    insert into basalto.fiscal_servicos (empresa, nome, cod_nacional, cod_municipal, nbs, cst, class_trib, ind_op, padrao, conferido_em) values (e, basalto.t(p, 'nome'), c.nac, c.mun, c.nbs, c.cst, c.cla, c.ind, coalesce(basalto.b(p, 'padrao'), false) or not exists (select 1 from basalto.fiscal_servicos where empresa = e and ativo), basalto.hoje()) returning id into v_id;
  else
    update basalto.fiscal_servicos set nome = basalto.t(p, 'nome'), cod_nacional = c.nac, cod_municipal = c.mun, nbs = c.nbs, cst = c.cst, class_trib = c.cla, ind_op = c.ind, padrao = coalesce(basalto.b(p, 'padrao'), false) and coalesce(basalto.b(p, 'ativo'), true), ativo = coalesce(basalto.b(p, 'ativo'), true), conferido_em = basalto.hoje() where id = v_id;
  end if;
  perform basalto.registrar('fiscal.servico', 'fiscal', v_id::text, basalto.t(p, 'nome') || ', código ' || c.nac, to_jsonb(s), (select to_jsonb(z) from basalto.fiscal_servicos z where id = v_id)); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_cliente_fiscal_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'cliente_id'); v_cep text := basalto.digitos(coalesce(basalto.t(p, 'cep'), '')); c text;
begin
  perform basalto.cliente_no_ambiente(v); if v is null then perform basalto.recusa('Escolha o cliente.'); end if;
  if v_cep !~ '^[0-9]{8}$' then perform basalto.recusa('O CEP tem 8 números.', 'cep'); end if;
  foreach c in array array['logradouro','numero','bairro'] loop if basalto.t(p, c) is null then perform basalto.recusa('Preencha este campo. Sem número, escreva S/N.', c); end if; end loop;
  if coalesce(basalto.t(p, 'municipio'), '') !~ '^[0-9]{7}$' then perform basalto.recusa('Escolha a cidade na lista.', 'municipio'); end if;
  update basalto.clientes set dados_fiscais = jsonb_strip_nulls(jsonb_build_object('cep', v_cep, 'logradouro', basalto.t(p, 'logradouro'), 'numero', basalto.t(p, 'numero'), 'complemento', basalto.t(p, 'complemento'), 'bairro', basalto.t(p, 'bairro'), 'municipio', basalto.t(p, 'municipio'), 'municipio_nome', basalto.t(p, 'municipio_nome'), 'uf', basalto.t(p, 'uf'), 'email', basalto.t(p, 'email'))) where id = v;
  update basalto.notas_fiscais set tomador = basalto.tomador_de(cliente_id, projeto_id) where cliente_id = v and estado in ('rascunho','rejeitada');
  perform basalto.registrar('cliente.fiscal', 'cliente', v::text, 'Endereço fiscal'); return '{}';
end $$;

-- ---------- a nota ----------
create or replace function basalto.f_nota_preparar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos; c basalto.clientes; n uuid; e basalto.empresas; s basalto.fiscal_servicos; f basalto.fiscal; t jsonb; v_loc text; v_nome text; v_lanc uuid := basalto.u(p, 'lancamento_id');
begin
  -- nota sem parcela: o valor a receber nasce junto, para o financeiro não perder a conta
  if v_lanc is null then
    if basalto.u(p, 'cliente_id') is null then perform basalto.recusa('Escolha o cliente.', 'cliente_id'); end if;
    select id into v_lanc from (select (basalto.f_lancamento_salvar(p || jsonb_build_object('natureza', 'receita', 'vence_em', coalesce(basalto.d(p, 'vence_em'), basalto.hoje()))) ->> 'id')::uuid id) z;
  end if;
  l := basalto.lancamento_de(v_lanc);
  if l.natureza <> 'receita' or l.reembolsavel then perform basalto.recusa('Nota de serviço só para receita de serviço.'); end if;
  select id into n from basalto.notas_fiscais where lancamento_id = l.id and estado not in ('cancelada','substituida','rejeitada');
  if n is not null then return jsonb_build_object('id', n, 'ja_existia', true); end if;                                     -- RN-70
  select * into c from basalto.clientes where id = l.cliente_id; if not found then perform basalto.recusa('O lançamento não tem cliente.'); end if;
  if c.documento is null then perform basalto.recusa('O cliente está sem CPF ou CNPJ. Preencha a ficha antes.'); end if;
  select * into e from basalto.empresas where chave = l.empresa; select * into f from basalto.fiscal where empresa = basalto.emissora(l.empresa); select * into s from basalto.fiscal_servicos where empresa = l.empresa and padrao and ativo; t := basalto.tomador_de(c.id, l.projeto_id);
  -- a cidade do serviço já vem preenchida quando é a da casa ou a do cliente
  select z.cod, z.nom into v_loc, v_nome from (values (f.municipio::text, f.municipio_nome || '/' || f.uf, f.municipio_nome, f.uf::text), (t #>> '{endereco,municipio}', (t #>> '{endereco,municipio_nome}') || '/' || (t #>> '{endereco,uf}'), t #>> '{endereco,municipio_nome}', t #>> '{endereco,uf}')) z(cod, nom, cid, uf) where z.cod is not null and lower(z.cid) = lower(t ->> 'municipio') and z.uf = t ->> 'uf' limit 1;
  insert into basalto.notas_fiscais (empresa, projeto_id, cliente_id, lancamento_id, chave_idempotencia, competencia, valor, codigo_servico, tomador, descricao, servico_id, local_municipio, local_nome)
  values (l.empresa, l.projeto_id, c.id, l.id, l.id::text || ':' || (select count(*) from basalto.notas_fiscais where lancamento_id = l.id), date_trunc('month', basalto.hoje())::date, l.valor, coalesce(s.cod_nacional::text, e.dados ->> 'codigo_servico'), t, coalesce(basalto.t(p, 'descricao_nota'), 'Prestação de serviços: ' || l.descricao), s.id, v_loc, v_nome) returning id into n;
  perform basalto.registrar('nota.preparar', 'nota', n::text, l.descricao || ' ' || basalto.fmt_rs(l.valor)); return jsonb_build_object('id', n);
end $$;

create or replace function basalto.f_nota(p jsonb) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare n basalto.notas_fiscais; v_ve boolean := basalto.ve_dinheiro();
begin
  select * into n from basalto.notas_fiscais where id = basalto.u(p, 'id'); if not found or (not v_ve and n.estado not in ('emitida','cancelada','substituida')) then perform basalto.recusa('Nota não encontrada.'); end if;
  return jsonb_build_object('hoje', basalto.hoje(), 'nota', to_jsonb(n) || jsonb_build_object('aprovada_por_nome', basalto.nome_de(n.aprovada_por)), 'cliente', (select jsonb_build_object('id', c.id, 'empresa', c.empresa, 'nome', coalesce(c.nome_fantasia, c.razao_social), 'fiscal', case when v_ve then c.dados_fiscais end) from basalto.clientes c where c.id = n.cliente_id),
    'emitente', (select jsonb_build_object('empresa', e.chave, 'nome', coalesce(e.razao_social, e.nome), 'documento', e.documento) || coalesce(to_jsonb(f), '{}') from basalto.empresas e left join basalto.fiscal f on f.empresa = e.chave where e.chave = basalto.emissora(n.empresa)), 'servico', (select to_jsonb(s) from basalto.fiscal_servicos s where id = n.servico_id),
    'servicos', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'cod_nacional', cod_nacional) order by not padrao, nome) from basalto.fiscal_servicos where empresa = n.empresa and ativo), '[]'), 'projeto', (select codigo from basalto.projetos where id = n.projeto_id),
    'falta', case when n.estado in ('rascunho','aprovada','rejeitada') then basalto.nota_falta(n) else '[]' end, 'lancamento', (select jsonb_build_object('descricao', descricao, 'vence_em', vence_em, 'situacao', situacao, 'pago_em', pago_em) from basalto.lancamentos where id = n.lancamento_id),
    'arquivos', (select to_jsonb(a) - 'nota_id' from basalto.nota_arquivos a where nota_id = n.id));
end $$;
create or replace function basalto.f_nota_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais := basalto.nota_de(basalto.u(p, 'id')); s basalto.fiscal_servicos; v_sn boolean := exists (select 1 from basalto.fiscal where empresa = basalto.emissora(n.empresa) and simples = 3);
begin
  if n.estado not in ('rascunho','rejeitada') then perform basalto.recusa('Nota aprovada não se edita. Registre a recusa ou cancele antes.'); end if;
  if basalto.t(p, 'descricao') is null then perform basalto.recusa('Descreva o serviço.', 'descricao'); end if;
  if basalto.d(p, 'competencia') is null or basalto.d(p, 'competencia') > basalto.hoje() then perform basalto.recusa('A competência é a data em que o serviço começou. Não pode ser futura.', 'competencia'); end if;
  if basalto.b(p, 'retem_iss') and (v_sn or basalto.n(p, 'aliquota') is not null) and coalesce(basalto.n(p, 'aliquota'), 0) not between 0.01 and 5 then perform basalto.recusa('Informe a alíquota do ISS, até 5%.', 'aliquota'); end if;
  if basalto.u(p, 'servico_id') is not null then select * into s from basalto.fiscal_servicos where id = basalto.u(p, 'servico_id') and empresa = n.empresa and ativo; if not found then perform basalto.recusa('Escolha o serviço.', 'servico_id'); end if; end if;
  update basalto.notas_fiscais set servico_id = s.id, codigo_servico = coalesce(s.cod_nacional::text, codigo_servico), descricao = basalto.t(p, 'descricao'), competencia = basalto.d(p, 'competencia'), local_municipio = basalto.t(p, 'local_municipio'), local_nome = basalto.t(p, 'local_nome'), retem_iss = coalesce(basalto.b(p, 'retem_iss'), false), aliquota = case when basalto.b(p, 'retem_iss') then basalto.n(p, 'aliquota') end, doc_tecnico = basalto.t(p, 'doc_tecnico'), tomador = basalto.tomador_de(n.cliente_id, n.projeto_id) where id = n.id;
  perform basalto.registrar('nota.salvar', 'nota', n.id::text, basalto.t(p, 'descricao')); return '{}';
end $$;

create or replace function basalto.f_nota_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais := basalto.nota_de(basalto.u(p, 'id')); v text := basalto.t(p, 'estado'); z jsonb; x text := basalto.t(p, 'xml');
begin
  -- enviada de verdade e sem resposta: pode ter saído. Mexer agora arriscaria duas notas
  if v in ('rascunho','rejeitada','cancelada') and n.estado = 'aprovada' and n.enviada_em is not null and n.ambiente = 1 then
    perform basalto.recusa('Esta nota já foi enviada e a resposta não voltou. Envie de novo para saber se ela saiu, antes de mexer nela.'); end if;
  if v = 'aprovada' and n.estado in ('rascunho','rejeitada') then
    if not basalto.tem('socia') then perform basalto.recusa('Só a sócia aprova a nota.'); end if;
    if basalto.t(p, 'codigo_servico') is null and n.codigo_servico is null then perform basalto.recusa('Falta o código do serviço. Quem informa é a contadora.', 'codigo_servico'); end if;
    update basalto.notas_fiscais set estado = 'aprovada', aprovada_por = basalto.eu(), codigo_servico = coalesce(basalto.t(p, 'codigo_servico'), codigo_servico), descricao = coalesce(basalto.t(p, 'descricao'), descricao), tomador = basalto.tomador_de(n.cliente_id, n.projeto_id), motivo = null, enviada_em = null where id = n.id;
    perform basalto.dps_montar(n.id);                                                                                       -- congela a declaração, se nada falta
  elsif v = 'emitida' and n.estado = 'aprovada' then
    if x is not null then z := basalto.nfse_ler(n, x, false); if (z ->> 'teste')::boolean then perform basalto.recusa('Esta nota é de teste e não tem valor fiscal.', 'xml'); end if; end if;
    if z is null and basalto.t(p, 'numero') is null then perform basalto.recusa('Informe o número da nota emitida, ou traga o XML.', 'numero'); end if;
    update basalto.notas_fiscais set estado = 'emitida', numero = coalesce(z ->> 'numero', basalto.t(p, 'numero')), chave_acesso = coalesce(z ->> 'chave', basalto.t(p, 'chave_acesso')), arquivo_ref = basalto.t(p, 'arquivo_ref'), emitida_em = now() where id = n.id;
    if x is not null then insert into basalto.nota_arquivos (nota_id, nfse_xml) values (n.id, x) on conflict (nota_id) do update set nfse_xml = excluded.nfse_xml, atualizado_em = now(); end if;
  elsif v = 'rascunho' and n.estado = 'aprovada' then
    update basalto.notas_fiscais set estado = 'rascunho', aprovada_por = null where id = n.id;
  elsif v = 'rejeitada' and n.estado = 'aprovada' then
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Cole a mensagem do emissor.', 'motivo'); end if;          -- RN-71
    update basalto.notas_fiscais set estado = 'rejeitada', motivo = basalto.t(p, 'motivo'), aprovada_por = null where id = n.id;
  elsif v = 'cancelada' and n.estado in ('rascunho','aprovada','emitida','rejeitada') then
    if not basalto.tem('socia') then perform basalto.recusa('Só a sócia cancela a nota.'); end if;
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
    update basalto.notas_fiscais set estado = 'cancelada', motivo = basalto.t(p, 'motivo') where id = n.id;
  else perform basalto.recusa('Esta nota não pode ir para esse estado agora.'); end if;
  perform basalto.registrar('nota.' || v, 'nota', n.id::text, n.descricao || coalesce(' nº ' || coalesce(z ->> 'numero', basalto.t(p, 'numero')), '') || coalesce(': ' || basalto.t(p, 'motivo'), '')); return '{}';
end $$;

-- ---------- envio direto: chamadas pela função basalto-nfse, com a sessão da pessoa ----------
create or replace function basalto.f_nota_transmitir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais := basalto.nota_de(basalto.u(p, 'id')); f basalto.fiscal; x text;
begin
  select * into f from basalto.fiscal where empresa = basalto.emissora(n.empresa);
  if n.estado <> 'aprovada' then perform basalto.recusa('Só a nota aprovada é enviada.'); end if;
  if not coalesce(f.direto, false) then perform basalto.recusa('O envio direto está desligado. Emita pelo portal, ou ligue em Dados fiscais.'); end if;
  if f.certificado_ate < basalto.hoje() then perform basalto.recusa('O certificado da empresa venceu em ' || basalto.fmt_d(f.certificado_ate) || '.'); end if;
  select dps_xml into x from basalto.nota_arquivos where nota_id = n.id;
  -- enviada em produção e sem resposta: repete a mesma declaração, para nunca sair duas notas
  if x is null or not (n.enviada_em is not null and n.ambiente = 1) then x := basalto.dps_montar(n.id); end if;
  if x is null then perform basalto.recusa('Falta: ' || (select string_agg(q ->> 'texto', '; ') from jsonb_array_elements(basalto.nota_falta(n)) q) || '.'); end if;
  update basalto.notas_fiscais set enviada_em = now() where id = n.id returning * into n;
  perform basalto.registrar('nota.enviar', 'nota', n.id::text, n.descricao || case n.ambiente when 2 then ', teste sem valor fiscal' else '' end); return jsonb_build_object('dps', x, 'dps_id', n.dps_id, 'ambiente', n.ambiente, 'empresa', basalto.emissora(n.empresa));
end $$;
create or replace function basalto.f_nota_retorno(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais := basalto.nota_de(basalto.u(p, 'id')); v text := basalto.t(p, 'situacao'); x text := basalto.t(p, 'xml'); z jsonb; v_msg text := left(basalto.t(p, 'motivo'), 2000);
begin
  if n.estado <> 'aprovada' or n.enviada_em is null then perform basalto.recusa('Esta nota não espera resposta.'); end if;
  if v = 'aceita' then
    z := basalto.nfse_ler(n, x, true);
    if n.ambiente = 2 then
      update basalto.notas_fiscais set testada_em = now() where id = n.id;
      insert into basalto.nota_arquivos (nota_id, teste_xml) values (n.id, x) on conflict (nota_id) do update set teste_xml = excluded.teste_xml, atualizado_em = now();
    else
      update basalto.notas_fiscais set estado = 'emitida', numero = z ->> 'numero', chave_acesso = z ->> 'chave', emitida_em = now() where id = n.id;
      insert into basalto.nota_arquivos (nota_id, nfse_xml) values (n.id, x) on conflict (nota_id) do update set nfse_xml = excluded.nfse_xml, atualizado_em = now();
    end if;
  elsif v = 'recusada' then
    if v_msg is null then perform basalto.recusa('Falta a resposta do emissor.'); end if;
    update basalto.notas_fiscais set estado = 'rejeitada', motivo = v_msg, aprovada_por = null, enviada_em = null where id = n.id;
    insert into basalto.nota_arquivos (nota_id, retorno) values (n.id, p -> 'erros') on conflict (nota_id) do update set retorno = excluded.retorno, atualizado_em = now();
  else perform basalto.recusa('Resposta desconhecida.'); end if;
  perform basalto.registrar('nota.' || case when v = 'recusada' then 'rejeitada' when n.ambiente = 2 then 'testada' else 'emitida' end, 'nota', n.id::text, n.descricao || coalesce(' nº ' || (z ->> 'numero'), '') || coalesce(': ' || v_msg, '')); return jsonb_build_object('teste', n.ambiente = 2, 'numero', z ->> 'numero');
end $$;

-- ---------- caixa ----------
create or replace function basalto.itens_caixa_fiscal() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb) language plpgsql stable security definer set search_path = '' as $$
begin
  if not basalto.ve_dinheiro() then return; end if;
  return query select 'fiscal:' || e.chave, 'fazer', 'Completar os dados fiscais', e.nome || ' · há nota esperando', 'Completar', 'financeiro/fiscal', null::date, 58, 'neutro', null::jsonb from basalto.empresas e
    where e.emite_por is null and basalto.cuida(e.chave) and not exists (select 1 from basalto.fiscal f where f.empresa = e.chave and f.simples is not null) and exists (select 1 from basalto.notas_fiscais n where basalto.emissora(n.empresa) = e.chave and n.estado in ('rascunho','aprovada'));
  return query select 'certificado:' || f.empresa, 'avisos', case when f.certificado_ate < basalto.hoje() then 'O certificado da empresa venceu' else 'O certificado da empresa vence em ' || (f.certificado_ate - basalto.hoje()) || ' dias' end, e.nome || ' · sem ele a nota só sai pelo portal', 'Ver', 'financeiro/fiscal', f.certificado_ate, 50, case when f.certificado_ate < basalto.hoje() then 'perigo' else 'atencao' end, null::jsonb
    from basalto.fiscal f join basalto.empresas e on e.chave = f.empresa where basalto.cuida(f.empresa) and f.direto and f.certificado_ate <= basalto.hoje() + 30;
end $$;
create or replace function basalto.itens_caixa() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb)
language sql stable security definer set search_path = '' as $$
  -- a nota abre na própria nota, não na lista
  select t.id, t.grupo, t.titulo, t.detalhe, t.verbo, case when t.href = 'financeiro/notas' then t.href || '/' || split_part(t.id, ':', 2) else t.href end, t.prazo, t.peso, t.tom, t.ato from basalto.itens_caixa_trabalho() t union all select * from basalto.itens_caixa_equipe() union all select * from basalto.itens_caixa_fiscal() $$;

alter function basalto.traduz_erro(text, text) rename to traduz_erro_equipe;
create or replace function basalto.traduz_erro(p_regra text, p_msg text) returns text language sql immutable set search_path = '' as $$
  select case p_regra
    when 'fiscal_serie_check' then 'A série vai de 1 a 49999.' when 'fiscal_inscricao_municipal_check' then 'Confira a inscrição municipal.' when 'fiscal_tributos_simples_check' then 'Confira o percentual de tributos.'
    when 'servico_municipal_ck' then 'O código da cidade tem 3 números.' when 'servico_indop_ck' then 'O indicador da operação tem 6 números.' when 'servico_ibs_ck' then 'O CST tem 3 números.' when 'fiscal_servicos_nome_check' then 'Dê um nome de 3 a 120 letras.'
    when 'notas_fiscais_doc_tecnico_check' then 'O número do RRT ou ART tem até 40 letras.' when 'notas_fiscais_chave_acesso_key' then 'Esta nota já foi registrada em outra parcela.'
    else basalto.traduz_erro_equipe(p_regra, p_msg) end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('fiscal','leitura','{socia,financeiro,contador}'), ('fiscal_salvar','humano','{socia,financeiro}'), ('fiscal_servico_salvar','escrita','{socia,financeiro}'), ('cliente_fiscal_salvar','escrita','{socia,financeiro}'),
  ('nota','leitura','{socia,financeiro,contador}'), ('nota_salvar','escrita','{socia,financeiro}'), ('nota_transmitir','humano','{socia,financeiro}'), ('nota_retorno','humano','{socia,financeiro}');
select basalto.fechar_tudo();
