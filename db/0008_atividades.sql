-- ============================================================================
-- 0008 · ATIVIDADES, AGENDA E HORAS
-- ============================================================================
create or replace function basalto.cartao(a basalto.atividades) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', a.id, 'codigo', a.codigo, 'titulo', a.titulo, 'estado', a.estado, 'ordem', a.ordem, 'responsavel', a.responsavel, 'responsavel_nome', basalto.nome_de(a.responsavel), 'prazo', a.prazo, 'estimativa_min', a.estimativa_min, 'urgente', a.urgente,
    'esperando', a.esperando, 'esperando_quem', a.esperando_quem, 'esperando_desde', a.esperando_desde, 'origem_tipo', a.origem_tipo, 'ciclo_id', a.ciclo_id, 'concluida_em', a.concluida_em, 'criado_em', a.criado_em,
    'projeto', (select codigo from basalto.projetos where id = a.projeto_id), 'projeto_nome', (select nome from basalto.projetos where id = a.projeto_id),
    'itens', (select count(*) from basalto.atividade_itens i where i.atividade_id = a.id), 'itens_feitos', (select count(*) from basalto.atividade_itens i where i.atividade_id = a.id and i.feito),
    'comentarios', (select count(*) from basalto.comentarios c where c.atividade_id = a.id)) $$;
create or replace function basalto.f_atividades(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('atividades', coalesce((select jsonb_agg(basalto.cartao(a) order by a.ordem) from basalto.atividades a where a.empresa = basalto.emp() and not a.arquivada and (a.estado <> 'concluida' or a.concluida_em > now() - interval '30 days')), '[]')) $$;
create or replace function basalto.atividade_de(p jsonb) returns basalto.atividades language plpgsql security definer set search_path = '' as $$
declare r basalto.atividades;
begin
  select * into r from basalto.atividades where empresa = basalto.emp() and (id = basalto.u(p, 'id') or codigo = upper(basalto.t(p, 'codigo'))) for update;
  if not found then perform basalto.recusa('Atividade não encontrada neste ambiente.'); end if; return r;
end $$;
create or replace function basalto.f_atividade(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades := basalto.atividade_de(p);
begin
  return jsonb_build_object('atividade', basalto.cartao(a) || jsonb_build_object('descricao', a.descricao, 'criado_por', basalto.nome_de(a.criado_por), 'origem_id', a.origem_id),
    'itens', coalesce((select jsonb_agg(to_jsonb(i) order by i.ordem) from basalto.atividade_itens i where i.atividade_id = a.id), '[]'),
    'comentarios', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'texto', c.texto, 'criado_em', c.criado_em, 'autor', basalto.nome_de(c.registro), 'via', c.via) order by c.id) from basalto.comentarios c where c.atividade_id = a.id), '[]'),
    'minutos', (select coalesce(sum(minutos), 0) from basalto.horas where atividade_id = a.id),
    'origem', case a.origem_tipo when 'exigencia' then (select jsonb_build_object('texto', 'Exigência ' || e.item || ' do parecer ' || pa.numero, 'processo', pa.processo_id) from basalto.exigencias e join basalto.pareceres pa on pa.id = e.parecer_id where e.id = a.origem_id)
      when 'chamado' then (select jsonb_build_object('texto', 'Chamado ' || codigo) from basalto.chamados where id = a.origem_id) when 'conferencia' then (select jsonb_build_object('texto', 'Conferência: ' || texto, 'conferencia', conferencia_id) from basalto.conferencia_respostas where id = a.origem_id)
      when 'modelo' then jsonb_build_object('texto', 'Criada na abertura do projeto') when 'automacao' then jsonb_build_object('texto', 'Criada por automação') end,
    'trilha', coalesce((select jsonb_agg(to_jsonb(x)) from (select t.em, t.ator, t.acao, t.resumo from basalto.trilha t where t.objeto = 'atividade' and t.objeto_id = a.codigo order by t.id desc limit 40) x), '[]'));
