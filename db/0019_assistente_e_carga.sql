-- 0019: o assistente (MCP) e a carga do que já existe.
--
-- O assistente entra com a sessão da pessoa e pela mesma porta. Só passa com uma
-- conexão autorizada na tela, com prazo e limite (RN-100 a RN-106), e só alcança as
-- ações marcadas abaixo.
--
-- Carga: o assistente envia linhas, o banco ensaia tudo e aponta o que não bate.
-- Nada vira cadastro até uma sócia confirmar na tela: pagamento, aceite e protocolo
-- antigos também são atos de pessoa.

-- ============================================================================
-- 1. Conexões
-- ============================================================================
create table basalto.conexoes (
  id uuid primary key default gen_random_uuid(),
  registro integer not null references basalto.membros(registro),
  cliente_id text not null check (length(cliente_id) between 1 and 200),
  nome text not null check (length(nome) between 1 and 80),
  destino text,
  sigilosos boolean not null default false,                    -- RN-105: projeto sigiloso só com liberação
  autorizada_em timestamptz not null default now(),
  vence_em timestamptz not null,
  encerrada_em timestamptz, encerrada_por integer references basalto.membros(registro),
  ultimo_uso timestamptz, usos integer not null default 0,
  unique (registro, cliente_id)
);
create table basalto.conexao_usos (
  conexao_id uuid not null references basalto.conexoes(id) on delete cascade,
  hora timestamptz not null, acao text not null, n integer not null default 1,
  primary key (conexao_id, hora, acao)
);
alter table basalto.api_acoes add column assistente boolean not null default false;

create or replace function basalto.conexao_atual() returns basalto.conexoes language sql stable security definer set search_path = '' as $$
  select c from basalto.conexoes c where c.registro = basalto.eu() and c.cliente_id = basalto.conector_atual() $$;
create or replace function basalto.nome_conector() returns text language sql stable security definer set search_path = '' as $$
  select coalesce((basalto.conexao_atual()).nome, basalto.conector_atual()) $$;

-- o pedido alcança um projeto sigiloso? Pelo código, pelo id ou por algo que é dele
create or replace function basalto.toca_sigiloso(p jsonb) returns boolean language sql stable security definer set search_path = '' as $$
  with v as (select upper(btrim(value)) x from jsonb_each_text(p) where jsonb_typeof(p -> key) = 'string'), s as (select id, codigo, apelidos, proposta_id from basalto.projetos where sigiloso and empresa = basalto.emp())
  select exists (select 1 from s where codigo in (select x from v) or apelidos && array(select x from v) or upper(id::text) in (select x from v) or upper(proposta_id::text) in (select x from v)
    or exists (select 1 from basalto.atividades a where a.projeto_id = s.id and (a.codigo in (select x from v) or upper(a.id::text) in (select x from v)))
    or exists (select 1 from basalto.processos a where a.projeto_id = s.id and (upper(a.id::text) in (select x from v) or exists (select 1 from basalto.pareceres r left join basalto.exigencias g on g.parecer_id = r.id where r.processo_id = a.id and (upper(r.id::text) in (select x from v) or upper(g.id::text) in (select x from v)))))
    or exists (select 1 from basalto.comunicacoes a where a.projeto_id = s.id and upper(a.id::text) in (select x from v))
    or exists (select 1 from basalto.projeto_documentos a where a.projeto_id = s.id and upper(a.id::text) in (select x from v))
    or exists (select 1 from basalto.chamados a where a.projeto_id = s.id and (a.codigo in (select x from v) or upper(a.id::text) in (select x from v)))
    or exists (select 1 from basalto.lancamentos a where a.projeto_id = s.id and upper(a.id::text) in (select x from v))) $$;

-- nulo: pode seguir. Senão, a resposta pronta
create or replace function basalto.conector_confere(a basalto.api_acoes, p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conexoes := basalto.conexao_atual(); v_n integer; v_max integer := case when a.tipo = 'escrita' then 60 else 240 end;
begin
  if c.id is null then return '{"status":"sem_conexao","mensagem":"Este assistente não foi autorizado no Panorama. Conecte de novo e autorize na tela."}'; end if;
  if c.encerrada_em is not null then return '{"status":"sem_conexao","mensagem":"Esta conexão foi encerrada. Para voltar, renove em Assistentes, no Panorama."}'; end if;
  if c.vence_em < now() then return '{"status":"sem_conexao","mensagem":"Esta conexão venceu. Renove em Assistentes, no Panorama."}'; end if;
  if not a.assistente then return '{"status":"recusado","mensagem":"Fora do alcance do assistente: só aparece para uma pessoa, na tela."}'; end if;
  if a.acao in ('comercial','oportunidade','proposta','proposta_criar','proposta_salvar','oportunidade_salvar') and not basalto.tem('socia') then           -- RN-106
    return '{"status":"recusado","mensagem":"Proposta só passa pelo assistente de quem é da sociedade."}'; end if;
  if not c.sigilosos and basalto.toca_sigiloso(p) then
    return '{"status":"recusado","mensagem":"Projeto sigiloso: esta conexão não tem liberação para ele."}'; end if;
  insert into basalto.conexao_usos as z (conexao_id, hora, acao) values (c.id, date_trunc('hour', now()), a.acao) on conflict (conexao_id, hora, acao) do update set n = z.n + 1 returning n into v_n;
  if v_n > v_max then return jsonb_build_object('status', 'limite', 'mensagem', 'Limite por hora desta ferramenta: ' || v_max || '. Espere a próxima hora.'); end if;
  update basalto.conexoes set ultimo_uso = now(), usos = usos + 1 where id = c.id;
  if v_n = 1 then delete from basalto.conexao_usos where conexao_id = c.id and hora < now() - interval '7 days'; end if;
  return null;
end $$;

-- o que nunca vai ao assistente: CPF, dado bancário, margem, custo interno, onde está a credencial (RN-106) e projeto sigiloso (RN-105)
create or replace function basalto.poda(j jsonb, p_sigilo text default null) returns jsonb language plpgsql immutable set search_path = '' as $$
declare r jsonb; k text; v jsonb; x jsonb;
begin
  if jsonb_typeof(j) = 'object' then
    r := '{}';
    for k, v in select * from jsonb_each(j) loop
      if k in ('custos','margem','aliquota','valor_hora','reserva_h','pix','dados_fiscais','nascimento','cofre_ref','remuneracao','salario','agencia','conta_numero','aceite') then continue; end if;
      if jsonb_typeof(v) = 'string' and k in ('documento','cpf') and length(regexp_replace(v #>> '{}', '[^0-9]', '', 'g')) = 11 then continue; end if;
      if p_sigilo is not null and jsonb_typeof(v) = 'string' and v #>> '{}' ~ p_sigilo then return null; end if;
      x := basalto.poda(v, p_sigilo); if x is not null then r := r || jsonb_build_object(k, x); end if;
    end loop; return r;
  elsif jsonb_typeof(j) = 'array' then
    return coalesce((select jsonb_agg(y order by o) from (select basalto.poda(e, p_sigilo) y, o from jsonb_array_elements(j) with ordinality z(e, o)) q where y is not null), '[]');
  end if; return j;
end $$;

-- a porta, agora com a conferência do assistente. A contagem do limite fica mesmo quando a ação é recusada
create or replace function public.basalto_api(p_acao text, p_empresa text default null, p_dados jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a basalto.api_acoes; r jsonb; v_reg integer; v_uid uuid := auth.uid(); v_msg text; v_det text; v_con text; v_sig text;
begin
  perform set_config('basalto.empresa', '', true), set_config('basalto.registro', '', true), set_config('basalto.via', '', true), set_config('basalto.carga', '', true);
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
  if not basalto.ato_humano() then
    if v_reg is null then return jsonb_build_object('status', 'sem_acesso'); end if;
    if jsonb_typeof(coalesce(p_dados, '{}')) <> 'object' then return '{"status":"recusado","mensagem":"Os dados não vieram como objeto."}'; end if;
    r := basalto.conector_confere(a, coalesce(p_dados, '{}'::jsonb)); if r is not null then return r; end if;
  end if;
  begin
    execute format('select basalto.f_%s($1)', a.acao) into r using coalesce(p_dados, '{}'::jsonb);
  exception
    when sqlstate 'BS001' then
      get stacked diagnostics v_msg = message_text, v_det = pg_exception_detail;
      return jsonb_strip_nulls(jsonb_build_object('status', 'recusado', 'mensagem', v_msg, 'campo', nullif(v_det, '')));
    when check_violation or not_null_violation or unique_violation or foreign_key_violation or invalid_text_representation
      or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then
      get stacked diagnostics v_msg = message_text, v_con = constraint_name;
      return jsonb_build_object('status', 'recusado', 'mensagem', basalto.traduz_erro(v_con, v_msg), 'regra', v_con);
  end;
  if not basalto.ato_humano() then
    if not coalesce((basalto.conexao_atual()).sigilosos, false) then select '(^|[^0-9A-Za-z])(' || string_agg(codigo || '|' || id, '|') || ')([^0-9]|$)' into v_sig from basalto.projetos where sigiloso; end if;
    r := basalto.poda(coalesce(r, '{}'::jsonb), v_sig); if r is null then return '{"status":"recusado","mensagem":"Projeto sigiloso: esta conexão não tem liberação para ele."}'; end if;
  end if;
  return jsonb_build_object('status', 'ok') || coalesce(r, '{}'::jsonb);
end $$;

-- a trilha e o comentário dizem o nome do assistente, não o código dele
create or replace function basalto.registrar(p_acao text, p_objeto text, p_id text, p_resumo text default null, p_antes jsonb default null, p_depois jsonb default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into basalto.trilha (empresa, registro, ator, via, acao, objeto, objeto_id, resumo, antes, depois)
  values (basalto.emp(), basalto.eu(),
    coalesce((select nome from basalto.membros where registro = basalto.eu()), current_setting('basalto.ator', true), 'sistema'),
    coalesce(basalto.nome_conector(), nullif(current_setting('basalto.via', true), ''), 'portal'),
    p_acao, p_objeto, p_id, regexp_replace(p_resumo, '#[0-9a-f]{24,}', '#…', 'g'), p_antes, p_depois);
end $$;
create or replace function basalto.comentario_via() returns trigger language plpgsql security definer set search_path = '' as $$
begin if new.via = basalto.conector_atual() then new.via := basalto.nome_conector(); end if; return new; end $$;
create trigger comentarios_via before insert on basalto.comentarios for each row execute function basalto.comentario_via();

create or replace function basalto.f_conexoes(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('conexoes', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'destino', c.destino, 'pessoa', m.nome, 'minha', c.registro = basalto.eu(), 'sigilosos', c.sigilosos, 'autorizada_em', c.autorizada_em, 'vence_em', c.vence_em,
      'encerrada_em', c.encerrada_em, 'ultimo_uso', c.ultimo_uso, 'usos', c.usos) order by c.encerrada_em nulls first, c.vence_em desc) from basalto.conexoes c join basalto.membros m using (registro) where c.registro = basalto.eu() or basalto.tem('socia','admin_tecnico')), '[]')) $$;
create or replace function basalto.f_conexao_autorizar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conexoes; v_dias integer := coalesce(basalto.i(p, 'dias'), 30);
begin
  if basalto.t(p, 'cliente_id') is null then perform basalto.recusa('O pedido do assistente veio sem identificação. Comece de novo por ele.'); end if;
  if v_dias not between 1 and 90 then perform basalto.recusa('A conexão vale de 1 a 90 dias.', 'dias'); end if;
  if basalto.b(p, 'sigilosos') and not basalto.tem('socia') then perform basalto.recusa('Só a sociedade libera projeto sigiloso.', 'sigilosos'); end if;
  insert into basalto.conexoes as z (registro, cliente_id, nome, destino, sigilosos, vence_em) values (basalto.eu(), basalto.t(p, 'cliente_id'), left(coalesce(basalto.t(p, 'nome'), 'Assistente'), 80), left(basalto.t(p, 'destino'), 200), basalto.b(p, 'sigilosos'), now() + make_interval(days => v_dias))
    on conflict (registro, cliente_id) do update set nome = excluded.nome, destino = excluded.destino, sigilosos = excluded.sigilosos, vence_em = excluded.vence_em, autorizada_em = now(), encerrada_em = null, encerrada_por = null returning * into c;
  perform basalto.registrar('conexao.autorizar', 'acesso', basalto.eu()::text, c.nome || ' conectado até ' || to_char(c.vence_em at time zone 'America/Sao_Paulo', 'DD/MM/YYYY') || case when c.sigilosos then ', com projetos sigilosos' else '' end); return jsonb_build_object('id', c.id, 'vence_em', c.vence_em);
end $$;
create or replace function basalto.f_conexao_renovar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conexoes;
begin
  if coalesce(basalto.i(p, 'dias'), 30) not between 1 and 90 then perform basalto.recusa('A conexão vale de 1 a 90 dias.', 'dias'); end if;
  update basalto.conexoes set vence_em = now() + make_interval(days => coalesce(basalto.i(p, 'dias'), 30)), encerrada_em = null, encerrada_por = null where id = basalto.u(p, 'id') and registro = basalto.eu() returning * into c;
  if not found then perform basalto.recusa('Só quem conectou pode renovar.'); end if;
  perform basalto.registrar('conexao.renovar', 'acesso', c.registro::text, c.nome || ' renovado até ' || to_char(c.vence_em at time zone 'America/Sao_Paulo', 'DD/MM/YYYY')); return '{}';
end $$;
create or replace function basalto.f_conexao_encerrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conexoes;
begin
  update basalto.conexoes set encerrada_em = now(), encerrada_por = basalto.eu() where id = basalto.u(p, 'id') and encerrada_em is null and (registro = basalto.eu() or basalto.tem('socia')) returning * into c;
  if not found then perform basalto.recusa('Conexão não encontrada, ou já encerrada.'); end if;
  perform basalto.registrar('conexao.encerrar', 'acesso', c.registro::text, c.nome || ' desconectado de ' || basalto.nome_de(c.registro)); return jsonb_build_object('cliente_id', c.cliente_id, 'minha', c.registro = basalto.eu());
end $$;

-- ============================================================================
-- 2. O que a carga aceita
-- ============================================================================
create table basalto.carga_tipos (
  tipo text primary key, ordem integer not null unique, nome text not null, plural text not null,
  empresa text references basalto.empresas(chave),              -- nulo: as duas
  dica text, campos jsonb not null
);
create or replace function basalto.carga_campos(variadic p text[]) returns jsonb language sql immutable set search_path = '' as $$
  -- campo|nome|tipo|obrigatorio|extra|dica. extra: dom=<domínio>, uma lista de opções, ou o tipo da referência
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('campo', split_part(x, '|', 1), 'nome', split_part(x, '|', 2), 'tipo', split_part(x, '|', 3), 'obrigatorio', case when split_part(x, '|', 4) = '*' then true end,
    'dominio', case when split_part(x, '|', 5) like 'dom=%' then substr(split_part(x, '|', 5), 5) end, 'ref', case when split_part(x, '|', 3) = 'ref' then split_part(x, '|', 5) end,
    'opcoes', case when split_part(x, '|', 3) = 'escolha' and split_part(x, '|', 5) not like 'dom=%' then to_jsonb(string_to_array(split_part(x, '|', 5), ',')) end, 'dica', nullif(split_part(x, '|', 6), ''))) order by o) from unnest(p) with ordinality z(x, o) $$;
