-- ============================================================================
-- 0005 · PROJETOS: abertura, relógio, prazo, escopo, documentos, parceiros
-- ============================================================================
-- Do aceite ao projeto: código, condições, parcelas, documentos a pedir e
-- atividades, numa transação só (A-01 e B-01).
create or replace function basalto.projeto_abrir(p_proposta uuid) returns text language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas; o basalto.oportunidades; e basalto.empresas; pr basalto.projetos; est basalto.estabelecimentos; v_total numeric; v_ano text := to_char(basalto.hoje(), 'YYYY');
  x jsonb; k integer := 0; v_acum numeric := 0; v_val numeric; n integer; m basalto.modelos_atividade; v_pagar integer; v_fase text;
begin
  select * into q from basalto.propostas where id = p_proposta and empresa = basalto.emp() for update;
  if q.estado is distinct from 'aceita' then perform basalto.recusa('O projeto nasce de uma proposta aceita.'); end if;
  select codigo into pr.codigo from basalto.projetos where proposta_id = q.id;
  if pr.codigo is not null then return pr.codigo; end if;                                                                  -- clique repetido não abre dois
  select * into o from basalto.oportunidades where id = q.oportunidade_id; select * into e from basalto.empresas where chave = q.empresa;
  select * into est from basalto.estabelecimentos where id = o.estabelecimento_id;
  select chave into v_fase from basalto.dominios where empresa = q.empresa and tipo = 'fase' and ativo order by ordem limit 1;
  insert into basalto.projetos (empresa, codigo, nome, cliente_id, estabelecimento_id, orgao_id, proposta_id, tipologia, servicos, modalidade, fase, prazo_dias, prazo_tipo, escopo, responsavel, proximo_passo, proximo_em, proximo_dono, tap)
  values (q.empresa, e.prefixo_projeto || v_ano || '-' || lpad(basalto.proximo(q.empresa, 'projeto-' || v_ano)::text, 3, '0'), o.titulo, o.cliente_id, o.estabelecimento_id, o.orgao_id, q.id, o.tipologia, o.servicos,
    coalesce(o.modalidade, (select chave from basalto.dominios where empresa = q.empresa and tipo = 'modalidade' order by ordem limit 1)), v_fase, q.prazo_dias, q.prazo_tipo,
    (select string_agg((z ->> 'titulo') || ': ' || (z ->> 'texto'), E'\n') from jsonb_array_elements(coalesce(q.conteudo -> 'escopo', '[]')) z),
    coalesce(o.responsavel, basalto.eu()), 'Conferir as condições de início', basalto.soma_dias(basalto.hoje(), 2), coalesce(o.responsavel, basalto.eu()),
    jsonb_build_object('justificativa', o.titulo, 'objeto', q.conteudo ->> 'objeto', 'fora_do_escopo', q.conteudo -> 'nao_incluidos', 'impedimento', o.impedimento))
  returning * into pr;
  insert into basalto.projeto_situacoes (projeto_id, situacao, registro) values (pr.id, pr.situacao, basalto.eu());
  insert into basalto.condicoes_inicio (projeto_id, chave, nome, cumprida_em, como) values
    (pr.id, 'aceite', 'Proposta aceita', basalto.hoje(), q.numero), (pr.id, 'primeira_parcela', 'Primeira parcela paga', null, null),
    (pr.id, 'documentos', case when q.empresa = 'basalto' then 'Acessos e conteúdos do cliente recebidos' else 'Documentos obrigatórios recebidos' end, null, null);
  insert into basalto.projeto_requisitos (projeto_id, nome, obrigatorio)
    select pr.id, z ->> 'nome', coalesce((z ->> 'obrigatorio')::boolean, true) from basalto.tipologias t, jsonb_array_elements(t.documentos) z where t.chave = o.tipologia;
  -- parcelas
  v_total := basalto.proposta_total(q.id); n := jsonb_array_length(coalesce(q.condicoes -> 'parcelas', '[]')); v_pagar := coalesce((e.parametros ->> 'dias_para_pagar')::integer, 5);
  for x in select * from jsonb_array_elements(coalesce(q.condicoes -> 'parcelas', '[]')) loop k := k + 1;
    v_val := case when k = n then v_total - v_acum else round(v_total * (x ->> 'percentual')::numeric / 100, 2) end; v_acum := v_acum + v_val;
    if v_val > 0 then
      insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, cliente_id, parcela, valor, vence_em, gatilho, liberado_em, situacao)
      values (q.empresa, 'receita', 'projeto', pr.codigo || ' · ' || coalesce(x ->> 'nome', 'Parcela ' || k), pr.id, o.cliente_id, k, v_val,
        case when x ->> 'gatilho' = 'aceite' then basalto.hoje() + v_pagar when x ->> 'gatilho' = 'data' then nullif(x ->> 'data', '')::date end, x ->> 'gatilho',
        case when x ->> 'gatilho' in ('aceite','data') then now() end, case when x ->> 'gatilho' in ('aceite','data') then 'a_vencer' else 'previsto' end);
    end if;
  end loop;
  -- atividades do modelo (RF-014)
  for m in select * from basalto.modelos_atividade where empresa = q.empresa and (servico is null or servico = any(o.servicos)) order by servico nulls first, ordem loop
    perform basalto.atividade_criar(m.titulo, jsonb_build_object('projeto_id', pr.id, 'estado', case when m.servico is null then 'a_fazer' else 'backlog' end, 'responsavel', pr.responsavel,
      'estimativa_min', m.estimativa_min, 'prazo', case when m.dias is not null then basalto.soma_dias(basalto.hoje(), m.dias) end, 'origem_tipo', 'modelo', 'itens', to_jsonb(m.itens)));
  end loop;
  perform basalto.registrar('projeto.abrir', 'projeto', pr.codigo, 'Aberto a partir de ' || q.numero);
  perform basalto.gatilho_ocorreu(pr.id, 'aceite');
  return pr.codigo;
end $$;
create or replace function basalto.f_projeto_abrir(p jsonb) returns jsonb language sql security definer set search_path = '' as $$ select jsonb_build_object('projeto', basalto.projeto_abrir(basalto.u(p, 'proposta_id'))) $$;

-- o marco aconteceu: a parcela (e o repasse) que esperava por ele fica liberada
create or replace function basalto.gatilho_ocorreu(p_projeto uuid, p_gatilho text) returns integer language plpgsql security definer set search_path = '' as $$
declare n integer; v_pagar integer := coalesce((basalto.param('dias_para_pagar'))::text::integer, 5);
begin
  update basalto.lancamentos set liberado_em = now(), situacao = 'a_vencer', vence_em = coalesce(vence_em, basalto.hoje() + v_pagar)
  where projeto_id = p_projeto and gatilho = p_gatilho and situacao = 'previsto' and liberado_em is null;
  get diagnostics n = row_count;
  if n > 0 then perform basalto.registrar('parcela.liberar', 'projeto', (select codigo from basalto.projetos where id = p_projeto), n || case when n = 1 then ' valor liberado' else ' valores liberados' end || ' pelo marco: ' || p_gatilho); end if;
  return n;
end $$;