end $$;
create or replace function basalto.f_atividade_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades; pr basalto.projetos; v_dados jsonb := p; v_c uuid := basalto.u(p, 'ciclo_id');
begin
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('Escreva o que precisa ser feito.', 'titulo'); end if;
  perform basalto.membro_no_ambiente(basalto.i(p, 'responsavel'));
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); end if;
  if v_c is not null and not exists (select 1 from basalto.ciclos where id = v_c and projeto_id = pr.id) then v_c := null; end if;
  if basalto.t(p, 'codigo') is null then
    a := basalto.atividade_criar(basalto.t(p, 'titulo'), v_dados - 'origem_tipo' - 'origem_id' - 'projeto_parceiro_id' || jsonb_build_object('projeto_id', pr.id, 'ciclo_id', v_c, 'responsavel', coalesce(basalto.i(p, 'responsavel'), basalto.eu())));
    perform basalto.registrar('atividade.criar', 'atividade', a.codigo, a.titulo);
  else
    a := basalto.atividade_de(p);
    update basalto.atividades set titulo = basalto.t(p, 'titulo'), descricao = basalto.t(p, 'descricao'), projeto_id = coalesce(pr.id, case when p ? 'projeto' then null else projeto_id end), responsavel = basalto.i(p, 'responsavel'), prazo = basalto.d(p, 'prazo'),
      estimativa_min = basalto.i(p, 'estimativa_min'), urgente = basalto.b(p, 'urgente'), ciclo_id = v_c, esperando = basalto.t(p, 'esperando'), esperando_quem = case when basalto.t(p, 'esperando') is not null then basalto.t(p, 'esperando_quem') end,
      esperando_desde = case when basalto.t(p, 'esperando') is null then null when esperando is distinct from basalto.t(p, 'esperando') then basalto.hoje() else coalesce(esperando_desde, basalto.hoje()) end, atualizado_em = now() where id = a.id;
    perform basalto.registrar('atividade.salvar', 'atividade', a.codigo, basalto.t(p, 'titulo'));
  end if;
  perform basalto.toca_projeto(coalesce(pr.id, a.projeto_id)); return jsonb_build_object('codigo', a.codigo);
end $$;
create or replace function basalto.f_atividade_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades := basalto.atividade_de(p); v text := coalesce(basalto.t(p, 'estado'), a.estado); o double precision; v_ant double precision; v_dep double precision;
begin
  -- soltar entre dois cartões: a ordem é a média dos vizinhos
  select ordem into v_ant from basalto.atividades where codigo = basalto.t(p, 'depois_de') and empresa = a.empresa; select ordem into v_dep from basalto.atividades where codigo = basalto.t(p, 'antes_de') and empresa = a.empresa;
  o := case when v_ant is not null and v_dep is not null then (v_ant + v_dep) / 2 when v_ant is not null then v_ant + 1 when v_dep is not null then v_dep - 1 when v <> a.estado then extract(epoch from clock_timestamp()) else a.ordem end;
  update basalto.atividades set estado = v, ordem = o, concluida_em = case when v = 'concluida' then coalesce(concluida_em, now()) end, esperando = case when v = 'concluida' then null else esperando end, atualizado_em = now() where id = a.id;
  if v <> a.estado then perform basalto.registrar('atividade.mover', 'atividade', a.codigo, replace(a.estado, '_', ' ') || ' → ' || replace(v, '_', ' '));
    if v = 'concluida' and a.projeto_id is not null then perform basalto.registrar('atividade.concluir', 'projeto', (select codigo from basalto.projetos where id = a.projeto_id), a.codigo || ' concluída: ' || a.titulo); end if; end if;
  perform basalto.toca_projeto(a.projeto_id); return '{}';