insert into basalto.carga_tipos (tipo, ordem, nome, plural, empresa, dica, campos) values
('cliente', 10, 'Cliente', 'Clientes', null, 'Um por CNPJ ou CPF. Quem já existe é reconhecido e não muda.', basalto.carga_campos('razao_social|Nome ou razão social|texto|*','nome_fantasia|Nome fantasia|texto','documento|CNPJ ou CPF|texto','grupo|Grupo|texto','papel|Papel|escolha||final,contratante_tecnico,indicador','situacao|Situação|escolha||prospect,ativo,inativo,nao_contatar','origem|De onde veio|texto','canal_preferido|Canal preferido|escolha||whatsapp,email,telefone,portal','observacao|Observação|texto')),
('contato', 20, 'Contato', 'Contatos', null, 'Só pessoas ligadas a projeto ou proposta. Não traga agenda pessoal.', basalto.carga_campos('cliente|Cliente|ref|*|cliente','nome|Nome|texto|*','funcao|Função|texto','email|E-mail|texto','telefone|Telefone|texto','decide|Decide|logico','fornece_documento|Manda documento|logico','recebe_andamento|Recebe andamento|logico','recebe_cobranca|Recebe cobrança|logico','observacao|Observação|texto')),
('estabelecimento', 30, 'Unidade', 'Unidades', null, 'O endereço da obra ou do serviço.', basalto.carga_campos('cliente|Cliente|ref|*|cliente','nome|Nome|texto|*','municipio|Município|texto|*','uf|UF|texto','documento|CNPJ da unidade|texto','tipologia|Tipologia|escolha||tipologias','endereco|Endereço|texto','area_m2|Área em m²|numero','situacao_imovel|Imóvel|escolha||proprio,alugado,a_adquirir,cedido','cnaes|CNAEs|lista','licenca_vence_em|Licença vence em|data')),
('parceiro', 40, 'Parceiro', 'Parceiros', null, 'Sem valores nem percentuais: o acordo entra por projeto, na tela.', basalto.carga_campos('nome|Nome|texto|*','especialidade|Especialidade|texto|*','registro_profissional|Registro no conselho|texto','tipo_fiscal|Recebe como|escolha||pf,mei,pj','email|E-mail|texto','telefone|Telefone|texto','sigilo_assinado_em|Sigilo assinado em|data','acordo_ref|Onde está o acordo|texto','observacao|Observação|texto')),
('proposta', 50, 'Proposta', 'Propostas', null, 'Uma linha por proposta, com o número que ela já tem.', basalto.carga_campos('numero|Número|texto|||Mantenha o que já foi enviado. Vazio: o sistema numera.','numero_antigo|Número antigo|texto|||Quando o original está fora do padrão.','titulo|O que é|texto|*','cliente|Cliente|ref|*|cliente','estabelecimento|Unidade|ref||estabelecimento','orgao|Órgão|ref||orgao|Exigido na Vitalis depois do rascunho.','tipologia|Tipologia|escolha||tipologias','modalidade|Modalidade|escolha||dom=modalidade','servicos|Serviços|lista||dom=servico','data|Data|data|*','estado|Situação|escolha|*|rascunho,enviada,aceita,recusada','itens|Itens|itens|*||Lista de {descricao, valor, tipo}. Tipo: servico, opcional ou abatimento (valor negativo).','valida_ate|Vale até|data','prazo_dias|Prazo em dias|numero','prazo_tipo|Conta o prazo em|escolha||uteis,corridos','motivo|Motivo da recusa|texto','aceita_em|Aceita em|data','aceite_nome|Quem aceitou|texto','aceite_prova|Prova do aceite|texto|||Link do e-mail, do contrato ou do comprovante.','arquivo_url|Link do arquivo|url')),
('projeto', 60, 'Projeto', 'Projetos', null, 'Com o código que já foi usado. Código repetido: um fica, o outro ganha número novo e guarda o antigo em apelidos.', basalto.carga_campos('codigo|Código|texto|||Vazio: o sistema numera.','apelidos|Códigos antigos|lista','nome|Nome|texto|*','cliente|Cliente|ref||cliente','estabelecimento|Unidade|ref||estabelecimento','orgao|Órgão|ref||orgao','proposta|Proposta|ref||proposta','modalidade|Modalidade|escolha|*|dom=modalidade','fase|Fase|escolha|*|dom=fase','situacao|Situação|escolha|*|em_andamento,aguarda_cliente,aguarda_orgao,aguarda_terceiro,aguarda_parceiro,paralisado,concluido,cancelado','situacao_motivo|Motivo|texto','inicio|Começou em|data','encerrado_em|Encerrado em|data','tipologia|Tipologia|escolha||tipologias','servicos|Serviços|lista||dom=servico','proximo_passo|Próximo passo|texto','proximo_em|Próximo passo em|data','prazo_contratual|Prazo no contrato|data','escopo|Escopo|texto','pasta_url|Pasta|url','codigo_externo|Código do contratante|texto','responsavel|Responsável|pessoa','sigiloso|Sigiloso|logico')),
('processo', 70, 'Processo', 'Processos', 'vitalis', 'Só o protocolo da própria Vitalis ou do cliente dela, visto no portal público.', basalto.carga_campos('projeto|Projeto|ref|*|projeto','orgao|Órgão|ref|*|orgao','protocolo|Protocolo|texto','assunto|Assunto|texto','estado|Estado|escolha|*|preparacao,protocolado,em_analise,com_exigencia,aprovado,indeferido,arquivado','protocolado_em|Protocolado em|data','ultima_consulta|Última consulta|data','responde_ate|Responder até|data','consultar_a_cada_dias|Consultar a cada|numero')),
('parecer', 80, 'Parecer', 'Pareceres', 'vitalis', 'O parecer recebido pela Vitalis, com os itens separados.', basalto.carga_campos('processo|Processo|ref|*|processo','numero|Número|texto|*','resultado|Resultado|escolha|*|aprovado,aprovado_condicionado,indeferido,exigencia','emitido_em|Emitido em|data|*','documento_ref|Documento do órgão|texto','respondido_em|Respondido em|data','exigencias|Itens|itens|||Lista de {item, texto, norma, estado, resposta}. Estado: aberta, em_correcao, atendida ou aceita_pelo_orgao.')),
('contrato', 90, 'Contrato mensal', 'Contratos mensais', null, 'Receita ou despesa que se repete. O mês corrente entra sozinho nas contas.', basalto.carga_campos('nome|Nome|texto|*','natureza|Natureza|escolha|*|receita,despesa','categoria|Categoria|escolha|*|dom=categoria','valor|Valor por mês|dinheiro|*','dia_vencimento|Dia do vencimento|numero|*','inicio|Desde|data|*','fim|Até|data','cliente|Cliente|ref||cliente','projeto|Projeto|ref||projeto','horas_mes|Horas por mês|numero')),
('lancamento', 100, 'Lançamento', 'Lançamentos', null, 'Uma linha por entrada ou saída. Com data de pagamento, entra como pago.', basalto.carga_campos('descricao|Descrição|texto|*','natureza|Natureza|escolha|*|receita,despesa','categoria|Categoria|escolha|*|dom=categoria','valor|Valor|dinheiro|*','vence_em|Vence em|data|||Vazio: vale a data do pagamento.','pago_em|Pago em|data','projeto|Projeto|ref||projeto','cliente|Cliente|ref||cliente','parcela|Parcela|numero','reembolsavel|Reembolsável|logico','comprovante_ref|Comprovante|texto')),
('documento', 110, 'Documento', 'Documentos', null, 'Só o índice: o arquivo fica onde está.', basalto.carga_campos('projeto|Projeto|ref|*|projeto','titulo|Título|texto|*','nome_arquivo|Nome do arquivo|texto|*','url|Link|url','pasta|Pasta|escolha||dom=pasta','tipo|Tipo|texto|||recebido, prancha, proposta, memorial ou documento.','folha|Folha|texto','revisao|Revisão|numero','estado|Estado|escolha||recebido,trabalho,conferencia,liberado,protocolado,carimbado,substituido')),
('decisao', 120, 'Decisão', 'Decisões', null, null, basalto.carga_campos('projeto|Projeto|ref|*|projeto','titulo|O que foi decidido|texto|*','decidiu|Quem decidiu|texto|*','motivo|Por quê|texto|*','em|Em|data|*','norma|Norma|texto','descartado|O que foi descartado|texto')),
('atividade', 130, 'Atividade', 'Atividades', null, null, basalto.carga_campos('titulo|Título|texto|*','projeto|Projeto|ref||projeto','descricao|Descrição|texto','estado|Estado|escolha||backlog,a_fazer,em_andamento,em_revisao,concluida','prazo|Prazo|data','concluida_em|Concluída em|data','responsavel|Responsável|pessoa','urgente|Urgente|logico','esperando|Esperando|escolha||cliente,parceiro,orgao,terceiro,pessoa','esperando_quem|Esperando quem|texto')),
('agenda', 140, 'Compromisso', 'Compromissos', null, 'Só trabalho. Valor de visita entra em lançamento.', basalto.carga_campos('titulo|Título|texto|*','tipo|Tipo|escolha|*|visita,reuniao,prazo,outro','dia|Dia|data|*','inicio|Começa|hora','fim|Termina|hora','local|Local|texto','contato|Com quem|texto','projeto|Projeto|ref||projeto','relato|Relato|texto','observacao|Observação|texto')),
('hora', 150, 'Hora trabalhada', 'Horas trabalhadas', null, null, basalto.carga_campos('projeto|Projeto|ref|*|projeto','dia|Dia|data|*','minutos|Minutos|numero|*','tipo|Tipo|escolha|*|dom=hora','nota|O que foi feito|texto','pessoa|Quem|pessoa')),
('ambiente', 160, 'Ambiente técnico', 'Ambientes técnicos', 'basalto', 'Nunca a credencial: só onde ela está guardada.', basalto.carga_campos('projeto|Projeto|ref|*|projeto','nome|Nome|texto|*','tipo|Tipo|escolha|*|desenvolvimento,homologacao,producao','url|Endereço|url','repositorio|Repositório|url','hospedagem|Hospedagem|texto','titular|Conta em nome de|texto','custo_mensal|Custo por mês|dinheiro','vence_em|Vence em|data','observacao|Observação|texto')),
('versao', 170, 'Versão', 'Versões', 'basalto', 'Publicada exige quem aprovou, a prova e o plano de volta.', basalto.carga_campos('projeto|Projeto|ref|*|projeto','numero|Número|texto|*','titulo|Título|texto|*','notas|O que muda|texto','estado|Estado|escolha||planejada,em_construcao,publicada','prevista_em|Prevista para|data','publicada_em|Publicada em|data','aprovou|Quem aprovou|texto','prova|Prova da aprovação|texto','plano_volta|Plano de volta|texto')),
('chamado', 180, 'Chamado', 'Chamados', 'basalto', null, basalto.carga_campos('projeto|Projeto|ref|*|projeto','titulo|Título|texto|*','tipo|Tipo|escolha|*|defeito,incidente,melhoria,duvida','severidade|Severidade|escolha||critica,alta,media,baixa','descricao|Descrição|texto','relator|Quem relatou|texto','aberto_em|Aberto em|data','estado|Estado|escolha||novo,em_andamento,aguarda_cliente,resolvido,fechado','causa|Causa|texto','solucao|Solução|texto','resolvido_em|Resolvido em|data'));