create or replace function basalto.f_projetos(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('projetos', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select pr.codigo, pr.id, pr.nome, pr.fase, pr.situacao, pr.situacao_desde, pr.situacao_motivo, pr.modalidade, pr.servicos, pr.tipologia, pr.proximo_passo, pr.proximo_em, pr.proximo_dono, pr.prazo_contratual, pr.prazo_inicia_em, pr.movido_em, pr.criado_em, pr.sigiloso,
      pr.responsavel, coalesce(c.nome_fantasia, c.razao_social) cliente, e.municipio, g.nome orgao,
      (select count(*) from basalto.atividades a where a.projeto_id = pr.id and not a.arquivada and a.estado <> 'concluida') abertas,
      (select count(*) from basalto.atividades a where a.projeto_id = pr.id and not a.arquivada) atividades,
      (select count(*) from basalto.projeto_requisitos r where r.projeto_id = pr.id and r.obrigatorio and r.estado in ('falta','ilegivel','vencido')) documentos_faltando,
      case when basalto.ve_dinheiro() then (select jsonb_build_object('total', coalesce(sum(valor), 0), 'pago', coalesce(sum(valor) filter (where l.situacao = 'pago'), 0), 'vencido', coalesce(sum(valor) filter (where l.situacao = 'a_vencer' and l.vence_em < basalto.hoje()), 0))
        from basalto.lancamentos l where l.projeto_id = pr.id and l.natureza = 'receita' and l.situacao not in ('cancelado','estornado')) end dinheiro
    from basalto.projetos pr left join basalto.clientes c on c.id = pr.cliente_id left join basalto.estabelecimentos e on e.id = pr.estabelecimento_id left join basalto.orgaos g on g.id = pr.orgao_id
    where pr.empresa = basalto.emp() order by pr.situacao in ('concluido','cancelado'), pr.codigo desc) x), '[]')) $$;

create or replace function basalto.f_projeto(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; v_din boolean := basalto.ve_dinheiro(); v_ops boolean := basalto.tem('socia','operacao'); r jsonb; c basalto.clientes;
begin
  select * into pr from basalto.projetos where empresa = basalto.emp() and (codigo = upper(basalto.t(p, 'codigo')) or upper(basalto.t(p, 'codigo')) = any(apelidos));
  if not found then perform basalto.recusa('Projeto não encontrado neste ambiente.'); end if;
  select * into c from basalto.clientes where id = pr.cliente_id;
  r := jsonb_build_object('projeto', to_jsonb(pr) || jsonb_build_object('responsavel_nome', basalto.nome_de(pr.responsavel)),
    'cliente', case when c.id is not null then jsonb_build_object('id', c.id, 'nome', coalesce(c.nome_fantasia, c.razao_social), 'razao_social', c.razao_social, 'documento', c.documento, 'canal', c.canal_preferido, 'situacao', c.situacao) end,
    'contatos', coalesce((select jsonb_agg(to_jsonb(x) order by x.decide desc, x.nome) from basalto.contatos x where x.cliente_id = c.id), '[]'),
    'estabelecimento', (select to_jsonb(e) from basalto.estabelecimentos e where e.id = pr.estabelecimento_id),
    'orgao', (select to_jsonb(g) from basalto.orgaos g where g.id = pr.orgao_id),
    'tipologia', (select nome from basalto.tipologias where chave = pr.tipologia),
    'condicoes', coalesce((select jsonb_agg(to_jsonb(x) order by array_position(array['aceite','primeira_parcela','documentos'], x.chave)) from basalto.condicoes_inicio x where x.projeto_id = pr.id), '[]'),
    'relogio', coalesce((select jsonb_object_agg(situacao, dias) from (select s.situacao, round(sum(extract(epoch from coalesce(s.ate, case when pr.encerrado_em is null then now() else pr.encerrado_em end) - s.desde)) / 86400.0, 1) dias from basalto.projeto_situacoes s where s.projeto_id = pr.id group by s.situacao) z), '{}'),
    'atividades', coalesce((select jsonb_agg(basalto.cartao(a) order by a.ordem) from basalto.atividades a where a.projeto_id = pr.id and not a.arquivada), '[]'),
    'requisitos', coalesce((select jsonb_agg(to_jsonb(x) order by x.obrigatorio desc, x.nome) from basalto.projeto_requisitos x where x.projeto_id = pr.id), '[]'),
    'decisoes', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('quem', basalto.nome_de(x.registro)) order by x.em desc, x.criado_em desc) from basalto.decisoes x where x.projeto_id = pr.id), '[]'),
    'pranchas', coalesce((select jsonb_agg(to_jsonb(x) order by x.folha) from basalto.pranchas x where x.projeto_id = pr.id), '[]'),
    'parceiros', coalesce((select jsonb_agg(to_jsonb(x) - case when v_din then '{}'::text[] else array['base_acordada','percentual','valor_total'] end || jsonb_build_object('nome', k.nome, 'especialidade', k.especialidade, 'situacao', basalto.situacao_parceria(x)) order by x.convidado_em)
      from basalto.projeto_parceiros x join basalto.parceiros k on k.id = x.parceiro_id where x.projeto_id = pr.id), '[]'),
    'comunicacoes', coalesce((select jsonb_agg(to_jsonb(x)) from (select m.id, m.canal, m.direcao, m.assunto, m.corpo, m.estado, m.para, m.ocorreu_em, m.autor_tipo, basalto.nome_de(m.registro) quem from basalto.comunicacoes m where m.projeto_id = pr.id order by m.ocorreu_em desc limit 60) x), '[]'),
    'agenda', coalesce((select jsonb_agg(to_jsonb(x) order by x.dia desc) from basalto.agenda_itens x where x.projeto_id = pr.id), '[]'),
    'horas', coalesce((select jsonb_agg(to_jsonb(x)) from (select h.id, h.dia, h.minutos, h.tipo, h.nota, basalto.nome_de(h.registro) quem, a.codigo atividade from basalto.horas h left join basalto.atividades a on a.id = h.atividade_id where h.projeto_id = pr.id order by h.dia desc, h.criado_em desc limit 200) x), '[]'),
    'aditivos', coalesce((select jsonb_agg(to_jsonb(x) - case when v_din then '{}'::text[] else array['valor'] end order by x.numero) from basalto.aditivos x where x.projeto_id = pr.id), '[]'),
    'trilha', coalesce((select jsonb_agg(to_jsonb(x)) from (select t.em, t.ator, t.via, t.acao, t.resumo from basalto.trilha t where t.objeto = 'projeto' and t.objeto_id = pr.codigo and (v_din or t.acao not like 'parcela.%') order by t.id desc limit 80) x), '[]'));
  if v_ops then
    r := r || jsonb_build_object(
      'documentos', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('conferido_por_nome', basalto.nome_de(x.conferido_por)) order by x.pasta, x.titulo, x.revisao desc) from basalto.projeto_documentos x where x.projeto_id = pr.id), '[]'),
      'conferencias', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'momento', x.momento, 'processo_id', x.processo_id, 'versao_id', x.versao_id, 'criado_em', x.criado_em, 'concluida_em', x.concluida_em, 'placar', basalto.conferencia_placar(x.id)) order by x.criado_em desc) from basalto.conferencias x where x.projeto_id = pr.id), '[]'),
      'processos', coalesce((select jsonb_agg(basalto.processo_resumo(x) order by x.criado_em desc) from basalto.processos x where x.projeto_id = pr.id), '[]'),
      'ciclos', coalesce((select jsonb_agg(basalto.ciclo_resumo(x) order by x.numero desc) from basalto.ciclos x where x.projeto_id = pr.id), '[]'),
      'versoes', coalesce((select jsonb_agg(basalto.versao_resumo(x) order by string_to_array(x.numero, '.')::int[] desc) from basalto.versoes x where x.projeto_id = pr.id), '[]'),
      'ambientes', coalesce((select jsonb_agg(to_jsonb(x) order by x.tipo desc, x.nome) from basalto.ambientes_tecnicos x where x.projeto_id = pr.id), '[]'),
      'componentes', coalesce((select jsonb_agg(to_jsonb(x) order by x.nome) from basalto.componentes x where x.projeto_id = pr.id), '[]'),
      'chamados', coalesce((select jsonb_agg(to_jsonb(x) order by x.numero desc) from basalto.chamados x where x.projeto_id = pr.id), '[]'));
  end if;
  if v_din then r := r || jsonb_build_object('proposta', (select jsonb_build_object('numero', numero, 'revisao', revisao, 'aceita_em', aceita_em, 'total', basalto.proposta_total(id)) from basalto.propostas where id = pr.proposta_id),
      'lancamentos', coalesce((select jsonb_agg(to_jsonb(l) order by l.natureza desc, l.parcela nulls last, l.criado_em) from basalto.lancamentos l where l.projeto_id = pr.id), '[]'), 'resultado', basalto.resultado_projeto(pr.id)); end if;
  return r;