end $$;
create or replace function basalto.f_atividade_item(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades := basalto.atividade_de(p);
begin
  if basalto.b(p, 'remover') then delete from basalto.atividade_itens where id = basalto.u(p, 'item_id') and atividade_id = a.id;
  elsif basalto.u(p, 'item_id') is null then
    if basalto.t(p, 'texto') is null then perform basalto.recusa('Escreva o item.', 'texto'); end if;
    insert into basalto.atividade_itens (atividade_id, ordem, texto) values (a.id, (select coalesce(max(ordem), 0) + 1 from basalto.atividade_itens where atividade_id = a.id), basalto.t(p, 'texto'));
  else update basalto.atividade_itens set feito = basalto.b(p, 'feito', feito), texto = coalesce(basalto.t(p, 'texto'), texto) where id = basalto.u(p, 'item_id') and atividade_id = a.id; end if;
  update basalto.atividades set atualizado_em = now() where id = a.id; perform basalto.toca_projeto(a.projeto_id); return '{}';
end $$;
create or replace function basalto.f_atividade_comentar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades := basalto.atividade_de(p);
begin
  if basalto.t(p, 'texto') is null then perform basalto.recusa('Escreva o comentário.', 'texto'); end if;
  insert into basalto.comentarios (atividade_id, registro, via, texto) values (a.id, basalto.eu(), coalesce(basalto.conector_atual(), 'portal'), basalto.t(p, 'texto')); perform basalto.toca_projeto(a.projeto_id); return '{}';
end $$;
create or replace function basalto.f_atividade_arquivar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.atividades := basalto.atividade_de(p);
begin update basalto.atividades set arquivada = basalto.b(p, 'arquivar', true), atualizado_em = now() where id = a.id; perform basalto.registrar('atividade.arquivar', 'atividade', a.codigo, a.titulo); return '{}'; end $$;

-- captura rápida (RF-005): "Enviar memorial #2027-001 ! ; revisar texto ; gerar PDF"
create or replace function basalto.f_captura(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v text := basalto.t(p, 'texto'); partes text[]; v_cod text; pr basalto.projetos; a basalto.atividades; v_urg boolean; v_tit text;
begin
  if v is null then perform basalto.recusa('Escreva o que precisa ser feito.', 'texto'); end if;
  partes := regexp_split_to_array(v, '\s*;\s*'); v_tit := partes[1];
  v_cod := upper(substring(v_tit from '#([A-Za-z]?[0-9]{4}-[0-9]{3})')); v_urg := v_tit ~ '(^|\s)!+(\s|$)';
  v_tit := btrim(regexp_replace(regexp_replace(regexp_replace(v_tit, '#[A-Za-z]?[0-9]{4}-[0-9]{3}', '', 'g'), '(^|\s)!+(\s|$)', ' ', 'g'), '\s+', ' ', 'g'));
  if length(v_tit) < 2 then perform basalto.recusa('Faltou dizer o que fazer.', 'texto'); end if;
  if v_cod is not null then pr := basalto.projeto_de(jsonb_build_object('projeto', v_cod)); end if;
  a := basalto.atividade_criar(v_tit, jsonb_build_object('projeto_id', pr.id, 'urgente', v_urg, 'responsavel', basalto.eu(), 'prazo', case when v_urg then basalto.hoje() end, 'itens', to_jsonb(partes[2:])));
  perform basalto.registrar('atividade.criar', 'atividade', a.codigo, a.titulo); perform basalto.toca_projeto(pr.id); return jsonb_build_object('codigo', a.codigo, 'titulo', a.titulo);
end $$;

-- ============================================================================
-- Agenda: compromissos + tudo que já tem data em outro lugar (RF-170)
-- ============================================================================
create or replace function basalto.f_agenda(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_de date := coalesce(basalto.d(p, 'de'), basalto.hoje() - 45); v_ate date := coalesce(basalto.d(p, 'ate'), basalto.hoje() + 120); v_din boolean := basalto.ve_dinheiro(); v_ops boolean := basalto.tem('socia','operacao'); e text := basalto.emp();
begin
  return jsonb_build_object('compromissos', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('projeto', pr.codigo, 'oportunidade', o.codigo) order by x.dia, x.inicio) from basalto.agenda_itens x left join basalto.projetos pr on pr.id = x.projeto_id left join basalto.oportunidades o on o.id = x.oportunidade_id
      where x.empresa = e and x.estado <> 'cancelada' and x.dia between v_de and v_ate), '[]'),
    'datas', coalesce((select jsonb_agg(to_jsonb(z) order by z.dia) from (
      select 'atividade' tipo, a.prazo dia, a.titulo, a.codigo ref, (select codigo from basalto.projetos where id = a.projeto_id) projeto from basalto.atividades a where a.empresa = e and a.estado <> 'concluida' and not a.arquivada and a.prazo between v_de and v_ate
      union all select 'entrega', pr.prazo_contratual, 'Entrega: ' || pr.nome, pr.codigo, pr.codigo from basalto.projetos pr where pr.empresa = e and pr.situacao not in ('concluido','cancelado') and pr.prazo_contratual between v_de and v_ate
      union all select 'proximo', pr.proximo_em, pr.proximo_passo, pr.codigo, pr.codigo from basalto.projetos pr where pr.empresa = e and pr.situacao not in ('concluido','cancelado') and pr.proximo_em between v_de and v_ate
      union all select 'consulta', (basalto.processo_resumo(ps) ->> 'consultar_em')::date, 'Consultar ' || (select nome from basalto.orgaos where id = ps.orgao_id), ps.id::text, (select codigo from basalto.projetos where id = ps.projeto_id) from basalto.processos ps where v_ops and ps.empresa = e and ps.estado in ('protocolado','em_analise') and (basalto.processo_resumo(ps) ->> 'consultar_em')::date between v_de and v_ate
      union all select 'resposta', ps.responde_ate, 'Responder ao parecer', ps.id::text, (select codigo from basalto.projetos where id = ps.projeto_id) from basalto.processos ps where v_ops and ps.empresa = e and ps.estado = 'com_exigencia' and ps.responde_ate between v_de and v_ate
      union all select case natureza when 'receita' then 'receber' else 'pagar' end, l.vence_em, l.descricao || ' · ' || basalto.fmt_rs(l.valor), l.id::text, (select codigo from basalto.projetos where id = l.projeto_id) from basalto.lancamentos l where v_din and l.empresa = e and l.situacao = 'a_vencer' and l.vence_em between v_de and v_ate
      union all select 'proposta', q.valida_ate, q.numero || ' vence', q.numero, null from basalto.propostas q where v_din and q.empresa = e and q.estado in ('enviada','vista') and q.valida_ate between v_de and v_ate
      union all select 'versao', coalesce(case when v.estado = 'em_homologacao' then v.homologar_ate end, v.prevista_em), case when v.estado = 'em_homologacao' then 'Homologar até: ' else 'Versão prevista: ' end || v.numero, v.id::text, pr.codigo from basalto.versoes v join basalto.projetos pr on pr.id = v.projeto_id where v_ops and pr.empresa = e and v.estado not in ('publicada','revertida') and coalesce(case when v.estado = 'em_homologacao' then v.homologar_ate end, v.prevista_em) between v_de and v_ate
      union all select 'vencimento', t.vence_em, t.nome || ' vence', t.id::text, pr.codigo from basalto.ambientes_tecnicos t join basalto.projetos pr on pr.id = t.projeto_id where v_ops and pr.empresa = e and t.vence_em between v_de and v_ate
      union all select 'licenca', s.licenca_vence_em, 'Licença vence: ' || s.nome, s.cliente_id::text, null from basalto.estabelecimentos s join basalto.clientes c on c.id = s.cliente_id where c.empresa = e and s.licenca_vence_em between v_de and v_ate) z), '[]'),
    'feriados', coalesce((select jsonb_agg(jsonb_build_object('dia', data, 'nome', nome) order by data) from basalto.feriados where data between v_de and v_ate and municipio = ''), '[]'));