-- ============================================================================
-- 3. A carga
-- ============================================================================
create table basalto.cargas (
  id uuid primary key default gen_random_uuid(),
  empresa text not null references basalto.empresas(chave),
  nome text not null check (length(nome) between 2 and 120), origem text,
  estado text not null default 'aberta' check (estado in ('aberta','encerrada','descartada')),
  registro integer references basalto.membros(registro), via text not null default 'portal',
  criada_em timestamptz not null default now(), conferida_em timestamptz, encerrada_em timestamptz
);
create table basalto.carga_linhas (
  id uuid primary key default gen_random_uuid(),
  carga_id uuid not null references basalto.cargas(id) on delete cascade,
  n bigint generated always as identity,
  tipo text not null references basalto.carga_tipos(tipo),
  chave text not null check (length(chave) between 1 and 200),  -- como a linha se chama na origem: reenviar troca, não duplica
  dados jsonb not null, fonte text not null check (length(fonte) between 2 and 500),
  estado text not null default 'nova' check (estado in ('nova','pronta','igual','pendente','fora','trazida')),
  avisos jsonb not null default '[]', alvo_id text, rota text,
  trazida_em timestamptz, trazida_por integer references basalto.membros(registro),
  unique (carga_id, tipo, chave), constraint carga_linha_alvo_ck check (estado <> 'trazida' or alvo_id is not null)
);
create index carga_linhas_alvo_ix on basalto.carga_linhas (tipo, chave) where alvo_id is not null;
alter table basalto.propostas add column historica boolean not null default false;
alter table basalto.propostas drop constraint proposta_envio_ck;
alter table basalto.propostas add constraint proposta_envio_ck check (estado not in ('enviada','vista','aceita') or (aprovada_por is not null and (pdf_sha256 is not null or historica)));

create or replace function basalto.no_dia(p date) returns timestamptz language sql immutable set search_path = '' as $$ select (p + time '12:00') at time zone 'America/Sao_Paulo' $$;
create or replace function basalto.carga_de(p_id uuid) returns basalto.cargas language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas; begin select * into c from basalto.cargas where id = p_id and empresa = basalto.emp() for update; if not found then perform basalto.recusa('Carga não encontrada nesta empresa.', 'carga'); end if; return c; end $$;
create or replace function basalto.carga_titulo(p jsonb) returns text language sql immutable set search_path = '' as $$
  select left(coalesce(basalto.t(p, 'titulo'), basalto.t(p, 'nome_fantasia'), basalto.t(p, 'razao_social'), basalto.t(p, 'nome'), basalto.t(p, 'descricao'), basalto.t(p, 'protocolo'), basalto.t(p, 'nota'), basalto.t(p, 'numero'), 'Sem título'), 160) $$;
create or replace function basalto.mesmo_nome(a text, b text) returns boolean language sql immutable set search_path = '' as $$ select basalto.nome_limpo(a) = basalto.nome_limpo(b) and coalesce(a, '') <> '' $$;
create or replace function basalto.contador_ate(p_nome text, p_n integer) returns void language sql security definer set search_path = '' as $$
  insert into basalto.contadores as c (empresa, nome, ultimo) values (basalto.emp(), p_nome, p_n) on conflict (empresa, nome) do update set ultimo = greatest(c.ultimo, excluded.ultimo) $$;