end $$;

create or replace function basalto.f_projeto_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; v_antes jsonb; e basalto.empresas; v_ano text := to_char(basalto.hoje(), 'YYYY'); x text; o basalto.orgaos;
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome ao projeto.', 'nome'); end if;
  if basalto.t(p, 'modalidade') is null then perform basalto.recusa('Escolha a modalidade.', 'modalidade'); end if;
  perform basalto.valida('modalidade', basalto.t(p, 'modalidade'), 'modalidade'); perform basalto.cliente_no_ambiente(basalto.u(p, 'cliente_id')); perform basalto.membro_no_ambiente(basalto.i(p, 'responsavel'));
  foreach x in array basalto.lista(p, 'servicos') loop perform basalto.valida('servico', x, 'servicos'); end loop;
  select * into o from basalto.orgaos where id = basalto.u(p, 'orgao_id');
  if basalto.t(p, 'projeto') is null then
    -- projeto sem proposta: interno, subcontrato ou o que já existia antes do sistema
    if o.impedimento and basalto.t(p, 'modalidade') <> 'interno' then perform basalto.recusa('Este órgão tem impedimento. O projeto só nasce de uma oportunidade liberada por escrito.', 'orgao_id'); end if;
    select * into e from basalto.empresas where chave = basalto.emp();
    insert into basalto.projetos (empresa, codigo, nome, cliente_id, estabelecimento_id, orgao_id, tipologia, servicos, modalidade, codigo_externo, fase, sigiloso, pasta_url, escopo, responsavel, proximo_passo, proximo_em, proximo_dono)
    values (e.chave, e.prefixo_projeto || v_ano || '-' || lpad(basalto.proximo(e.chave, 'projeto-' || v_ano)::text, 3, '0'), basalto.t(p, 'nome'), basalto.u(p, 'cliente_id'), basalto.u(p, 'estabelecimento_id'), basalto.u(p, 'orgao_id'), basalto.t(p, 'tipologia'),
      basalto.lista(p, 'servicos'), basalto.t(p, 'modalidade'), basalto.t(p, 'codigo_externo'), coalesce(basalto.t(p, 'fase'), (select chave from basalto.dominios where empresa = e.chave and tipo = 'fase' order by ordem limit 1)),
      basalto.b(p, 'sigiloso'), basalto.t(p, 'pasta_url'), basalto.t(p, 'escopo'), coalesce(basalto.i(p, 'responsavel'), basalto.eu()), basalto.t(p, 'proximo_passo'), basalto.d(p, 'proximo_em'), coalesce(basalto.i(p, 'responsavel'), basalto.eu())) returning * into pr;
    insert into basalto.projeto_situacoes (projeto_id, situacao, registro) values (pr.id, pr.situacao, basalto.eu());
    perform basalto.registrar('projeto.criar', 'projeto', pr.codigo, pr.nome);
  else
    pr := basalto.projeto_de(p); v_antes := to_jsonb(pr);
    if pr.escopo_congelado_em is not null and basalto.t(p, 'escopo') is distinct from pr.escopo then perform basalto.recusa('O escopo está congelado. Mudança vira aditivo.', 'escopo'); end if;
    if o.impedimento and basalto.u(p, 'orgao_id') is distinct from pr.orgao_id then perform basalto.recusa('Este órgão tem impedimento.', 'orgao_id'); end if;
    update basalto.projetos set nome = basalto.t(p, 'nome'), cliente_id = coalesce(basalto.u(p, 'cliente_id'), cliente_id), estabelecimento_id = basalto.u(p, 'estabelecimento_id'), orgao_id = basalto.u(p, 'orgao_id'),
      tipologia = basalto.t(p, 'tipologia'), servicos = basalto.lista(p, 'servicos'), modalidade = basalto.t(p, 'modalidade'), codigo_externo = basalto.t(p, 'codigo_externo'), sigiloso = basalto.b(p, 'sigiloso'), pasta_url = basalto.t(p, 'pasta_url'),
      escopo = basalto.t(p, 'escopo'), responsavel = coalesce(basalto.i(p, 'responsavel'), responsavel), movido_em = now() where id = pr.id returning * into pr;
    perform basalto.registrar('projeto.salvar', 'projeto', pr.codigo, 'Dados do projeto atualizados', v_antes, to_jsonb(pr));
  end if;
  return jsonb_build_object('codigo', pr.codigo, 'id', pr.id);
end $$;