end $$;
create or replace function basalto.f_agenda_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); pr basalto.projetos; o uuid := basalto.u(p, 'oportunidade_id'); g basalto.agenda_itens; v_cli uuid; v_din boolean := basalto.ve_dinheiro(); v_l uuid;
begin
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('Dê um título.', 'titulo'); end if;
  if basalto.d(p, 'dia') is null then perform basalto.recusa('Escolha o dia.', 'dia'); end if;
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); v_cli := pr.cliente_id; end if;
  if o is not null then select cliente_id into v_cli from basalto.oportunidades where id = o and empresa = basalto.emp(); if not found then perform basalto.recusa('Oportunidade não encontrada.'); end if; end if;
  if v_id is null then
    insert into basalto.agenda_itens (empresa, tipo, titulo, dia, responsavel) values (basalto.emp(), coalesce(basalto.t(p, 'tipo'), 'reuniao'), basalto.t(p, 'titulo'), basalto.d(p, 'dia'), basalto.eu()) returning id into v_id;
  end if;
  update basalto.agenda_itens set tipo = coalesce(basalto.t(p, 'tipo'), tipo), titulo = basalto.t(p, 'titulo'), dia = basalto.d(p, 'dia'), inicio = nullif(basalto.t(p, 'inicio'), '')::time, fim = nullif(basalto.t(p, 'fim'), '')::time, local = basalto.t(p, 'local'), contato = basalto.t(p, 'contato'), projeto_id = pr.id, oportunidade_id = o,
    observacao = basalto.t(p, 'observacao'), valor = case when v_din then basalto.n(p, 'valor') else valor end, abatimento = case when v_din then basalto.n(p, 'abatimento') else abatimento end, abate_ate = case when v_din then basalto.d(p, 'abate_ate') else abate_ate end
  where id = v_id and empresa = basalto.emp() returning * into g;
  if not found then perform basalto.recusa('Compromisso não encontrado.'); end if;
  if g.tipo = 'visita' and coalesce(g.valor, 0) > 0 and g.lancamento_id is null then                                       -- RF-128: visita cobrada vira conta a receber
    insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, cliente_id, valor, vence_em, gatilho, liberado_em, situacao) values (g.empresa, 'receita', 'visita', 'Visita técnica · ' || g.titulo, g.projeto_id, v_cli, g.valor, g.dia, 'data', now(), 'a_vencer') returning id into v_l;
    update basalto.agenda_itens set lancamento_id = v_l where id = g.id;
  end if;
  perform basalto.registrar('agenda.salvar', 'agenda', v_id::text, g.titulo || ' em ' || basalto.fmt_d(g.dia)); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_agenda_estado(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare g basalto.agenda_itens; v text := basalto.t(p, 'estado'); x text; pr basalto.projetos;
begin
  select * into g from basalto.agenda_itens where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
  if not found then perform basalto.recusa('Compromisso não encontrado.'); end if;
  update basalto.agenda_itens set estado = v, relato = coalesce(basalto.t(p, 'relato'), relato) where id = g.id;
  if v = 'cancelada' and g.lancamento_id is not null then update basalto.lancamentos set situacao = 'cancelado' where id = g.lancamento_id and situacao in ('previsto','a_vencer'); end if;
  if v = 'realizada' then
    if basalto.t(p, 'relato') is not null then
      insert into basalto.comunicacoes (empresa, cliente_id, projeto_id, oportunidade_id, canal, direcao, assunto, corpo, estado, registro) values (g.empresa, coalesce((select cliente_id from basalto.projetos where id = g.projeto_id), (select cliente_id from basalto.oportunidades where id = g.oportunidade_id)), g.projeto_id, g.oportunidade_id, 'reuniao', 'interna', g.titulo, basalto.t(p, 'relato'), 'registrada', basalto.eu()); end if;
    select * into pr from basalto.projetos where id = g.projeto_id;
    foreach x in array basalto.lista(p, 'proximos') loop perform basalto.atividade_criar(x, jsonb_build_object('projeto_id', g.projeto_id, 'responsavel', coalesce(pr.responsavel, basalto.eu()), 'origem_tipo', 'reuniao', 'origem_id', g.id)); end loop;   -- RF-156
    perform basalto.toca_projeto(g.projeto_id);
  end if;
  perform basalto.registrar('agenda.estado', 'agenda', g.id::text, g.titulo || ': ' || v); return '{}';
end $$;

-- ============================================================================
-- Horas
-- ============================================================================
create or replace function basalto.f_horas(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_de date := coalesce(basalto.d(p, 'de'), date_trunc('week', basalto.hoje())::date); v_ate date := coalesce(basalto.d(p, 'ate'), v_de + 6); v_todos boolean := basalto.tem('socia','financeiro');
begin
  return jsonb_build_object('de', v_de, 'ate', v_ate,
    'horas', coalesce((select jsonb_agg(to_jsonb(x)) from (select h.id, h.dia, h.minutos, h.tipo, h.nota, h.registro, basalto.nome_de(h.registro) quem, pr.codigo projeto, pr.nome projeto_nome, a.codigo atividade, c.codigo chamado from basalto.horas h left join basalto.projetos pr on pr.id = h.projeto_id left join basalto.atividades a on a.id = h.atividade_id left join basalto.chamados c on c.id = h.chamado_id
      where h.empresa = basalto.emp() and h.dia between v_de and v_ate and (v_todos or h.registro = basalto.eu()) order by h.dia desc, h.criado_em desc) x), '[]'),
    'semanas', coalesce((select jsonb_agg(to_jsonb(x) order by x.semana) from (select date_trunc('week', h.dia)::date semana, sum(h.minutos) minutos from basalto.horas h where h.empresa = basalto.emp() and h.dia > basalto.hoje() - 84 and (v_todos or h.registro = basalto.eu()) group by 1) x), '[]'),
    'carga', coalesce((select jsonb_agg(to_jsonb(x) order by x.nome) from (select m.registro, m.nome, coalesce(sum(a.estimativa_min) filter (where a.esperando is null), 0) previsto_min, count(a.id) filter (where a.esperando is null) cartoes, count(a.id) filter (where a.esperando is not null) esperando
      from basalto.membros m join basalto.papeis q on q.registro = m.registro and q.empresa = basalto.emp() and q.papel in ('socia','operacao') and q.revogado_em is null left join basalto.atividades a on a.responsavel = m.registro and a.empresa = basalto.emp() and not a.arquivada and a.estado in ('a_fazer','em_andamento','em_revisao')
      where m.ativo and (v_todos or m.registro = basalto.eu()) group by m.registro, m.nome) x), '[]'),
    'janela', basalto.param('janela'));
end $$;
create or replace function basalto.f_hora_lancar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; a basalto.atividades; v_id uuid; h uuid := basalto.u(p, 'chamado_id');
begin
  if basalto.b(p, 'remover') then
    delete from basalto.horas where id = basalto.u(p, 'id') and empresa = basalto.emp() and registro = basalto.eu(); if not found then perform basalto.recusa('Só quem lançou pode apagar.'); end if;
    perform basalto.registrar('hora.apagar', 'hora', p ->> 'id'); return '{}'; end if;
  if coalesce(basalto.i(p, 'minutos'), 0) < 1 then perform basalto.recusa('Informe a duração.', 'minutos'); end if;
  if coalesce(basalto.d(p, 'dia'), basalto.hoje()) > basalto.hoje() then perform basalto.recusa('Hora trabalhada não pode ser no futuro.', 'dia'); end if;
  if basalto.t(p, 'atividade') is not null then a := basalto.atividade_de(jsonb_build_object('codigo', basalto.t(p, 'atividade'))); end if;
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); elsif a.projeto_id is not null then select * into pr from basalto.projetos where id = a.projeto_id; end if;
  if h is not null then if a.id is null then null; end if; perform 1 from basalto.chamados where id = h and empresa = basalto.emp(); if not found then perform basalto.recusa('Chamado não encontrado.'); end if; end if;
  perform basalto.valida('hora', coalesce(basalto.t(p, 'tipo'), 'gestao'), 'tipo');
  insert into basalto.horas (empresa, projeto_id, atividade_id, chamado_id, registro, dia, minutos, tipo, nota, origem) values (basalto.emp(), pr.id, a.id, h, basalto.eu(), coalesce(basalto.d(p, 'dia'), basalto.hoje()), basalto.i(p, 'minutos'), coalesce(basalto.t(p, 'tipo'), 'gestao'), basalto.t(p, 'nota'), coalesce(basalto.t(p, 'origem'), 'manual')) returning id into v_id;
  perform basalto.toca_projeto(pr.id); return jsonb_build_object('id', v_id);
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('atividades','leitura','{socia,operacao,financeiro}'), ('atividade','leitura','{socia,operacao,financeiro}'), ('atividade_salvar','escrita','{socia,operacao,financeiro}'), ('atividade_mover','escrita','{socia,operacao,financeiro}'), ('atividade_item','escrita','{socia,operacao,financeiro}'),
  ('atividade_comentar','escrita','{socia,operacao,financeiro}'), ('atividade_arquivar','escrita','{socia,operacao}'), ('captura','escrita','{socia,operacao,financeiro}'), ('agenda','leitura','{socia,operacao,financeiro}'), ('agenda_salvar','escrita','{socia,operacao}'), ('agenda_estado','escrita','{socia,operacao}'),
  ('horas','leitura','{socia,operacao,financeiro}'), ('hora_lancar','escrita','{socia,operacao,financeiro}');