-- quem é "Fulano" ou "fulano@…" nesta empresa
create or replace function basalto.carga_pessoa(p text, p_campo text) returns integer language plpgsql stable security definer set search_path = '' as $$
declare v integer[];
begin
  if p is null then return null; end if;
  select array_agg(distinct m.registro) into v from basalto.membros m join basalto.papeis q on q.registro = m.registro and q.empresa = basalto.emp() left join auth.users a on a.id = m.usuario_id where basalto.mesmo_nome(m.nome, p) or lower(a.email) = lower(p);
  if v is null then perform basalto.recusa('Não achei a pessoa "' || left(p, 60) || '" nesta empresa. Convide antes, ou deixe vazio.', p_campo); elsif array_length(v, 1) > 1 then perform basalto.recusa('Há mais de uma pessoa com o nome "' || left(p, 60) || '". Use o e-mail.', p_campo); end if;
  return v[1];
end $$;
-- a referência vale pela chave de outra linha da carga ou pelo que já existe: documento, nome, código, número ou protocolo
create or replace function basalto.carga_ref(p_tipo text, p text, p_campo text, p_cliente uuid default null) returns uuid language plpgsql stable security definer set search_path = '' as $$
declare v uuid[]; e text := basalto.emp(); k jsonb;
begin
  if p is null then return null; end if;
  select array[l.alvo_id::uuid] into v from basalto.carga_linhas l join basalto.cargas c on c.id = l.carga_id where c.empresa = e and l.tipo = p_tipo and l.chave = p and l.alvo_id is not null order by l.carga_id::text = current_setting('basalto.carga', true) desc, l.trazida_em desc nulls last limit 1;
  if v is not null then return v[1]; end if;
  case p_tipo
    when 'cliente' then select array_agg(id) into v from basalto.clientes where empresa = e and (documento = basalto.digitos(p) or basalto.mesmo_nome(razao_social, p) or basalto.mesmo_nome(nome_fantasia, p));
    when 'estabelecimento' then select array_agg(x.id) into v from basalto.estabelecimentos x join basalto.clientes c on c.id = x.cliente_id where c.empresa = e and (p_cliente is null or c.id = p_cliente) and basalto.mesmo_nome(x.nome, p);
    when 'orgao' then select array_agg(id) into v from basalto.orgaos where basalto.mesmo_nome(nome, p);
    when 'proposta' then select array_agg(id) into v from basalto.propostas where empresa = e and estado <> 'substituida' and (numero = upper(p) or conteudo ->> 'numero_antigo' = p);
    when 'projeto' then select array_agg(id) into v from basalto.projetos where empresa = e and codigo = upper(p); if v is null then select array_agg(id) into v from basalto.projetos where empresa = e and (upper(p) = any(apelidos) or codigo_externo = p or basalto.mesmo_nome(nome, p)); end if;
    when 'processo' then select array_agg(id) into v from basalto.processos where empresa = e and protocolo = p;
    else perform basalto.recusa('Referência desconhecida: ' || p_tipo, p_campo); end case;
  if array_length(v, 1) = 1 then return v[1]; elsif v is not null then perform basalto.recusa('"' || left(p, 80) || '" serve para mais de um. Use a chave da linha, o código ou o documento.', p_campo); end if;
  if p_tipo = 'orgao' then perform basalto.recusa('O órgão "' || left(p, 80) || '" não está cadastrado. Cadastre em Conhecimento, ou use o nome de lá.', p_campo); end if;
  if exists (select 1 from basalto.carga_linhas where carga_id::text = current_setting('basalto.carga', true) and tipo = p_tipo and chave = p) then perform basalto.recusa('Depende de "' || left(p, 80) || '", que ainda tem pendência.', p_campo); end if;
  perform basalto.recusa('Não achei "' || left(p, 80) || '" em ' || lower((select plural from basalto.carga_tipos where tipo = p_tipo)) || '. Envie antes, ou confira o nome.', p_campo); return null;
end $$;

-- confere a forma de cada campo. Campo que o sistema não conhece vira aviso, nunca some calado
create or replace function basalto.carga_limpa(p_tipo text, d jsonb, out limpo jsonb, out avisos jsonb) language plpgsql stable security definer set search_path = '' as $$
declare ct basalto.carga_tipos; c jsonb; k text; v text; x text; v_n text;
begin
  select * into ct from basalto.carga_tipos where tipo = p_tipo; limpo := '{}'; avisos := '[]';
  if ct.empresa is not null and ct.empresa <> basalto.emp() then perform basalto.recusa(ct.nome || ' não existe nesta empresa.'); end if;
  for k in select jsonb_object_keys(d) loop if not exists (select 1 from jsonb_array_elements(ct.campos) z where z ->> 'campo' = k) and coalesce(basalto.t(d, k), '') <> '' then avisos := avisos || jsonb_build_object('campo', k, 'mensagem', 'O campo "' || left(k, 40) || '" não existe aqui e não será trazido.'); end if; end loop;
  for c in select * from jsonb_array_elements(ct.campos) loop
    k := c ->> 'campo'; v_n := c ->> 'nome'; v := basalto.t(d, k);
    if v is null or d -> k in ('null'::jsonb, '[]'::jsonb) then if (c ->> 'obrigatorio')::boolean then perform basalto.recusa('Falta: ' || v_n || '.', k); end if; continue; end if;
    case c ->> 'tipo'
      when 'data' then
        if v !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then perform basalto.recusa(v_n || ': escreva a data como 2026-12-31.', k); end if; begin perform v::date; exception when others then perform basalto.recusa(v_n || ': esta data não existe.', k); end;
      when 'hora' then if v !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then perform basalto.recusa(v_n || ': escreva a hora como 14:30.', k); end if;
      when 'dinheiro', 'numero' then if v !~ '^-?[0-9]{1,12}(\.[0-9]{1,4})?$' then perform basalto.recusa(v_n || ': não é um número. Exemplo: 1250.50.', k); end if;
      when 'logico' then if v not in ('true','false') then perform basalto.recusa(v_n || ': use true ou false.', k); end if;
      when 'url' then if v !~ '^https?://' then perform basalto.recusa(v_n || ': o link começa com https://.', k); end if;
      when 'lista', 'itens' then if jsonb_typeof(d -> k) <> 'array' then perform basalto.recusa(v_n || ': envie uma lista.', k); end if;
        if c ->> 'dominio' is not null then foreach x in array basalto.lista(d, k) loop perform basalto.valida(c ->> 'dominio', x, k); end loop; end if;
      when 'escolha' then
        if c ->> 'dominio' is not null then perform basalto.valida(c ->> 'dominio', v, k);
        elsif c -> 'opcoes' = '["tipologias"]' then if not exists (select 1 from basalto.tipologias where chave = v and empresa = basalto.emp()) then perform basalto.recusa(v_n || ': "' || left(v, 60) || '" não está na lista.', k); end if;
        elsif not c -> 'opcoes' ? v then perform basalto.recusa(v_n || ': "' || left(v, 60) || '" não está na lista.', k); end if;
      else null; end case;
    limpo := limpo || jsonb_build_object(k, d -> k);
  end loop;
end $$;