create or replace function basalto.f_projeto_fase(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v text := basalto.t(p, 'fase');
begin
  perform basalto.valida('fase', v, 'fase');
  if v = pr.fase then return '{}'; end if;
  update basalto.projetos set fase = v, movido_em = now() where id = pr.id;
  perform basalto.registrar('projeto.fase', 'projeto', pr.codigo, basalto.nome_dominio(pr.empresa, 'fase', pr.fase) || ' → ' || basalto.nome_dominio(pr.empresa, 'fase', v));
  return '{}';
end $$;

create or replace function basalto.projeto_situar(pr basalto.projetos, p_sit text, p_motivo text) returns void language plpgsql security definer set search_path = '' as $$
declare v_parado integer; v_prazo date := pr.prazo_contratual;
begin
  if p_sit = pr.situacao then return; end if;
  -- paralisado congela o prazo; ao retomar, o prazo anda o que ficou parado (RF-055)
  if pr.situacao = 'paralisado' and v_prazo is not null then
    v_parado := basalto.dias_entre(basalto.hoje() - (now()::date - pr.situacao_desde::date), basalto.hoje(), pr.prazo_tipo);
    v_prazo := basalto.soma_dias(v_prazo, v_parado, pr.prazo_tipo);
  end if;
  update basalto.projeto_situacoes set ate = now() where projeto_id = pr.id and ate is null;
  insert into basalto.projeto_situacoes (projeto_id, situacao, motivo, registro) values (pr.id, p_sit, p_motivo, basalto.eu());
  update basalto.projetos set situacao = p_sit, situacao_desde = now(), situacao_motivo = p_motivo, prazo_contratual = v_prazo, movido_em = now(), encerrado_em = case when p_sit in ('concluido','cancelado') then now() end where id = pr.id;
  perform basalto.registrar('projeto.situacao', 'projeto', pr.codigo, 'Agora: ' || replace(p_sit, '_', ' ') || coalesce('. ' || p_motivo, '') || case when v_prazo is distinct from pr.prazo_contratual then '. Novo prazo: ' || basalto.fmt_d(v_prazo) else '' end);
end $$;
create or replace function basalto.f_projeto_situacao(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v text := basalto.t(p, 'situacao');
begin
  if v = 'paralisado' and basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga por que o projeto para.', 'motivo'); end if;
  if v in ('concluido','cancelado') then perform basalto.recusa('Use Encerrar projeto.'); end if;
  if v not in ('em_andamento','aguarda_cliente','aguarda_orgao','aguarda_terceiro','aguarda_parceiro','paralisado') then perform basalto.recusa('Situação desconhecida.', 'situacao'); end if;
  perform basalto.projeto_situar(pr, v, basalto.t(p, 'motivo')); return '{}';
end $$;

-- Encerrar: sem pendência de dinheiro, ou com a exceção escrita (7.2)
create or replace function basalto.f_projeto_encerrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_aberto numeric; v_sit text := case when basalto.b(p, 'cancelar') then 'cancelado' else 'concluido' end;
begin
  if pr.situacao in ('concluido','cancelado') then perform basalto.recusa('Este projeto já foi encerrado.'); end if;
  select coalesce(sum(valor), 0) into v_aberto from basalto.lancamentos where projeto_id = pr.id and natureza = 'receita' and situacao in ('previsto','a_vencer');
  if v_aberto > 0 and basalto.t(p, 'excecao') is null then perform basalto.recusa('Ainda há ' || basalto.fmt_rs(v_aberto) || ' a receber. Receba, cancele ou escreva a exceção.', 'excecao'); end if;
  if v_sit = 'cancelado' and basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo do cancelamento.', 'motivo'); end if;
  update basalto.projetos set licoes = jsonb_strip_nulls(jsonb_build_object('atrasou', basalto.t(p, 'atrasou'), 'pediram', basalto.t(p, 'pediram'), 'cobrar_diferente', basalto.t(p, 'cobrar_diferente'), 'excecao', basalto.t(p, 'excecao'))),
    proximo_passo = null, proximo_em = null, fase = case when v_sit = 'concluido' then (select chave from basalto.dominios where empresa = pr.empresa and tipo = 'fase' order by ordem desc limit 1) else fase end where id = pr.id;
  perform basalto.projeto_situar(pr, v_sit, coalesce(basalto.t(p, 'motivo'), basalto.t(p, 'excecao')));
  if v_sit = 'cancelado' then update basalto.lancamentos set situacao = 'cancelado' where projeto_id = pr.id and situacao = 'previsto'; end if;
  return '{}';
end $$;

create or replace function basalto.f_projeto_proximo(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p);
begin
  if basalto.t(p, 'proximo_passo') is null then perform basalto.recusa('Escreva o próximo passo.', 'proximo_passo'); end if;
  perform basalto.membro_no_ambiente(basalto.i(p, 'proximo_dono'));
  update basalto.projetos set proximo_passo = basalto.t(p, 'proximo_passo'), proximo_em = basalto.d(p, 'proximo_em'), proximo_dono = coalesce(basalto.i(p, 'proximo_dono'), proximo_dono, basalto.eu()), movido_em = now() where id = pr.id;
  perform basalto.registrar('projeto.proximo', 'projeto', pr.codigo, 'Próximo passo: ' || basalto.t(p, 'proximo_passo') || coalesce(' até ' || basalto.fmt_d(basalto.d(p, 'proximo_em')), ''));
  return '{}';
end $$;

-- ---------- condições de início: quando as três fecham, o prazo passa a contar ----------
create or replace function basalto.conferir_inicio(p_projeto uuid) returns boolean language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; v_mun text; v_fim date; a basalto.automacoes;
begin
  select * into pr from basalto.projetos where id = p_projeto for update;
  if pr.prazo_inicia_em is not null or pr.prazo_dias is null or not exists (select 1 from basalto.condicoes_inicio where projeto_id = pr.id)
    or exists (select 1 from basalto.condicoes_inicio where projeto_id = pr.id and cumprida_em is null) then return false; end if;
  select municipio into v_mun from basalto.estabelecimentos where id = pr.estabelecimento_id;
  v_fim := basalto.soma_dias(basalto.hoje(), pr.prazo_dias, pr.prazo_tipo, v_mun);
  update basalto.projetos set prazo_inicia_em = basalto.hoje(), prazo_contratual = v_fim, movido_em = now(),
    proximo_passo = case when proximo_passo = 'Conferir as condições de início' then 'Mostrar a primeira entrega ao cliente' else proximo_passo end,
    proximo_em = case when proximo_passo = 'Conferir as condições de início' then basalto.soma_dias(basalto.hoje(), greatest(pr.prazo_dias / 2, 1), pr.prazo_tipo, v_mun) else proximo_em end where id = pr.id;
  perform basalto.registrar('projeto.inicio', 'projeto', pr.codigo, 'O prazo começou hoje. Entrega até ' || basalto.fmt_d(v_fim));
  a := basalto.automacao_pode('inicio_avisa_cliente', pr.id::text, jsonb_build_object('projeto', pr.codigo));
  if a.chave is not null then
    perform basalto.mensagem_preparar('inicio_prazo', jsonb_build_object('codigo', pr.codigo, 'data', basalto.fmt_d(basalto.hoje()), 'prazo', pr.prazo_dias || case pr.prazo_tipo when 'uteis' then ' dias úteis' else ' dias corridos' end, 'entrega', basalto.fmt_d(v_fim)),
      jsonb_build_object('cliente_id', pr.cliente_id, 'projeto_id', pr.id, 'papel_contato', 'andamento'), a.chave);
  end if;
  return true;
end $$;
create or replace function basalto.f_condicao_cumprir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v text := basalto.t(p, 'chave');
begin
  if basalto.t(p, 'como') is null then perform basalto.recusa('Diga como a condição foi cumprida.', 'como'); end if;
  update basalto.condicoes_inicio set cumprida_em = basalto.hoje(), como = basalto.t(p, 'como') where projeto_id = pr.id and chave = v and cumprida_em is null;
  if not found then perform basalto.recusa('Condição não encontrada ou já cumprida.'); end if;
  perform basalto.registrar('projeto.condicao', 'projeto', pr.codigo, (select nome from basalto.condicoes_inicio where projeto_id = pr.id and chave = v) || ': ' || basalto.t(p, 'como'));
  return jsonb_build_object('comecou', basalto.conferir_inicio(pr.id));
end $$;

create or replace function basalto.f_requisito_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_id uuid := basalto.u(p, 'id'); v text := basalto.t(p, 'estado'); v_nome text;
begin
  if v_id is null then
    if basalto.t(p, 'nome') is null then perform basalto.recusa('Diga qual documento falta.', 'nome'); end if;
    insert into basalto.projeto_requisitos (projeto_id, nome, obrigatorio) values (pr.id, basalto.t(p, 'nome'), basalto.b(p, 'obrigatorio', true)) returning id into v_id;
    perform basalto.registrar('requisito.criar', 'projeto', pr.codigo, 'Pedido: ' || basalto.t(p, 'nome'));
  else
    update basalto.projeto_requisitos set estado = coalesce(v, estado), nome = coalesce(basalto.t(p, 'nome'), nome), valido_ate = coalesce(basalto.d(p, 'valido_ate'), valido_ate), observacao = coalesce(basalto.t(p, 'observacao'), observacao),
      recebido_em = case when v in ('recebido','aceito') then coalesce(recebido_em, basalto.hoje()) when v = 'falta' then null else recebido_em end where id = v_id and projeto_id = pr.id returning nome into v_nome;
    if not found then perform basalto.recusa('Documento não encontrado neste projeto.'); end if;
    perform basalto.registrar('requisito.estado', 'projeto', pr.codigo, v_nome || ': ' || coalesce(v, 'atualizado'));
  end if;
  perform basalto.toca_projeto(pr.id);
  if exists (select 1 from basalto.projeto_requisitos where projeto_id = pr.id and obrigatorio) and not exists (select 1 from basalto.projeto_requisitos where projeto_id = pr.id and obrigatorio and estado not in ('aceito','dispensado')) then
    update basalto.condicoes_inicio set cumprida_em = basalto.hoje(), como = 'Todos os documentos obrigatórios aceitos' where projeto_id = pr.id and chave = 'documentos' and cumprida_em is null;
    perform basalto.conferir_inicio(pr.id);
  end if;
  return jsonb_build_object('id', v_id);
end $$;

-- ---------- escopo, decisões, aditivos ----------
create or replace function basalto.f_escopo_congelar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p);
begin
  if pr.escopo is null then perform basalto.recusa('Escreva o escopo antes de congelar.', 'escopo'); end if;
  update basalto.projetos set escopo_congelado_em = case when basalto.b(p, 'descongelar') then null else now() end where id = pr.id;
  perform basalto.registrar('projeto.escopo', 'projeto', pr.codigo, case when basalto.b(p, 'descongelar') then 'Escopo reaberto' else 'Escopo congelado: pedido novo vira aditivo' end); return '{}';
end $$;
create or replace function basalto.f_decisao_registrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_id uuid;
begin
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('O que foi decidido?', 'titulo'); end if;
  if basalto.t(p, 'decidiu') is null then perform basalto.recusa('Quem decidiu?', 'decidiu'); end if;
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Por quê?', 'motivo'); end if;
  insert into basalto.decisoes (projeto_id, em, titulo, decidiu, motivo, norma, descartado, tipo, registro) values (pr.id, coalesce(basalto.d(p, 'em'), basalto.hoje()), basalto.t(p, 'titulo'), basalto.t(p, 'decidiu'), basalto.t(p, 'motivo'), basalto.t(p, 'norma'), basalto.t(p, 'descartado'),
    coalesce(basalto.t(p, 'tipo'), 'decisao'), basalto.eu()) returning id into v_id;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('decisao.registrar', 'projeto', pr.codigo, 'Decisão: ' || basalto.t(p, 'titulo')); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_aditivo_criar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); n integer;
begin
  if basalto.t(p, 'pedido') is null then perform basalto.recusa('Descreva o que foi pedido a mais.', 'pedido'); end if;
  select coalesce(max(numero), 0) + 1 into n from basalto.aditivos where projeto_id = pr.id;
  insert into basalto.aditivos (projeto_id, numero, pedido, motivo, valor, prazo_dias, registro) values (pr.id, n, basalto.t(p, 'pedido'), basalto.t(p, 'motivo'), coalesce(basalto.n(p, 'valor'), 0), coalesce(basalto.i(p, 'prazo_dias'), 0), basalto.eu());
  perform basalto.registrar('aditivo.criar', 'projeto', pr.codigo, 'Aditivo ' || n || ': ' || basalto.t(p, 'pedido')); return jsonb_build_object('numero', n);
end $$;
create or replace function basalto.f_aditivo_decidir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.aditivos; pr basalto.projetos; v text := basalto.t(p, 'estado');
begin
  select x.* into a from basalto.aditivos x join basalto.projetos y on y.id = x.projeto_id where x.id = basalto.u(p, 'id') and y.empresa = basalto.emp() for update of x;
  if a.estado is distinct from 'proposto' then perform basalto.recusa('Aditivo não encontrado ou já decidido.'); end if;
  if v = 'aceito' and basalto.t(p, 'prova') is null then perform basalto.recusa('Informe a prova do aceite do cliente.', 'prova'); end if;
  update basalto.aditivos set estado = v, prova = basalto.t(p, 'prova'), decidido_em = now() where id = a.id;
  select * into pr from basalto.projetos where id = a.projeto_id for update;
  if v = 'aceito' then
    update basalto.projetos set prazo_dias = coalesce(prazo_dias, 0) + a.prazo_dias, prazo_contratual = basalto.soma_dias(prazo_contratual, a.prazo_dias, prazo_tipo), escopo = coalesce(escopo, '') || E'\nAditivo ' || a.numero || ': ' || a.pedido, movido_em = now() where id = pr.id;
    if a.valor > 0 then
      insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, cliente_id, aditivo_id, valor, vence_em, gatilho, liberado_em, situacao)
      values (pr.empresa, 'receita', 'aditivo', pr.codigo || ' · Aditivo ' || a.numero, pr.id, pr.cliente_id, a.id, a.valor, basalto.hoje() + coalesce((basalto.param('dias_para_pagar'))::text::integer, 5), 'aceite', now(), 'a_vencer');
    end if;
  end if;
  perform basalto.registrar('aditivo.decidir', 'projeto', pr.codigo, 'Aditivo ' || a.numero || ' ' || v); return '{}';
end $$;

-- ---------- termo de abertura (Anexo C) ----------
create or replace function basalto.f_tap_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p);
begin update basalto.projetos set tap = tap || coalesce(p -> 'tap', '{}'), movido_em = now() where id = pr.id; perform basalto.registrar('projeto.tap', 'projeto', pr.codigo, 'Termo de abertura atualizado'); return '{}'; end $$;

-- ---------- pranchas e documentos ----------
create or replace function basalto.f_prancha_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p);
begin
  if basalto.b(p, 'remover') then delete from basalto.pranchas where id = basalto.u(p, 'id') and projeto_id = pr.id; perform basalto.registrar('prancha.remover', 'projeto', pr.codigo, basalto.t(p, 'folha')); return '{}'; end if;
  if basalto.t(p, 'folha') is null then perform basalto.recusa('Informe a folha, por exemplo A01.', 'folha'); end if;
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('Informe o título da prancha.', 'titulo'); end if;
  if basalto.u(p, 'id') is null then
    insert into basalto.pranchas (projeto_id, folha, titulo, escala, formato, estado) values (pr.id, upper(basalto.t(p, 'folha')), basalto.t(p, 'titulo'), basalto.t(p, 'escala'), basalto.t(p, 'formato'), coalesce(basalto.t(p, 'estado'), 'planejada'));
  else
    update basalto.pranchas set folha = upper(basalto.t(p, 'folha')), titulo = basalto.t(p, 'titulo'), escala = basalto.t(p, 'escala'), formato = basalto.t(p, 'formato'), revisao = coalesce(basalto.i(p, 'revisao'), revisao), estado = coalesce(basalto.t(p, 'estado'), estado) where id = basalto.u(p, 'id') and projeto_id = pr.id;
  end if;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('prancha.salvar', 'projeto', pr.codigo, upper(basalto.t(p, 'folha')) || ' ' || basalto.t(p, 'titulo')); return '{}';
end $$;