-- traz uma linha. Usa as mesmas funções das telas, então as mesmas regras valem
create or replace function basalto.carga_trazer(l basalto.carga_linhas) returns jsonb language plpgsql security definer set search_path = '' as $$
declare p jsonb; av jsonb; e text := basalto.emp(); r jsonb; v uuid; v_rota text; cli uuid; est uuid; org uuid; prj basalto.projetos; pro basalto.processos; o uuid; z jsonb; k integer := 0; v_t text; v_d date; v_n integer; emp basalto.empresas; q basalto.propostas; v_x uuid; v_reg integer;
begin
  select * into p, av from basalto.carga_limpa(l.tipo, l.dados); select * into emp from basalto.empresas where chave = e;
  -- a mesma linha da origem já veio em outra carga
  select x.alvo_id::uuid, x.rota into v, v_rota from basalto.carga_linhas x join basalto.cargas c on c.id = x.carga_id where c.empresa = e and x.tipo = l.tipo and x.chave = l.chave and x.id <> l.id and x.estado in ('trazida','igual') and x.alvo_id is not null limit 1;
  if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Já veio em outra carga.', 'avisos', av); end if;
  if p ? 'cliente' then cli := basalto.carga_ref('cliente', basalto.t(p, 'cliente'), 'cliente'); end if;
  if p ? 'estabelecimento' then est := basalto.carga_ref('estabelecimento', basalto.t(p, 'estabelecimento'), 'estabelecimento', cli); end if;
  if p ? 'orgao' then org := basalto.carga_ref('orgao', basalto.t(p, 'orgao'), 'orgao'); end if;
  if p ? 'projeto' then select * into prj from basalto.projetos where id = basalto.carga_ref('projeto', basalto.t(p, 'projeto'), 'projeto'); p := p || jsonb_build_object('projeto', prj.codigo); end if;

  if l.tipo = 'cliente' then
    v_t := basalto.digitos(basalto.t(p, 'documento'));
    select id into v from basalto.clientes where empresa = e and ((v_t is not null and documento = v_t) or ((v_t is null or documento is null) and (basalto.mesmo_nome(razao_social, basalto.t(p, 'razao_social')) or basalto.mesmo_nome(nome_fantasia, basalto.t(p, 'razao_social'))))) order by documento = v_t desc nulls last limit 1;
    if v is not null then return jsonb_build_object('id', v, 'rota', 'clientes/' || v, 'igual', 'Este cliente já existe. Nada muda nele.', 'avisos', av); end if;
    if v_t is null then av := av || jsonb_build_object('campo', 'documento', 'mensagem', 'Sem CNPJ ou CPF: complete antes de emitir nota.'); end if;
    v := (basalto.f_cliente_salvar(jsonb_build_object('situacao', 'ativo') || p) ->> 'id')::uuid; v_rota := 'clientes/' || v;
  elsif l.tipo = 'contato' then
    select id into v from basalto.contatos where cliente_id = cli and basalto.mesmo_nome(nome, basalto.t(p, 'nome')); v_rota := 'clientes/' || cli; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este contato já existe no cliente.', 'avisos', av); end if;
    v := (basalto.f_contato_salvar(p || jsonb_build_object('cliente_id', cli)) ->> 'id')::uuid;
  elsif l.tipo = 'estabelecimento' then
    select id into v from basalto.estabelecimentos where cliente_id = cli and basalto.mesmo_nome(nome, basalto.t(p, 'nome')); v_rota := 'clientes/' || cli; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Esta unidade já existe no cliente.', 'avisos', av); end if;
    v := (basalto.f_estabelecimento_salvar(p || jsonb_build_object('cliente_id', cli)) ->> 'id')::uuid;
  elsif l.tipo = 'parceiro' then
    select id into v from basalto.parceiros where empresa = e and basalto.mesmo_nome(nome, basalto.t(p, 'nome')); if v is not null then return jsonb_build_object('id', v, 'rota', 'parceiros/' || v, 'igual', 'Este parceiro já existe.', 'avisos', av); end if;
    v := (basalto.f_parceiro_salvar(p) ->> 'id')::uuid; v_rota := 'parceiros/' || v;

  elsif l.tipo = 'proposta' then
    v_t := upper(basalto.t(p, 'numero')); v_d := basalto.d(p, 'data');
    if v_t is not null then
      if v_t !~ ('^' || emp.prefixo_proposta || '-[0-9]{6}-[0-9]{2}$') then perform basalto.recusa('O número segue ' || emp.prefixo_proposta || '-AAMMDD-NN. Escreva este em numero_antigo e deixe o número vazio.', 'numero'); end if;
      select id into v from basalto.propostas where empresa = e and numero = v_t order by revisao desc limit 1; if v is not null then return jsonb_build_object('id', v, 'rota', 'propostas/' || v_t, 'igual', 'Esta proposta já existe.', 'avisos', av); end if;
      perform basalto.contador_ate('proposta-' || substr(v_t, 5, 6), right(v_t, 2)::integer);
    else
      loop v_t := emp.prefixo_proposta || '-' || to_char(v_d, 'YYMMDD') || '-' || lpad(basalto.proximo(e, 'proposta-' || to_char(v_d, 'YYMMDD'))::text, 2, '0'); exit when not exists (select 1 from basalto.propostas where numero = v_t); end loop;
      av := av || jsonb_build_object('campo', 'numero', 'mensagem', 'Sem número: vai receber um.');
    end if;
    if v_d > basalto.hoje() then perform basalto.recusa('A data da proposta não pode ser futura.', 'data'); end if;
    o := (basalto.f_oportunidade_salvar((p - 'orgao') || jsonb_build_object('cliente_id', cli, 'estabelecimento_id', est, 'orgao_id', org, 'origem', 'carga')) ->> 'id')::uuid; r := p -> 'itens';
    if jsonb_array_length(r) = 0 then perform basalto.recusa('Falta: Itens.', 'itens'); end if;
    if basalto.t(p, 'estado') = 'recusada' and basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo da recusa.', 'motivo'); end if;
    if basalto.t(p, 'estado') = 'aceita' and (basalto.t(p, 'aceite_nome') is null or basalto.t(p, 'aceite_prova') is null) then perform basalto.recusa('Proposta aceita precisa de quem aceitou e da prova.', case when basalto.t(p, 'aceite_nome') is null then 'aceite_nome' else 'aceite_prova' end); end if;
    -- o gatilho da oportunidade confere órgão e impedimento, como na tela
    update basalto.oportunidades set estagio = case basalto.t(p, 'estado') when 'rascunho' then 'precificacao' when 'enviada' then 'proposta_enviada' when 'aceita' then 'ganha' else 'perdida' end, motivo_perda = case when basalto.t(p, 'estado') = 'recusada' then basalto.t(p, 'motivo') end, criado_em = basalto.no_dia(v_d), estagio_desde = basalto.no_dia(coalesce(basalto.d(p, 'aceita_em'), v_d)) where id = o;
    insert into basalto.propostas (empresa, oportunidade_id, numero, estado, historica, conteudo, condicoes, valida_ate, prazo_dias, prazo_tipo, aprovada_por, aprovada_em, enviada_em, aceita_em, aceite, motivo_recusa, criado_por, criado_em)
    values (e, o, v_t, basalto.t(p, 'estado'), basalto.t(p, 'estado') <> 'rascunho', jsonb_strip_nulls(jsonb_build_object('objeto', basalto.t(p, 'titulo'), 'escopo', '[]'::jsonb, 'responsabilidades', '[]'::jsonb, 'nao_incluidos', '[]'::jsonb, 'condicoes_gerais', '[]'::jsonb, 'arquivo_url', basalto.t(p, 'arquivo_url'), 'numero_antigo', basalto.t(p, 'numero_antigo'))),
      jsonb_build_object('parcelas', case when basalto.t(p, 'estado') = 'rascunho' then coalesce(emp.parametros -> 'parcelas_padrao', '[]') else '[]' end), basalto.d(p, 'valida_ate'), basalto.i(p, 'prazo_dias'), coalesce(basalto.t(p, 'prazo_tipo'), 'uteis'),
      case when basalto.t(p, 'estado') <> 'rascunho' then basalto.eu() end, case when basalto.t(p, 'estado') <> 'rascunho' then basalto.no_dia(v_d) end, case when basalto.t(p, 'estado') <> 'rascunho' then basalto.no_dia(v_d) end,
      case when basalto.t(p, 'estado') = 'aceita' then basalto.no_dia(coalesce(basalto.d(p, 'aceita_em'), v_d)) end, case when basalto.t(p, 'estado') = 'aceita' then jsonb_build_object('nome', basalto.t(p, 'aceite_nome'), 'forma', 'carga', 'prova', basalto.t(p, 'aceite_prova'), 'registrado_por', basalto.eu(), 'opcionais', '[]'::jsonb) end,
      basalto.t(p, 'motivo'), basalto.eu(), basalto.no_dia(v_d)) returning * into q;
    for z in select * from jsonb_array_elements(r) loop k := k + 1;
      if basalto.t(z, 'descricao') is null or coalesce(z ->> 'valor', '') !~ '^-?[0-9]{1,12}(\.[0-9]{1,2})?$' then perform basalto.recusa('Item ' || k || ': precisa de descrição e de valor com ponto, como 1250.50.', 'itens'); end if;
      insert into basalto.proposta_itens (proposta_id, ordem, descricao, tipo, valor) values (q.id, k, basalto.t(z, 'descricao'), coalesce(basalto.t(z, 'tipo'), case when basalto.n(z, 'valor') < 0 then 'abatimento' else 'servico' end), basalto.n(z, 'valor'));
    end loop;
    insert into basalto.proposta_custos (proposta_id) values (q.id); perform basalto.registrar('proposta.trazer', 'proposta', q.numero, q.numero || ' trazida, ' || q.estado); v := q.id; v_rota := 'propostas/' || q.numero;

  elsif l.tipo = 'projeto' then
    v_t := upper(basalto.t(p, 'codigo')); v_d := coalesce(basalto.d(p, 'inicio'), basalto.hoje()); if p ? 'proposta' then v_x := basalto.carga_ref('proposta', basalto.t(p, 'proposta'), 'proposta'); end if;
    if v_t is not null then
      if v_t !~ ('^' || emp.prefixo_projeto || '[0-9]{4}-[0-9]{3}$') then perform basalto.recusa('O código segue ' || emp.prefixo_projeto || '2026-001. Escreva este em apelidos e deixe o código vazio.', 'codigo'); end if;
      select * into prj from basalto.projetos where codigo = v_t;
      if found and prj.empresa = e and basalto.mesmo_nome(prj.nome, basalto.t(p, 'nome')) then return jsonb_build_object('id', prj.id, 'rota', 'projetos/' || prj.codigo, 'igual', 'Este projeto já existe. Nada muda nele.', 'avisos', av);
      elsif found then perform basalto.recusa('O código ' || v_t || ' já é de "' || prj.nome || '". Deixe o código vazio e guarde o antigo em apelidos.', 'codigo'); end if;
    end if;
    if v_x is not null and exists (select 1 from basalto.propostas where id = v_x and estado <> 'aceita') then perform basalto.recusa('O projeto só se liga a uma proposta aceita.', 'proposta'); end if;
    if v_x is not null and exists (select 1 from basalto.projetos where proposta_id = v_x) then perform basalto.recusa('Esta proposta já tem projeto.', 'proposta'); end if;
    if basalto.t(p, 'situacao') = 'paralisado' and basalto.t(p, 'situacao_motivo') is null then perform basalto.recusa('Diga por que o projeto está paralisado.', 'situacao_motivo'); end if;
    v := (basalto.f_projeto_salvar((p - 'codigo' - 'orgao') || jsonb_build_object('cliente_id', cli, 'estabelecimento_id', est, 'orgao_id', org, 'responsavel', basalto.carga_pessoa(basalto.t(p, 'responsavel'), 'responsavel'))) ->> 'id')::uuid; select * into prj from basalto.projetos where id = v;
    if v_t is not null then
      -- devolve o número que a função gastou e respeita o maior código já usado
      update basalto.contadores set ultimo = ultimo - 1 where empresa = e and nome = 'projeto-' || to_char(basalto.hoje(), 'YYYY') and ultimo > 0; perform basalto.contador_ate('projeto-' || substr(right(v_t, 8), 1, 4), right(v_t, 3)::integer);
    else
      v_t := emp.prefixo_projeto || to_char(v_d, 'YYYY') || '-';
      if to_char(v_d, 'YYYY') <> to_char(basalto.hoje(), 'YYYY') then update basalto.contadores set ultimo = ultimo - 1 where empresa = e and nome = 'projeto-' || to_char(basalto.hoje(), 'YYYY') and ultimo > 0; v_t := v_t || lpad(basalto.proximo(e, 'projeto-' || to_char(v_d, 'YYYY'))::text, 3, '0'); else v_t := prj.codigo; end if;
      av := av || jsonb_build_object('campo', 'codigo', 'mensagem', 'Sem código: vai receber um.');
    end if;
    update basalto.projetos set codigo = v_t, apelidos = (select coalesce(array_agg(upper(a)), '{}') from unnest(basalto.lista(p, 'apelidos')) a), proposta_id = v_x, situacao = basalto.t(p, 'situacao'), situacao_motivo = basalto.t(p, 'situacao_motivo'), criado_em = basalto.no_dia(v_d), prazo_inicia_em = basalto.d(p, 'inicio'), prazo_contratual = basalto.d(p, 'prazo_contratual'),
      encerrado_em = case when basalto.t(p, 'situacao') in ('concluido','cancelado') then basalto.no_dia(coalesce(basalto.d(p, 'encerrado_em'), basalto.hoje())) end where id = v returning * into prj;
    update basalto.projeto_situacoes set situacao = prj.situacao, motivo = prj.situacao_motivo where projeto_id = v;
    if v_x is not null then insert into basalto.condicoes_inicio (projeto_id, chave, nome, cumprida_em, como) select v, 'aceite', 'Proposta aceita', (aceita_em at time zone 'America/Sao_Paulo')::date, numero from basalto.propostas where id = v_x; end if;
    v_rota := 'projetos/' || prj.codigo;

  elsif l.tipo = 'processo' then
    select id into v from basalto.processos where orgao_id = org and protocolo = basalto.t(p, 'protocolo'); if v is not null then return jsonb_build_object('id', v, 'rota', 'processos/' || v, 'igual', 'Este protocolo já existe.', 'avisos', av); end if;
    if basalto.t(p, 'estado') <> 'preparacao' and (basalto.t(p, 'protocolo') is null or basalto.d(p, 'protocolado_em') is null) then perform basalto.recusa('Processo protocolado precisa do número e da data do protocolo.', case when basalto.t(p, 'protocolo') is null then 'protocolo' else 'protocolado_em' end); end if;
    v := (basalto.f_processo_salvar(p || jsonb_build_object('orgao_id', org)) ->> 'id')::uuid; v_rota := 'processos/' || v;
    update basalto.processos set protocolo = basalto.t(p, 'protocolo'), estado = basalto.t(p, 'estado'), protocolado_em = basalto.d(p, 'protocolado_em'), ultima_consulta = basalto.d(p, 'ultima_consulta'), responde_ate = basalto.d(p, 'responde_ate') where id = v;
  elsif l.tipo = 'parecer' then
    select * into pro from basalto.processos where id = basalto.carga_ref('processo', basalto.t(p, 'processo'), 'processo'); v_rota := 'processos/' || pro.id;
    select id into v from basalto.pareceres where processo_id = pro.id and numero = basalto.t(p, 'numero'); if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este parecer já existe no processo.', 'avisos', av); end if;
    if basalto.t(p, 'resultado') = 'exigencia' and coalesce(jsonb_array_length(p -> 'exigencias'), 0) = 0 then perform basalto.recusa('Separe os itens do parecer.', 'exigencias'); end if;
    insert into basalto.pareceres (processo_id, numero, resultado, emitido_em, protocolado_em, documento_ref, respondido_em) values (pro.id, basalto.t(p, 'numero'), basalto.t(p, 'resultado'), basalto.d(p, 'emitido_em'), pro.protocolado_em, basalto.t(p, 'documento_ref'), basalto.d(p, 'respondido_em')) returning id into v;
    select * into prj from basalto.projetos where id = pro.projeto_id;
    for z in select * from jsonb_array_elements(coalesce(p -> 'exigencias', '[]')) loop k := k + 1;
      if basalto.t(z, 'texto') is null then perform basalto.recusa('Item ' || k || ': falta o texto.', 'exigencias'); end if;
      insert into basalto.exigencias (parecer_id, item, ordem, texto, norma_texto, estado, resposta, responsavel) values (v, coalesce(basalto.t(z, 'item'), k::text), k, basalto.t(z, 'texto'), basalto.t(z, 'norma'), coalesce(basalto.t(z, 'estado'), 'aberta'), basalto.t(z, 'resposta'), prj.responsavel) returning id into v_x;
      if coalesce(basalto.t(z, 'estado'), 'aberta') in ('aberta','em_correcao') then
        update basalto.exigencias set atividade_id = (basalto.atividade_criar('Exigência ' || coalesce(basalto.t(z, 'item'), k::text) || ': ' || left(basalto.t(z, 'texto'), 180), jsonb_build_object('projeto_id', prj.id, 'responsavel', prj.responsavel, 'origem_tipo', 'exigencia', 'origem_id', v_x, 'prazo', pro.responde_ate))).id where id = v_x; end if;
    end loop;
    perform basalto.registrar('parecer.trazer', 'projeto', prj.codigo, 'Parecer ' || basalto.t(p, 'numero') || ' trazido' || case when k > 0 then ' com ' || k || ' itens' else '' end);

  elsif l.tipo = 'contrato' then
    select id into v from basalto.contratos where empresa = e and natureza = basalto.t(p, 'natureza') and basalto.mesmo_nome(nome, basalto.t(p, 'nome')); v_rota := 'financeiro/contratos'; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este contrato já existe.', 'avisos', av); end if;
    v := (basalto.f_contrato_salvar(p || jsonb_build_object('cliente_id', cli)) ->> 'id')::uuid;
  elsif l.tipo = 'lancamento' then
    v_d := coalesce(basalto.d(p, 'vence_em'), basalto.d(p, 'pago_em')); v_rota := 'financeiro/' || case when basalto.t(p, 'natureza') = 'receita' then 'receber' else 'pagar' end;
    if v_d is null then perform basalto.recusa('Informe o vencimento ou a data do pagamento.', 'vence_em'); end if; if basalto.d(p, 'pago_em') > basalto.hoje() then perform basalto.recusa('A data do pagamento não pode ser futura.', 'pago_em'); end if;
    select id into v from basalto.lancamentos where empresa = e and natureza = basalto.t(p, 'natureza') and valor = basalto.n(p, 'valor') and situacao not in ('cancelado','estornado') and vence_em = v_d and basalto.mesmo_nome(descricao, basalto.t(p, 'descricao')) limit 1;
    if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Já existe um lançamento com a mesma descrição, valor e data. Se forem dois, mude a descrição.', 'avisos', av); end if;
    v := (basalto.f_lancamento_salvar(p || jsonb_build_object('cliente_id', cli, 'vence_em', v_d)) ->> 'id')::uuid; update basalto.lancamentos set parcela = basalto.i(p, 'parcela') where id = v;
    if p ? 'pago_em' then update basalto.lancamentos set situacao = 'pago', pago_em = basalto.d(p, 'pago_em'), criado_em = basalto.no_dia(basalto.d(p, 'pago_em')) where id = v; end if;
  elsif l.tipo = 'documento' then
    select id into v from basalto.projeto_documentos where projeto_id = prj.id and revisao = coalesce(basalto.i(p, 'revisao'), 0) and nome_arquivo = basalto.t(p, 'nome_arquivo') limit 1; v_rota := 'projetos/' || prj.codigo || '/documentos'; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este arquivo já está no índice.', 'avisos', av); end if;
    v := (basalto.f_documento_salvar(p) ->> 'id')::uuid; v_t := basalto.t(p, 'estado');
    update basalto.projeto_documentos set nome_arquivo = basalto.t(p, 'nome_arquivo'), revisao = coalesce(basalto.i(p, 'revisao'), 0), estado = coalesce(v_t, estado), conferido_por = case when v_t in ('liberado','protocolado') then basalto.eu() end, conferido_em = case when v_t in ('liberado','protocolado') then now() end where id = v;
  elsif l.tipo = 'decisao' then
    select id into v from basalto.decisoes where projeto_id = prj.id and em = basalto.d(p, 'em') and basalto.mesmo_nome(titulo, basalto.t(p, 'titulo')) limit 1; v_rota := 'projetos/' || prj.codigo; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Esta decisão já está registrada.', 'avisos', av); end if;
    v := (basalto.f_decisao_registrar(p) ->> 'id')::uuid;
  elsif l.tipo = 'atividade' then
    select id, codigo into v, v_t from basalto.atividades where empresa = e and projeto_id is not distinct from prj.id and not arquivada and basalto.mesmo_nome(titulo, basalto.t(p, 'titulo')) limit 1; if v is not null then return jsonb_build_object('id', v, 'rota', 'atividades/' || v_t, 'igual', 'Já existe esta atividade no projeto.', 'avisos', av); end if;
    v_t := basalto.f_atividade_salvar(p || jsonb_build_object('responsavel', basalto.carga_pessoa(basalto.t(p, 'responsavel'), 'responsavel'))) ->> 'codigo'; v_rota := 'atividades/' || v_t;
    update basalto.atividades set concluida_em = case when estado = 'concluida' then basalto.no_dia(coalesce(basalto.d(p, 'concluida_em'), basalto.hoje())) end where codigo = v_t returning id into v;
  elsif l.tipo = 'agenda' then
    select id into v from basalto.agenda_itens where empresa = e and dia = basalto.d(p, 'dia') and basalto.mesmo_nome(titulo, basalto.t(p, 'titulo')) limit 1; v_rota := 'agenda'; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este compromisso já está na agenda.', 'avisos', av); end if;
    v := (basalto.f_agenda_salvar(p) ->> 'id')::uuid; update basalto.agenda_itens set relato = basalto.t(p, 'relato'), estado = case when dia < basalto.hoje() then 'realizada' else 'marcada' end where id = v;
  elsif l.tipo = 'hora' then
    v_reg := coalesce(basalto.carga_pessoa(basalto.t(p, 'pessoa'), 'pessoa'), basalto.eu()); v_rota := 'horas'; if basalto.d(p, 'dia') > basalto.hoje() then perform basalto.recusa('Hora trabalhada não pode ser no futuro.', 'dia'); end if;
    select id into v from basalto.horas where projeto_id = prj.id and registro = v_reg and dia = basalto.d(p, 'dia') and minutos = basalto.i(p, 'minutos') and nota is not distinct from basalto.t(p, 'nota') limit 1; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Esta hora já está lançada.', 'avisos', av); end if;
    insert into basalto.horas (empresa, projeto_id, registro, dia, minutos, tipo, nota) values (e, prj.id, v_reg, basalto.d(p, 'dia'), basalto.i(p, 'minutos'), basalto.t(p, 'tipo'), basalto.t(p, 'nota')) returning id into v;
  elsif l.tipo = 'ambiente' then
    select id into v from basalto.ambientes_tecnicos where projeto_id = prj.id and tipo = basalto.t(p, 'tipo') and basalto.mesmo_nome(nome, basalto.t(p, 'nome')) limit 1; v_rota := 'projetos/' || prj.codigo; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Este ambiente já existe.', 'avisos', av); end if;
    v := (basalto.f_ambiente_salvar(p) ->> 'id')::uuid;
  elsif l.tipo = 'versao' then
    select id into v from basalto.versoes where projeto_id = prj.id and numero = basalto.t(p, 'numero'); v_rota := 'projetos/' || prj.codigo; if v is not null then return jsonb_build_object('id', v, 'rota', v_rota, 'igual', 'Esta versão já existe.', 'avisos', av); end if;
    v := (basalto.f_versao_salvar(p - 'estado') ->> 'id')::uuid; v_t := coalesce(basalto.t(p, 'estado'), 'planejada');
    if v_t = 'publicada' then foreach v_rota in array array['aprovou','prova','plano_volta','publicada_em'] loop if basalto.t(p, v_rota) is null then perform basalto.recusa('Versão publicada precisa de quem aprovou, prova, plano de volta e data.', v_rota); end if; end loop; v_rota := 'projetos/' || prj.codigo; end if;
    update basalto.versoes set estado = v_t, plano_volta = basalto.t(p, 'plano_volta'), aprovada_em = case when v_t = 'publicada' then basalto.no_dia(basalto.d(p, 'publicada_em')) end, aprovacao = case when v_t = 'publicada' then jsonb_build_object('nome', basalto.t(p, 'aprovou'), 'como', 'carga', 'prova', basalto.t(p, 'prova')) end, publicada_em = case when v_t = 'publicada' then basalto.no_dia(basalto.d(p, 'publicada_em')) end, publicada_por = case when v_t = 'publicada' then basalto.eu() end where id = v;
  elsif l.tipo = 'chamado' then
    select id, codigo into v, v_t from basalto.chamados where projeto_id = prj.id and basalto.mesmo_nome(titulo, basalto.t(p, 'titulo')) limit 1; if v is not null then return jsonb_build_object('id', v, 'rota', 'chamados/' || v_t, 'igual', 'Este chamado já existe no projeto.', 'avisos', av); end if;
    r := basalto.f_chamado_salvar(p - 'estado'); v := (r ->> 'id')::uuid; v_rota := 'chamados/' || (r ->> 'codigo'); if coalesce(basalto.t(p, 'estado'), 'novo') <> 'novo' then perform basalto.f_chamado_salvar(jsonb_build_object('id', v, 'projeto', prj.codigo, 'estado', basalto.t(p, 'estado'), 'causa', basalto.t(p, 'causa'), 'solucao', basalto.t(p, 'solucao'))); end if;
    if p ? 'aberto_em' then update basalto.chamados set aberto_em = basalto.no_dia(basalto.d(p, 'aberto_em')), resolvido_em = case when resolvido_em is not null then basalto.no_dia(coalesce(basalto.d(p, 'resolvido_em'), basalto.hoje())) end where id = v; end if;
  end if;
  return jsonb_build_object('id', v, 'rota', v_rota, 'avisos', av);