-- nome sem espaço nem acento, começando pelo código (Anexo F.2)
create or replace function basalto.nome_limpo(p text) returns text language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(upper(translate(p, 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ', 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN')), '[^A-Z0-9]+', '-', 'g'), '-') $$;
create or replace function basalto.nome_documento(p_codigo text, p_tipo text, p_titulo text, p_folha text, p_rev integer) returns text language sql stable set search_path = '' as $$
  select p_codigo || '_' || case when p_tipo = 'prancha' then 'ARQ_' || coalesce(upper(p_folha), 'A00') || '_' || basalto.nome_limpo(p_titulo) when p_tipo = 'recebido' then 'REC_' || to_char(basalto.hoje(), 'YYYY-MM-DD') || '_' || lower(basalto.nome_limpo(p_titulo))
    else basalto.nome_limpo(p_tipo) || case when basalto.nome_limpo(p_titulo) <> basalto.nome_limpo(p_tipo) then '_' || basalto.nome_limpo(p_titulo) else '' end end || case when p_tipo <> 'recebido' then '_REV' || lpad(p_rev::text, 2, '0') else '' end $$;

create or replace function basalto.f_documento_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); d basalto.projeto_documentos; v_pasta text; v_tipo text := coalesce(basalto.t(p, 'tipo'), 'documento'); v_vis text;
begin
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('Dê um título ao documento.', 'titulo'); end if;
  if pr.modalidade = 'subcontrato' and v_tipo <> 'recebido' then perform basalto.recusa('Projeto de subcontrato: o arquivo fica no ambiente do contratante. Aqui entra só a gestão.'); end if;                                   -- RN-09
  v_pasta := coalesce(basalto.t(p, 'pasta'), case v_tipo when 'recebido' then '02_Recebidos' when 'prancha' then '03_Desenvolvimento' when 'proposta' then '00_Proposta' else '03_Desenvolvimento' end);
  perform basalto.valida('pasta', v_pasta, 'pasta');
  v_vis := case when v_pasta = '00_Proposta' then 'interno' else coalesce(basalto.t(p, 'visibilidade'), 'interno') end;                                                                                                        -- RF-074
  insert into basalto.projeto_documentos (projeto_id, pasta, tipo, titulo, folha, nome_arquivo, estado, visibilidade, url, criado_por)
  values (pr.id, v_pasta, v_tipo, basalto.t(p, 'titulo'), upper(basalto.t(p, 'folha')), basalto.nome_documento(pr.codigo, v_tipo, basalto.t(p, 'titulo'), basalto.t(p, 'folha'), 0), case when v_tipo = 'recebido' then 'recebido' else 'trabalho' end, v_vis, basalto.t(p, 'url'), basalto.eu()) returning * into d;
  if basalto.u(p, 'requisito_id') is not null then update basalto.projeto_requisitos set estado = 'recebido', recebido_em = basalto.hoje() where id = basalto.u(p, 'requisito_id') and projeto_id = pr.id and estado not in ('aceito','dispensado'); end if;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('documento.indexar', 'projeto', pr.codigo, d.nome_arquivo); return jsonb_build_object('id', d.id, 'nome_arquivo', d.nome_arquivo);
end $$;
create or replace function basalto.f_documento_revisar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); d basalto.projeto_documentos; n basalto.projeto_documentos;
begin
  select * into d from basalto.projeto_documentos where id = basalto.u(p, 'id') and projeto_id = pr.id for update;
  if not found then perform basalto.recusa('Documento não encontrado.'); end if;
  if d.estado = 'substituido' then perform basalto.recusa('Esta revisão já foi substituída.'); end if;
  insert into basalto.projeto_documentos (projeto_id, pasta, tipo, titulo, folha, nome_arquivo, revisao, estado, visibilidade, url, substitui_id, criado_por)
  values (pr.id, d.pasta, d.tipo, d.titulo, d.folha, basalto.nome_documento(pr.codigo, d.tipo, d.titulo, d.folha, d.revisao + 1), d.revisao + 1, 'trabalho', d.visibilidade, basalto.t(p, 'url'), d.id, basalto.eu()) returning * into n;
  update basalto.projeto_documentos set estado = 'substituido' where id = d.id;
  if d.folha is not null then update basalto.pranchas set revisao = n.revisao, estado = 'desenho' where projeto_id = pr.id and folha = d.folha; end if;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('documento.revisar', 'projeto', pr.codigo, n.nome_arquivo); return jsonb_build_object('id', n.id, 'nome_arquivo', n.nome_arquivo);
end $$;
create or replace function basalto.f_documento_estado(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); d basalto.projeto_documentos; v text := basalto.t(p, 'estado');
begin
  select * into d from basalto.projeto_documentos where id = basalto.u(p, 'id') and projeto_id = pr.id for update;
  if not found or d.estado = 'substituido' then perform basalto.recusa('Documento não encontrado ou substituído.'); end if;
  if v not in ('trabalho','conferencia') then perform basalto.recusa('Liberar é um ato próprio, com conferência.'); end if;
  update basalto.projeto_documentos set estado = v, url = coalesce(basalto.t(p, 'url'), url), conferido_por = null, conferido_em = null where id = d.id;
  perform basalto.registrar('documento.estado', 'projeto', pr.codigo, d.nome_arquivo || ': ' || v); return '{}';
end $$;
-- Ato humano: liberar exige conferência com nome e data (RN-32)
create or replace function basalto.f_documento_liberar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); d basalto.projeto_documentos; v_vis text;
begin
  select * into d from basalto.projeto_documentos where id = basalto.u(p, 'id') and projeto_id = pr.id for update;
  if not found or d.estado = 'substituido' then perform basalto.recusa('Documento não encontrado ou substituído.'); end if;
  v_vis := coalesce(basalto.t(p, 'visibilidade'), d.visibilidade);
  if d.pasta = '00_Proposta' and v_vis <> 'interno' then perform basalto.recusa('Documento da pasta da proposta é sempre interno.'); end if;
  update basalto.projeto_documentos set estado = 'liberado', visibilidade = v_vis, conferido_por = basalto.eu(), conferido_em = now(), pasta = case when v_vis = 'cliente' then '04_Entregas' else pasta end where id = d.id;
  if d.folha is not null then update basalto.pranchas set estado = 'pronta' where projeto_id = pr.id and folha = d.folha; end if;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('documento.liberar', 'projeto', pr.codigo, d.nome_arquivo || ' liberado para ' || v_vis); return '{}';
end $$;

-- ============================================================================
-- Parceiros: só começa com o aceite, e só o aceite gera conta a pagar (RN-51)
-- ============================================================================
create or replace function basalto.situacao_parceria(x basalto.projeto_parceiros) returns text language sql stable set search_path = '' as $$
  select case when x.encerrado_em is not null then 'encerrada' when x.entregue_em is not null then 'entregue' when x.aceito_em is not null then 'em_andamento' else 'convidado' end $$;
create or replace function basalto.f_parceiros(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('parceiros', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select k.*, (select count(*) from basalto.projeto_parceiros z where z.parceiro_id = k.id and z.aceito_em is not null and z.entregue_em is null and z.encerrado_em is null) em_andamento,
      (select coalesce(sum(l.valor), 0) from basalto.lancamentos l join basalto.projeto_parceiros z on z.id = l.projeto_parceiro_id where z.parceiro_id = k.id and l.situacao = 'a_vencer') liberado,
      (select coalesce(sum(l.valor), 0) from basalto.lancamentos l join basalto.projeto_parceiros z on z.id = l.projeto_parceiro_id where z.parceiro_id = k.id and l.situacao = 'pago') pago,
      coalesce((select jsonb_agg(to_jsonb(z) || jsonb_build_object('projeto', pr.codigo, 'projeto_nome', pr.nome, 'situacao', basalto.situacao_parceria(z)) order by z.convidado_em desc) from basalto.projeto_parceiros z join basalto.projetos pr on pr.id = z.projeto_id where z.parceiro_id = k.id), '[]') trabalhos,
      (select jsonb_build_object('registro', q.registro, 'vence_em', q.vence_em) from basalto.papeis q where q.parceiro_id = k.id and q.revogado_em is null limit 1) acesso
    from basalto.parceiros k where k.empresa = basalto.emp() order by not k.ativo, k.nome) x), '[]')) $$;
create or replace function basalto.f_parceiro_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id');
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Informe o nome.', 'nome'); end if;
  if basalto.t(p, 'especialidade') is null then perform basalto.recusa('Informe a especialidade.', 'especialidade'); end if;
  if v_id is null then insert into basalto.parceiros (empresa, nome, especialidade) values (basalto.emp(), basalto.t(p, 'nome'), basalto.t(p, 'especialidade')) returning id into v_id; end if;
  update basalto.parceiros set nome = basalto.t(p, 'nome'), especialidade = basalto.t(p, 'especialidade'), registro_profissional = basalto.t(p, 'registro_profissional'), tipo_fiscal = basalto.t(p, 'tipo_fiscal'), email = basalto.t(p, 'email'), telefone = basalto.t(p, 'telefone'),
    acordo_ref = basalto.t(p, 'acordo_ref'), sigilo_assinado_em = basalto.d(p, 'sigilo_assinado_em'), observacao = basalto.t(p, 'observacao'), ativo = basalto.b(p, 'ativo', true) where id = v_id and empresa = basalto.emp();
  if not found then perform basalto.recusa('Parceiro não encontrado neste ambiente.'); end if;
  if not basalto.b(p, 'ativo', true) then                                                                                 -- RN-16: encerrar a parceria tira o acesso no mesmo dia
    update basalto.papeis set revogado_em = now() where parceiro_id = v_id and revogado_em is null; end if;
  perform basalto.registrar('parceiro.salvar', 'parceiro', v_id::text, basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_parceria_convidar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); k basalto.parceiros; v numeric := basalto.n(p, 'valor_total'); v_id uuid; v_regra text := coalesce(basalto.t(p, 'regra'), 'fechado');
begin
  select * into k from basalto.parceiros where id = basalto.u(p, 'parceiro_id') and empresa = pr.empresa and ativo;
  if not found then perform basalto.recusa('Escolha um parceiro ativo.', 'parceiro_id'); end if;
  if k.sigilo_assinado_em is null then perform basalto.recusa('Registre o termo de sigilo deste parceiro antes de convidar.', 'parceiro_id'); end if;
  if basalto.t(p, 'escopo') is null then perform basalto.recusa('Descreva o escopo.', 'escopo'); end if;
  if pr.proposta_id is null and pr.modalidade <> 'interno' then perform basalto.recusa('O parceiro só é acionado depois do trabalho fechado.'); end if;                                    -- regra comercial da Vitalis
  if v_regra = 'percentual' and v is null then v := round(basalto.n(p, 'base_acordada') * basalto.n(p, 'percentual') / 100, 2); end if;
  if v is null or v <= 0 then perform basalto.recusa('Combine o valor total antes de convidar.', 'valor_total'); end if;
  insert into basalto.projeto_parceiros (projeto_id, parceiro_id, escopo, regra, base_acordada, percentual, valor_total, gatilho, prazo, entregas)
  values (pr.id, k.id, basalto.t(p, 'escopo'), v_regra, basalto.n(p, 'base_acordada'), basalto.n(p, 'percentual') / 100, v, coalesce(basalto.t(p, 'gatilho'), 'recebimento_cliente'), basalto.d(p, 'prazo'), basalto.t(p, 'entregas')) returning id into v_id;
  perform basalto.registrar('parceria.convidar', 'projeto', pr.codigo, k.nome || ': ' || basalto.t(p, 'escopo')); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.parceria_aceitar(x basalto.projeto_parceiros, p_como text) returns void language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; k basalto.parceiros; l record; n integer; i integer := 0; v_ac numeric := 0; v numeric; v_tot numeric;
begin
  if x.aceito_em is not null then perform basalto.recusa('Este convite já foi aceito.'); end if;
  if x.encerrado_em is not null then perform basalto.recusa('Este convite foi encerrado.'); end if;
  select * into pr from basalto.projetos where id = x.projeto_id; select * into k from basalto.parceiros where id = x.parceiro_id;
  update basalto.projeto_parceiros set aceito_em = now(), aceite_como = p_como where id = x.id;
  select count(*), coalesce(sum(valor), 0) into n, v_tot from basalto.lancamentos where projeto_id = pr.id and natureza = 'receita' and parcela is not null and situacao not in ('cancelado','estornado');
  if x.gatilho = 'recebimento_cliente' and n > 0 then
    -- o repasse acompanha as parcelas do cliente, na mesma proporção (RF-124)
    for l in select * from basalto.lancamentos where projeto_id = pr.id and natureza = 'receita' and parcela is not null and situacao not in ('cancelado','estornado') order by parcela loop i := i + 1;
      v := case when i = n then x.valor_total - v_ac else round(x.valor_total * l.valor / v_tot, 2) end; v_ac := v_ac + v;
      if v > 0 then insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, projeto_parceiro_id, parcela, valor, gatilho, liberado_em, situacao, vence_em)
        values (pr.empresa, 'despesa', 'parceiro', pr.codigo || ' · Repasse ' || k.nome || ' ' || i || '/' || n, pr.id, x.id, l.parcela, v, x.gatilho, case when l.situacao = 'pago' then now() end, case when l.situacao = 'pago' then 'a_vencer' else 'previsto' end, case when l.situacao = 'pago' then basalto.hoje() + 5 end); end if;
    end loop;
  else
    insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, projeto_parceiro_id, valor, gatilho, vence_em, situacao, liberado_em)
    values (pr.empresa, 'despesa', 'parceiro', pr.codigo || ' · Repasse ' || k.nome, pr.id, x.id, x.valor_total, x.gatilho, case when x.gatilho = 'data' then x.prazo end, case when x.gatilho = 'data' then 'a_vencer' else 'previsto' end, case when x.gatilho = 'data' then now() end);
  end if;
  perform basalto.atividade_criar(x.escopo, jsonb_build_object('projeto_id', pr.id, 'projeto_parceiro_id', x.id, 'prazo', x.prazo, 'esperando', 'parceiro', 'esperando_quem', k.nome, 'estado', 'em_andamento', 'descricao', x.entregas));
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('parceria.aceite', 'projeto', pr.codigo, k.nome || ' aceitou o combinado');
end $$;
create or replace function basalto.parceria_entregar(x basalto.projeto_parceiros, p_nota text) returns void language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; v_nome text := (select nome from basalto.parceiros where id = x.parceiro_id); a basalto.automacoes;
begin
  if x.aceito_em is null then perform basalto.recusa('O trabalho só começa com o aceite.'); end if;
  if x.entregue_em is not null then perform basalto.recusa('A entrega já foi registrada.'); end if;
  select * into pr from basalto.projetos where id = x.projeto_id;
  update basalto.projeto_parceiros set entregue_em = now() where id = x.id;
  update basalto.atividades set estado = 'em_revisao', esperando = null, esperando_quem = null, esperando_desde = null, atualizado_em = now() where projeto_parceiro_id = x.id and estado <> 'concluida';
  update basalto.lancamentos set liberado_em = now(), situacao = 'a_vencer', vence_em = basalto.hoje() + 5 where projeto_parceiro_id = x.id and gatilho = 'entrega' and situacao = 'previsto';
  a := basalto.automacao_pode('entrega_parceiro_confere', x.id::text);
  if a.chave is not null then perform basalto.atividade_criar('Conferir a entrega de ' || v_nome, jsonb_build_object('projeto_id', pr.id, 'responsavel', pr.responsavel, 'prazo', basalto.soma_dias(basalto.hoje(), 2), 'origem_tipo', 'automacao', 'origem_id', x.id, 'descricao', p_nota,
    'itens', coalesce((select jsonb_agg(texto order by ordem) from basalto.checklist_itens where empresa = pr.empresa and momento = 'desenho' and estado = 'ativo' and tipologia is null), '[]'))); end if;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('parceria.entrega', 'projeto', pr.codigo, v_nome || ' entregou: ' || x.escopo);