end $$;

-- roda as linhas em ordem. No ensaio, desfaz tudo no fim e guarda só o resultado: o que passa no ensaio passa de verdade
create or replace function basalto.carga_rodar(c basalto.cargas, p_so uuid[], p_valer boolean) returns void language plpgsql security definer set search_path = '' as $$
declare l basalto.carga_linhas; r jsonb; res jsonb := '[]'; v_msg text; v_det text; v_con text;
begin
  perform set_config('basalto.carga', c.id::text, true), set_config('basalto.via', 'carga: ' || c.nome, true);
  begin
    for l in select x.* from basalto.carga_linhas x join basalto.carga_tipos t using (tipo) where x.carga_id = c.id and x.estado not in ('fora','trazida') and (not p_valer or x.id = any(p_so)) order by t.ordem, (coalesce(x.dados ->> 'codigo', x.dados ->> 'numero', '') = ''), x.n loop
      begin
        r := basalto.carga_trazer(l);
        update basalto.carga_linhas set alvo_id = r ->> 'id', rota = r ->> 'rota' where id = l.id;
        res := res || jsonb_build_object('l', l.id, 'estado', case when r ? 'igual' then 'igual' else 'pronta' end, 'id', r ->> 'id', 'rota', r ->> 'rota', 'avisos', case when r ? 'igual' then jsonb_build_array(jsonb_build_object('mensagem', r ->> 'igual')) else '[]' end || (r -> 'avisos'));
      exception
        when sqlstate 'BS001' then get stacked diagnostics v_msg = message_text, v_det = pg_exception_detail; res := res || jsonb_build_object('l', l.id, 'estado', 'pendente', 'avisos', jsonb_build_array(jsonb_strip_nulls(jsonb_build_object('campo', nullif(v_det, ''), 'mensagem', v_msg))));
        when check_violation or not_null_violation or unique_violation or foreign_key_violation or invalid_text_representation or invalid_datetime_format or datetime_field_overflow or numeric_value_out_of_range then
          get stacked diagnostics v_msg = message_text, v_con = constraint_name; res := res || jsonb_build_object('l', l.id, 'estado', 'pendente', 'avisos', jsonb_build_array(jsonb_build_object('mensagem', basalto.traduz_erro(v_con, v_msg))));
      end;
    end loop;
    if not p_valer then raise exception using errcode = 'BS999', message = 'ensaio'; end if;
  exception when sqlstate 'BS999' then null; end;
  -- no ensaio, "igual" aponta para o que já existe de verdade, ou para outra linha desta carga, que ainda não existe
  update basalto.carga_linhas x set avisos = z -> 'avisos', estado = case when p_valer and z ->> 'estado' = 'pronta' then 'trazida' else z ->> 'estado' end,
    alvo_id = case when p_valer then z ->> 'id' end, rota = case when p_valer then z ->> 'rota' end, trazida_em = case when p_valer and z ->> 'estado' = 'pronta' then now() end, trazida_por = case when p_valer and z ->> 'estado' = 'pronta' then basalto.eu() end
  from jsonb_array_elements(res) z where x.id = (z ->> 'l')::uuid;
  perform set_config('basalto.carga', '', true), set_config('basalto.via', '', true);