end $$;
create or replace function basalto.f_parceria_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.projeto_parceiros; v text := basalto.t(p, 'ato');
begin
  select z.* into x from basalto.projeto_parceiros z join basalto.projetos pr on pr.id = z.projeto_id where z.id = basalto.u(p, 'id') and pr.empresa = basalto.emp() for update of z;
  if not found then perform basalto.recusa('Parceria não encontrada neste ambiente.'); end if;
  if v = 'aceite' then
    if basalto.t(p, 'como') is null then perform basalto.recusa('Diga por onde veio o aceite.', 'como'); end if;
    perform basalto.parceria_aceitar(x, basalto.t(p, 'como'));
  elsif v = 'entrega' then perform basalto.parceria_entregar(x, basalto.t(p, 'nota'));
  elsif v = 'encerrar' then
    update basalto.projeto_parceiros set encerrado_em = now() where id = x.id; update basalto.lancamentos set situacao = 'cancelado' where projeto_parceiro_id = x.id and situacao = 'previsto';
    perform basalto.registrar('parceria.encerrar', 'projeto', (select codigo from basalto.projetos where id = x.projeto_id), 'Parceria encerrada: ' || x.escopo);
  else perform basalto.recusa('Ato desconhecido.'); end if;
  return '{}';
end $$;

-- ---------- área do parceiro externo: só o que é dele, só campo listado (RN-14) ----------
create or replace function basalto.meu_parceiro() returns uuid language sql stable security definer set search_path = '' as $$
  select parceiro_id from basalto.papeis where registro = basalto.eu() and empresa = basalto.emp() and papel = 'parceiro' and revogado_em is null and vence_em >= basalto.hoje() $$;
create or replace function basalto.f_meus_trabalhos(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('parceiro', (select jsonb_build_object('nome', nome, 'especialidade', especialidade) from basalto.parceiros where id = basalto.meu_parceiro()),
    'trabalhos', coalesce((select jsonb_agg(to_jsonb(x)) from (select z.id, pr.codigo projeto, pr.nome projeto_nome, z.escopo, z.entregas, z.prazo, z.regra, z.base_acordada, z.percentual, z.valor_total, z.gatilho, z.aceito_em, z.entregue_em, basalto.situacao_parceria(z) situacao,
        case when z.aceito_em is not null then coalesce((select jsonb_agg(jsonb_build_object('titulo', d.titulo, 'nome_arquivo', d.nome_arquivo, 'pasta', d.pasta, 'url', d.url, 'revisao', d.revisao, 'estado', d.estado) order by d.pasta, d.titulo) from basalto.projeto_documentos d
          where d.projeto_id = pr.id and d.visibilidade = 'parceiro' and d.pasta in ('01_Arquivos_Base','02_Recebidos','03_Desenvolvimento') and d.estado <> 'substituido'), '[]') else '[]' end documentos,
        case when z.aceito_em is not null then coalesce((select jsonb_agg(jsonb_build_object('folha', f.folha, 'titulo', f.titulo, 'escala', f.escala, 'formato', f.formato, 'revisao', f.revisao, 'estado', f.estado) order by f.folha) from basalto.pranchas f where f.projeto_id = pr.id), '[]') else '[]' end pranchas,
        coalesce((select jsonb_agg(jsonb_build_object('codigo', a.codigo, 'titulo', a.titulo, 'estado', a.estado, 'prazo', a.prazo, 'itens', (select jsonb_agg(jsonb_build_object('texto', i.texto, 'feito', i.feito) order by i.ordem) from basalto.atividade_itens i where i.atividade_id = a.id)) order by a.criado_em) from basalto.atividades a where a.projeto_parceiro_id = z.id and not a.arquivada), '[]') atividades,
        coalesce((select jsonb_agg(jsonb_build_object('parcela', l.parcela, 'valor', l.valor, 'situacao', l.situacao, 'vence_em', l.vence_em, 'pago_em', l.pago_em) order by l.parcela) from basalto.lancamentos l where l.projeto_parceiro_id = z.id and l.situacao <> 'cancelado'), '[]') extrato
      from basalto.projeto_parceiros z join basalto.projetos pr on pr.id = z.projeto_id where z.parceiro_id = basalto.meu_parceiro() and z.encerrado_em is null and pr.empresa = basalto.emp() order by z.entregue_em is not null, z.convidado_em desc) x), '[]')) $$;
create or replace function basalto.f_meu_trabalho_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.projeto_parceiros;
begin
  select * into x from basalto.projeto_parceiros where id = basalto.u(p, 'id') and parceiro_id = basalto.meu_parceiro() for update;
  if not found then perform basalto.recusa('Trabalho não encontrado.'); end if;
  if basalto.t(p, 'ato') = 'aceite' then perform basalto.parceria_aceitar(x, 'Aceito na área do parceiro'); elsif basalto.t(p, 'ato') = 'entrega' then perform basalto.parceria_entregar(x, basalto.t(p, 'nota')); else perform basalto.recusa('Ato desconhecido.'); end if;
  return '{}';
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('projetos','leitura','{socia,operacao,financeiro}'), ('projeto','leitura','{socia,operacao,financeiro}'), ('projeto_abrir','humano','{socia}'), ('projeto_salvar','escrita','{socia,operacao}'), ('projeto_fase','escrita','{socia,operacao}'),
  ('projeto_situacao','escrita','{socia,operacao}'), ('projeto_encerrar','humano','{socia}'), ('projeto_proximo','escrita','{socia,operacao}'), ('condicao_cumprir','escrita','{socia,operacao}'), ('requisito_salvar','escrita','{socia,operacao}'),
  ('escopo_congelar','humano','{socia}'), ('decisao_registrar','escrita','{socia,operacao}'), ('aditivo_criar','escrita','{socia}'), ('aditivo_decidir','humano','{socia}'), ('tap_salvar','escrita','{socia,operacao}'),
  ('prancha_salvar','escrita','{socia,operacao}'), ('documento_salvar','escrita','{socia,operacao}'), ('documento_revisar','escrita','{socia,operacao}'), ('documento_estado','escrita','{socia,operacao}'), ('documento_liberar','humano','{socia}'),
  ('parceiros','leitura','{socia,financeiro}'), ('parceiro_salvar','escrita','{socia}'), ('parceria_convidar','humano','{socia}'), ('parceria_mover','humano','{socia}'),
  ('meus_trabalhos','leitura','{parceiro}'), ('meu_trabalho_mover','humano','{parceiro}');