end $$;

create or replace function basalto.carga_resumo(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('total', count(*), 'novas', count(*) filter (where estado = 'nova'), 'prontas', count(*) filter (where estado = 'pronta'), 'iguais', count(*) filter (where estado = 'igual'), 'pendentes', count(*) filter (where estado = 'pendente'), 'fora', count(*) filter (where estado = 'fora'), 'trazidas', count(*) filter (where estado = 'trazida')) from basalto.carga_linhas where carga_id = p_id $$;
create or replace function basalto.f_cargas(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('cargas', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'origem', c.origem, 'estado', c.estado, 'via', c.via, 'por', basalto.nome_de(c.registro), 'criada_em', c.criada_em, 'conferida_em', c.conferida_em, 'resumo', basalto.carga_resumo(c.id)) order by c.estado = 'aberta' desc, c.criada_em desc) from basalto.cargas c where c.empresa = basalto.emp()), '[]')) $$;
create or replace function basalto.f_carga_modelo(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('tipos', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('tipo', t.tipo, 'nome', t.nome, 'plural', t.plural, 'dica', t.dica, 'campos', (select jsonb_agg(case
        when c ->> 'dominio' is not null then c - 'dominio' || jsonb_build_object('opcoes', (select jsonb_agg(chave order by ordem) from (select distinct on (chave) chave, ordem from basalto.dominios where tipo = c ->> 'dominio' and (empresa = basalto.emp() or tipo = 'categoria') order by chave, ordem) y))
        when c -> 'opcoes' = '["tipologias"]' then c || jsonb_build_object('opcoes', (select jsonb_agg(chave order by chave) from basalto.tipologias where empresa = basalto.emp())) else c end order by o) from jsonb_array_elements(t.campos) with ordinality z(c, o)))) order by t.ordem) from basalto.carga_tipos t where (t.empresa is null or t.empresa = basalto.emp()) and (basalto.t(p, 'tipo') is null or t.tipo = basalto.t(p, 'tipo'))),
    'orgaos', case when basalto.emp() = 'vitalis' then (select jsonb_agg(nome order by nome) from basalto.orgaos where ativo) end) $$;
create or replace function basalto.f_carga_abrir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas;
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome à carga.', 'nome'); end if;
  select * into c from basalto.cargas where empresa = basalto.emp() and estado = 'aberta' and basalto.mesmo_nome(nome, basalto.t(p, 'nome')); if found then return jsonb_build_object('id', c.id, 'ja_existia', true); end if;
  insert into basalto.cargas (empresa, nome, origem, registro, via) values (basalto.emp(), basalto.t(p, 'nome'), basalto.t(p, 'origem'), basalto.eu(), coalesce(basalto.nome_conector(), 'portal')) returning * into c;
  perform basalto.registrar('carga.abrir', 'carga', c.id::text, 'Carga aberta: ' || c.nome); return jsonb_build_object('id', c.id);
end $$;
create or replace function basalto.f_carga_enviar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas := basalto.carga_de(basalto.u(p, 'carga')); z jsonb; x basalto.carga_linhas; v_novas integer := 0; v_trocadas integer := 0; v_ja integer := 0; v_rec jsonb := '[]'; v_m text; k integer := 0;
begin
  if c.estado <> 'aberta' then perform basalto.recusa('Esta carga já foi encerrada. Abra outra.'); end if;
  if jsonb_typeof(p -> 'linhas') is distinct from 'array' or jsonb_array_length(p -> 'linhas') = 0 then perform basalto.recusa('Envie ao menos uma linha.', 'linhas'); end if;
  if jsonb_array_length(p -> 'linhas') > 100 then perform basalto.recusa('Envie até 100 linhas por vez.', 'linhas'); end if;
  if (select count(*) from basalto.carga_linhas where carga_id = c.id) + jsonb_array_length(p -> 'linhas') > 600 then perform basalto.recusa('Esta carga passa de 600 linhas. Abra outra para o restante.', 'linhas'); end if;
  for z in select * from jsonb_array_elements(p -> 'linhas') loop k := k + 1;
    v_m := case when jsonb_typeof(z) <> 'object' then 'A linha não é um objeto.' when not exists (select 1 from basalto.carga_tipos where tipo = z ->> 'tipo') then 'Tipo desconhecido: ' || coalesce(left(z ->> 'tipo', 40), 'vazio') || '.' || case when z ->> 'tipo' in ('colaborador','pessoa','equipe','folha','salario') then ' A equipe entra por convite, e cada pessoa preenche os dados dela.' else '' end
      when basalto.t(z, 'chave') is null then 'Falta a chave: como esta linha se chama na origem.' when length(basalto.t(z, 'chave')) > 200 then 'Chave longa demais.' when basalto.t(z, 'fonte') is null or length(basalto.t(z, 'fonte')) < 2 then 'Falta a fonte: de que arquivo ou página veio.' when jsonb_typeof(z -> 'dados') is distinct from 'object' then 'Os dados não vieram como objeto.' when length((z -> 'dados')::text) > 20000 then 'Dados grandes demais.' end;
    if v_m is not null then v_rec := v_rec || jsonb_build_object('linha', k, 'chave', left(z ->> 'chave', 80), 'motivo', v_m); continue; end if;
    select * into x from basalto.carga_linhas where carga_id = c.id and tipo = z ->> 'tipo' and chave = basalto.t(z, 'chave');
    if x.estado = 'trazida' then v_ja := v_ja + 1; continue; end if;
    if x.id is null then insert into basalto.carga_linhas (carga_id, tipo, chave, dados, fonte) values (c.id, z ->> 'tipo', basalto.t(z, 'chave'), z -> 'dados', left(basalto.t(z, 'fonte'), 500)); v_novas := v_novas + 1;
    else update basalto.carga_linhas set dados = z -> 'dados', fonte = left(basalto.t(z, 'fonte'), 500), estado = case when estado = 'fora' then 'fora' else 'nova' end, avisos = '[]' where id = x.id; v_trocadas := v_trocadas + 1; end if;
  end loop;
  return jsonb_build_object('novas', v_novas, 'trocadas', v_trocadas, 'ja_trazidas', v_ja, 'recusadas', v_rec, 'resumo', basalto.carga_resumo(c.id));
end $$;
create or replace function basalto.f_carga_conferir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas := basalto.carga_de(basalto.u(p, 'carga'));
begin
  if c.estado <> 'aberta' then perform basalto.recusa('Esta carga já foi encerrada.'); end if;
  perform basalto.carga_rodar(c, null, false); update basalto.cargas set conferida_em = now() where id = c.id;
  return jsonb_build_object('resumo', basalto.carga_resumo(c.id), 'pendentes', coalesce((select jsonb_agg(jsonb_build_object('tipo', y.tipo, 'chave', y.chave, 'avisos', y.avisos)) from (select * from basalto.carga_linhas where carga_id = c.id and estado = 'pendente' order by n limit 60) y), '[]'),
    'com_aviso', coalesce((select jsonb_agg(jsonb_build_object('tipo', y.tipo, 'chave', y.chave, 'estado', y.estado, 'avisos', y.avisos)) from (select * from basalto.carga_linhas where carga_id = c.id and estado in ('pronta','igual') and avisos <> '[]' order by n limit 60) y), '[]'));
end $$;
create or replace function basalto.f_carga(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas := basalto.carga_de(coalesce(basalto.u(p, 'id'), basalto.u(p, 'carga')));
begin
  return jsonb_build_object('carga', to_jsonb(c) || jsonb_build_object('por', basalto.nome_de(c.registro)), 'resumo', basalto.carga_resumo(c.id),
    'linhas', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', l.id, 'tipo', l.tipo, 'chave', l.chave, 'titulo', basalto.carga_titulo(l.dados), 'estado', l.estado, 'avisos', l.avisos, 'fonte', l.fonte, 'rota', l.rota, 'trazida_em', l.trazida_em, 'dados', case when basalto.ato_humano() then l.dados end)) order by t.ordem, l.n) from basalto.carga_linhas l join basalto.carga_tipos t using (tipo) where l.carga_id = c.id), '[]'));
end $$;
create or replace function basalto.f_carga_linha_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.carga_linhas; c basalto.cargas;
begin
  select * into l from basalto.carga_linhas where id = basalto.u(p, 'id') for update; c := basalto.carga_de(l.carga_id); if c.estado <> 'aberta' or l.estado = 'trazida' then perform basalto.recusa('Esta linha já foi trazida. Mude no próprio cadastro.'); end if;
  update basalto.carga_linhas set dados = coalesce(case when jsonb_typeof(p -> 'dados') = 'object' then p -> 'dados' end, dados), estado = case when basalto.b(p, 'fora') then 'fora' else 'nova' end, avisos = '[]' where id = l.id;
  if not basalto.b(p, 'fora') then perform basalto.carga_rodar(c, null, false); end if; return jsonb_build_object('estado', (select estado from basalto.carga_linhas where id = l.id));
end $$;
-- só uma pessoa confirma. Confere de novo na hora: o que não passa fica, com o motivo
create or replace function basalto.f_carga_trazer(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas := basalto.carga_de(basalto.u(p, 'carga')); v uuid[]; v_n integer; v_antes integer;
begin
  if c.estado <> 'aberta' then perform basalto.recusa('Esta carga já foi encerrada.'); end if;
  if not basalto.b(p, 'declaro') then perform basalto.recusa('Confirme que nada aqui veio de dentro de um órgão de vigilância sanitária.', 'declaro'); end if;     -- RN-01
  select array_agg(id) into v from basalto.carga_linhas where carga_id = c.id and estado in ('pronta','igual') and (jsonb_typeof(p -> 'linhas') is distinct from 'array' or id::text = any(basalto.lista(p, 'linhas')));
  if v is null then perform basalto.recusa('Nenhuma linha pronta. Confira a carga antes.'); end if; select count(*) into v_antes from basalto.carga_linhas where carga_id = c.id and estado = 'trazida';
  perform basalto.carga_rodar(c, v, true); select count(*) - v_antes into v_n from basalto.carga_linhas where carga_id = c.id and estado = 'trazida';
  perform basalto.registrar('carga.trazer', 'carga', c.id::text, v_n || case when v_n = 1 then ' registro trazido' else ' registros trazidos' end || ' de ' || c.nome || '. Declarado: nada veio de dentro de órgão de vigilância sanitária');
  return jsonb_build_object('trazidas', v_n, 'resumo', basalto.carga_resumo(c.id));
end $$;
create or replace function basalto.f_carga_encerrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.cargas := basalto.carga_de(basalto.u(p, 'carga')); v_tem boolean := exists (select 1 from basalto.carga_linhas where carga_id = c.id and estado = 'trazida');
begin
  update basalto.cargas set estado = case when v_tem then 'encerrada' else 'descartada' end, encerrada_em = now() where id = c.id and estado = 'aberta'; if not found then perform basalto.recusa('Esta carga já foi encerrada.'); end if;
  delete from basalto.carga_linhas where carga_id = c.id and estado not in ('trazida','igual');      -- o que não entrou não fica guardado aqui
  perform basalto.registrar('carga.encerrar', 'carga', c.id::text, 'Carga encerrada: ' || c.nome); return '{}';
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('conexoes','leitura','{socia,admin_tecnico,operacao,financeiro}'), ('conexao_autorizar','humano','{socia,admin_tecnico,operacao,financeiro}'), ('conexao_renovar','humano','{socia,admin_tecnico,operacao,financeiro}'), ('conexao_encerrar','humano','{socia,admin_tecnico,operacao,financeiro}'),
  ('cargas','leitura','{socia}'), ('carga','leitura','{socia}'), ('carga_modelo','leitura','{socia}'), ('carga_abrir','escrita','{socia}'), ('carga_enviar','escrita','{socia}'), ('carga_conferir','escrita','{socia}'),
  ('carga_linha_salvar','humano','{socia}'), ('carga_trazer','humano','{socia}'), ('carga_encerrar','humano','{socia}');
-- o alcance do assistente. O que não está aqui, ele não faz nem vê
update basalto.api_acoes set assistente = true where acao in (
  'sessao','inicio','caixa','projetos','projeto','atividades','atividade','clientes','cliente','buscar','comercial','oportunidade','proposta','processos','processo','financeiro','conhecimento','agenda','horas','entregas','chamados','mensagens',
  'atividade_salvar','atividade_mover','atividade_comentar','decisao_registrar','hora_lancar','processo_consultado','proposta_criar','proposta_salvar','mensagem_preparar','mensagem_salvar','exigencia_salvar','parecer_registrar','nota_preparar','documento_salvar','oportunidade_salvar',
  'cargas','carga','carga_modelo','carga_abrir','carga_enviar','carga_conferir');

alter function basalto.traduz_erro(text, text) rename to traduz_erro_cadastro;
create or replace function basalto.traduz_erro(p_regra text, p_msg text) returns text language sql immutable set search_path = '' as $$
  select case p_regra when 'estabelecimentos_tipologia_fkey' then 'Tipologia desconhecida.' when 'exigencias_parecer_id_item_key' then 'Dois itens do parecer têm o mesmo número.' when 'exigencias_estado_check' then 'Estado do item desconhecido.' when 'proposta_itens_tipo_check' then 'Tipo do item desconhecido: use servico, opcional ou abatimento.' when 'projetos_codigo_key' then 'Este código de projeto já existe.'
    when 'agenda_horas_ck' then 'O fim precisa ser depois do começo.' when 'horas_minutos_check' then 'Os minutos vão de 1 a 1440.' when 'contratos_dia_vencimento_check' then 'O dia do vencimento vai de 1 a 28.' when 'parecer_aprovado_tem_documento' then 'Parecer aprovado precisa do documento do órgão.' else basalto.traduz_erro_cadastro(p_regra, p_msg) end $$;
select basalto.fechar_tudo();
