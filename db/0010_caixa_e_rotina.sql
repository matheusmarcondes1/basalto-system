-- ============================================================================
-- 0010 · CAIXA, INÍCIO, MENSAGENS, ROTINA DIÁRIA, BUSCA, INDICADORES
-- ============================================================================
create or replace function basalto.ligada(p_motor text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from basalto.automacoes where empresa = basalto.emp() and motor = p_motor and ligada) $$;

-- Tudo que espera a pessoa, num lugar só, calculado na hora: nada para manter em dia (RF-001)
create or replace function basalto.itens_caixa() returns table (id text, grupo text, titulo text, detalhe text, verbo text, href text, prazo date, peso integer, tom text, ato jsonb)
language plpgsql stable security definer set search_path = '' as $$
declare e text := basalto.emp(); h date := basalto.hoje(); s boolean := basalto.tem('socia'); f boolean := basalto.tem('financeiro'); o boolean := basalto.tem('operacao'); eu integer := basalto.eu();
begin
  if s then
    return query select 'opp-imp:' || x.id, 'decidir', 'Oportunidade em órgão com impedimento', x.codigo || ' ' || x.titulo, 'Decidir', 'comercial/' || x.codigo, null::date, 90, 'perigo', null::jsonb from basalto.oportunidades x where x.empresa = e and x.impedimento = 'impedida' and x.estagio = 'nova';
    return query select 'prop-ab:' || q.id, 'decidir', 'Proposta aceita, projeto por abrir', q.numero, 'Abrir projeto', 'propostas/' || q.numero, h, 95, 'sucesso', null::jsonb from basalto.propostas q where q.empresa = e and q.estado = 'aceita' and not exists (select 1 from basalto.projetos z where z.proposta_id = q.id);
    return query select 'prop-ras:' || q.id, 'decidir', 'Terminar e aprovar a proposta', q.numero || ' · ' || x.titulo, 'Revisar preço', 'propostas/' || q.numero, x.proximo_em, 70, 'neutro', null::jsonb from basalto.propostas q join basalto.oportunidades x on x.id = q.oportunidade_id where q.empresa = e and q.estado in ('rascunho','em_revisao');
    return query select 'prop-env:' || q.id, 'fazer', 'Enviar a proposta aprovada', q.numero || ' · ' || x.titulo, 'Enviar', 'propostas/' || q.numero, h, 80, 'acento', null::jsonb from basalto.propostas q join basalto.oportunidades x on x.id = q.oportunidade_id where q.empresa = e and q.estado = 'aprovada';
    return query select 'msg:' || m.id, 'decidir', 'Mensagem pronta para sair', coalesce(c.nome_fantasia, c.razao_social, m.para, '') || ' · ' || left(coalesce(m.assunto, regexp_replace(m.corpo, '\s+', ' ', 'g')), 90), 'Ler e aprovar', 'mensagens/' || m.id, m.criado_em::date, 60, 'neutro', null::jsonb from basalto.comunicacoes m left join basalto.clientes c on c.id = m.cliente_id where m.empresa = e and m.estado = 'aguarda_aprovacao';
    return query select 'adit:' || a.id, 'decidir', 'Aditivo esperando decisão', pr.codigo || ' · ' || a.pedido, 'Decidir', 'projetos/' || pr.codigo || '/escopo', null::date, 65, 'neutro', null::jsonb from basalto.aditivos a join basalto.projetos pr on pr.id = a.projeto_id where pr.empresa = e and a.estado = 'proposto';
    return query select 'doc:' || d.id, 'decidir', 'Documento para conferir e liberar', pr.codigo || ' · ' || d.titulo || ' rev. ' || lpad(d.revisao::text, 2, '0'), 'Conferir', 'projetos/' || pr.codigo || '/documentos', null::date, 64, 'neutro', null::jsonb from basalto.projeto_documentos d join basalto.projetos pr on pr.id = d.projeto_id where pr.empresa = e and d.estado = 'conferencia';
    return query select 'nf:' || n.id, 'decidir', 'Nota para aprovar', n.descricao || ' · ' || basalto.fmt_rs(n.valor), 'Conferir a nota', 'financeiro/notas', n.criado_em::date + 5, 68, 'neutro', null::jsonb from basalto.notas_fiscais n where n.empresa = e and n.estado in ('rascunho','rejeitada');
    return query select 'chk:' || i.id, 'decidir', 'Item sugerido para o checklist', left(i.texto, 120), 'Decidir', 'conhecimento/checklists', null::date, 30, 'neutro', null::jsonb from basalto.checklist_itens i where i.empresa = e and i.estado = 'sugerido';
    return query select 'ver-pub:' || v.id, 'decidir', 'Versão homologada, pronta para publicar', pr.codigo || ' · ' || v.numero || ' ' || v.titulo, 'Publicar', 'entregas/' || v.id, v.prevista_em, 85, 'acento', null::jsonb from basalto.versoes v join basalto.projetos pr on pr.id = v.projeto_id where pr.empresa = e and v.estado = 'aprovada';
    return query select 'opp-pro:' || x.id, 'fazer', coalesce(x.proximo_passo, 'Acompanhar a oportunidade'), x.codigo || ' · ' || x.titulo, 'Abrir', 'comercial/' || x.codigo, x.proximo_em, 55, 'neutro', null::jsonb from basalto.oportunidades x where x.empresa = e and x.estagio not in ('ganha','perdida','suspensa') and x.impedimento <> 'impedida' and x.proximo_em <= h;
    return query select 'acesso:' || q.registro || q.papel, 'avisos', 'Acesso externo perto de vencer', m.nome || ' · até ' || basalto.fmt_d(q.vence_em), 'Renovar ou deixar vencer', 'admin/acessos', q.vence_em, 20, 'atencao', null::jsonb from basalto.papeis q join basalto.membros m using (registro) where q.empresa = e and q.revogado_em is null and q.vence_em between h and h + 7 and basalto.ligada('caixa_acesso');
    return query select 'vista:' || q.id, 'avisos', 'O cliente abriu a proposta', q.numero || ' · ' || x.titulo, 'Ver', 'propostas/' || q.numero, null::date, 25, 'info', null::jsonb from basalto.propostas q join basalto.oportunidades x on x.id = q.oportunidade_id where q.empresa = e and q.estado = 'vista';
    return query select 'err:' || r.id, 'avisos', 'Uma automação falhou', r.automacao || ' · ' || coalesce(r.detalhe, ''), 'Ver', 'admin/automacoes', r.criado_em::date, 88, 'perigo', null::jsonb from basalto.automacao_execucoes r where r.empresa = e and r.resultado = 'erro' and r.criado_em > now() - interval '7 days';
  end if;
  if s or f then
    return query select 'venc:' || l.id, 'fazer', 'Recebimento vencido', l.descricao || ' · ' || basalto.fmt_rs(l.valor), 'Cobrar', 'financeiro/receber', l.vence_em, 86, 'perigo', null::jsonb from basalto.lancamentos l where l.empresa = e and l.natureza = 'receita' and l.situacao = 'a_vencer' and l.vence_em < h;
    return query select 'cobrar:' || l.id, 'fazer', 'Pronto para cobrar', l.descricao || ' · ' || basalto.fmt_rs(l.valor), 'Preparar cobrança', 'financeiro/receber', l.vence_em, 75, 'acento', jsonb_build_object('acao', 'lancamento_cobrar', 'dados', jsonb_build_object('id', l.id)) from basalto.lancamentos l where l.empresa = e and l.natureza = 'receita' and l.situacao = 'a_vencer' and l.cobrado_em is null and l.vence_em >= h and l.cliente_id is not null;
    return query select 'pagar:' || l.id, 'fazer', case when l.vence_em < h then 'Pagamento vencido' else 'Pagamento vencendo' end, l.descricao || ' · ' || basalto.fmt_rs(l.valor), 'Ver', 'financeiro/pagar', l.vence_em, 78, case when l.vence_em < h then 'perigo' else 'atencao' end, null::jsonb from basalto.lancamentos l where l.empresa = e and l.natureza = 'despesa' and l.situacao = 'a_vencer' and l.vence_em <= h + 3;
    return query select 'nf-em:' || n.id, 'fazer', 'Emitir a nota no portal', n.descricao || ' · ' || basalto.fmt_rs(n.valor), 'Emitir', 'financeiro/notas', n.criado_em::date + 5, 72, 'neutro', null::jsonb from basalto.notas_fiscais n where n.empresa = e and n.estado = 'aprovada';
  end if;
  if s or o then
    return query select 'prox:' || pr.id, 'fazer', case when pr.proximo_passo is null then 'Projeto sem próximo passo' else pr.proximo_passo end, pr.codigo || ' · ' || pr.nome, case when pr.proximo_passo is null then 'Definir' else 'Dar andamento' end, 'projetos/' || pr.codigo, pr.proximo_em, 58, case when pr.proximo_passo is null then 'atencao' else 'neutro' end, null::jsonb
      from basalto.projetos pr where pr.empresa = e and pr.situacao not in ('paralisado','concluido','cancelado') and (pr.proximo_passo is null or pr.proximo_em <= h) and (s or pr.proximo_dono = eu);
    return query select 'consulta:' || ps.id, 'fazer', 'Consultar o processo', (z.r ->> 'projeto') || ' · ' || (z.r ->> 'orgao') || coalesce(' · ' || ps.protocolo, ''), 'Consultei, sem novidade', 'processos/' || ps.id, (z.r ->> 'consultar_em')::date, 50, 'neutro', jsonb_build_object('acao', 'processo_consultado', 'dados', jsonb_build_object('id', ps.id))
      from basalto.processos ps cross join lateral (select basalto.processo_resumo(ps) r) z where ps.empresa = e and ps.estado in ('protocolado','em_analise') and (z.r ->> 'consultar_em')::date <= h and basalto.ligada('caixa_consulta');
    return query select 'exig:' || ps.id, 'fazer', 'Responder ao parecer', pr.codigo || ' · ' || pr.nome, 'Responder', 'processos/' || ps.id, ps.responde_ate, 82, 'atencao', null::jsonb from basalto.processos ps join basalto.projetos pr on pr.id = ps.projeto_id where ps.empresa = e and ps.estado = 'com_exigencia';
    return query select 'req:' || pr.id, 'fazer', 'Documentos recebidos para conferir', pr.codigo || ' · ' || count(*) || case when count(*) = 1 then ' documento' else ' documentos' end, 'Conferir', 'projetos/' || pr.codigo || '/documentos', null::date, 52, 'neutro', null::jsonb from basalto.projeto_requisitos r join basalto.projetos pr on pr.id = r.projeto_id where pr.empresa = e and r.estado = 'recebido' and pr.situacao not in ('concluido','cancelado') group by pr.id;
    return query select 'cham:' || c.id, 'fazer', case when c.resolver_ate < now() then 'Chamado fora do prazo' when c.estado = 'novo' then 'Chamado novo' else 'Chamado perto do prazo' end, c.codigo || ' · ' || c.titulo, 'Atender', 'chamados/' || c.codigo, (c.resolver_ate at time zone 'America/Sao_Paulo')::date, case c.severidade when 'critica' then 99 when 'alta' then 84 else 57 end, case when c.resolver_ate < now() or c.severidade = 'critica' then 'perigo' else 'atencao' end, null::jsonb
      from basalto.chamados c where c.empresa = e and c.estado in ('novo','em_andamento') and (c.estado = 'novo' or c.resolver_ate < now() + interval '24 hours');
    return query select 'homol:' || v.id, 'fazer', 'Homologação vencida: falar com o cliente', pr.codigo || ' · ' || v.numero, 'Falar', 'entregas/' || v.id, v.homologar_ate, 62, 'atencao', null::jsonb from basalto.versoes v join basalto.projetos pr on pr.id = v.projeto_id where pr.empresa = e and v.estado = 'em_homologacao' and v.homologar_ate < h;
    return query select 'parado:' || pr.id, 'avisos', 'Projeto sem movimento há ' || (h - (pr.movido_em at time zone 'America/Sao_Paulo')::date) || ' dias', pr.codigo || ' · ' || pr.nome, 'Ver', 'projetos/' || pr.codigo, null::date, 40, 'atencao', null::jsonb from basalto.projetos pr where pr.empresa = e and pr.situacao in ('em_andamento','aguarda_cliente','aguarda_parceiro','aguarda_terceiro') and pr.movido_em < now() - interval '7 days' and basalto.ligada('caixa_sem_movimento');
    return query select 'amb:' || t.id, 'avisos', t.nome || case when t.vence_em < h then ' venceu' else ' vence em ' || (t.vence_em - h) || ' dias' end, pr.codigo || ' · ' || coalesce(t.hospedagem, pr.nome), 'Renovar', 'projetos/' || pr.codigo || '/ambientes', t.vence_em, 77, case when t.vence_em <= h + 7 then 'perigo' else 'atencao' end, null::jsonb from basalto.ambientes_tecnicos t join basalto.projetos pr on pr.id = t.projeto_id where pr.empresa = e and t.vence_em <= h + 30;
  end if;
  return query select 'ativ:' || a.id, 'fazer', a.titulo, a.codigo || coalesce(' · ' || (select z.nome from basalto.projetos z where z.id = a.projeto_id), ''), 'Abrir', 'atividades/' || a.codigo, a.prazo, case when a.urgente then 92 else 45 end, case when a.prazo < h then 'perigo' when a.urgente then 'atencao' else 'neutro' end, null::jsonb
    from basalto.atividades a where a.empresa = e and a.responsavel = eu and not a.arquivada and a.estado in ('a_fazer','em_andamento','em_revisao') and a.esperando is null and a.origem_tipo not in ('exigencia','chamado') and (a.urgente or a.prazo <= h + 2);
end $$;

create or replace function basalto.f_caixa(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('itens', coalesce((select jsonb_agg(to_jsonb(i) order by coalesce(i.prazo < basalto.hoje(), false) desc, i.peso desc, i.prazo nulls last) from basalto.itens_caixa() i
      where not exists (select 1 from basalto.adiamentos a where a.registro = basalto.eu() and a.empresa = basalto.emp() and a.item = i.id and a.ate > basalto.hoje())), '[]'),
    'adiados', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'titulo', i.titulo, 'detalhe', i.detalhe, 'href', i.href, 'ate', a.ate) order by a.ate) from basalto.itens_caixa() i join basalto.adiamentos a on a.item = i.id and a.registro = basalto.eu() and a.empresa = basalto.emp() and a.ate > basalto.hoje()), '[]'),
    'resolvidos', coalesce((select jsonb_agg(to_jsonb(x)) from (select t.em, t.acao, t.objeto, t.objeto_id, t.resumo from basalto.trilha t where t.empresa = basalto.emp() and t.registro = basalto.eu() and t.em > now() - interval '7 days' and t.acao not in ('atividade.salvar','proposta.salvar','lancamento.salvar') order by t.id desc limit 60) x), '[]')) $$;
create or replace function basalto.f_caixa_adiar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if basalto.t(p, 'item') is null then perform basalto.recusa('Escolha o item.'); end if;
  if basalto.b(p, 'voltar') then delete from basalto.adiamentos where registro = basalto.eu() and empresa = basalto.emp() and item = basalto.t(p, 'item'); return '{}'; end if;
  if coalesce(basalto.d(p, 'ate'), basalto.hoje()) <= basalto.hoje() then perform basalto.recusa('Escolha uma data a partir de amanhã.', 'ate'); end if;
  insert into basalto.adiamentos (registro, empresa, item, ate) values (basalto.eu(), basalto.emp(), basalto.t(p, 'item'), basalto.d(p, 'ate')) on conflict (registro, empresa, item) do update set ate = excluded.ate, criado_em = now(); return '{}';
end $$;

create or replace function basalto.f_inicio(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e text := basalto.emp(); h date := basalto.hoje(); v_din boolean := basalto.ve_dinheiro(); c jsonb := basalto.f_caixa('{}'); a jsonb := basalto.f_agenda(jsonb_build_object('de', h, 'ate', h + 7));
begin
  return jsonb_build_object('hoje', h, 'caixa', (select jsonb_build_object('decidir', count(*) filter (where i ->> 'grupo' = 'decidir'), 'fazer', count(*) filter (where i ->> 'grupo' = 'fazer'), 'avisos', count(*) filter (where i ->> 'grupo' = 'avisos')) from jsonb_array_elements(c -> 'itens') i),
    'para_hoje', coalesce((select jsonb_agg(i) from (select i from jsonb_array_elements(c -> 'itens') with ordinality x(i, n) where i ->> 'grupo' <> 'avisos' order by n limit 7) z), '[]'),
    'situacoes', coalesce((select jsonb_object_agg(situacao, n) from (select situacao, count(*) n from basalto.projetos where empresa = e and situacao not in ('concluido','cancelado') group by situacao) z), '{}'),
    'fases', coalesce((select jsonb_agg(jsonb_build_object('fase', d.chave, 'nome', d.nome, 'n', (select count(*) from basalto.projetos pr where pr.empresa = e and pr.fase = d.chave and pr.situacao not in ('concluido','cancelado'))) order by d.ordem) from basalto.dominios d where d.empresa = e and d.tipo = 'fase' and d.ativo), '[]'),
    'semana', a, 'parados', coalesce((select jsonb_agg(jsonb_build_object('codigo', codigo, 'nome', nome, 'dias', h - (movido_em at time zone 'America/Sao_Paulo')::date, 'situacao', situacao) order by movido_em) from basalto.projetos where empresa = e and situacao not in ('concluido','cancelado','aguarda_orgao') and movido_em < now() - interval '7 days'), '[]'),
    'dinheiro', case when v_din then (select jsonb_build_object('recebido_mes', coalesce(sum(valor) filter (where natureza = 'receita' and situacao = 'pago' and pago_em >= date_trunc('month', h)), 0), 'a_receber', coalesce(sum(valor) filter (where natureza = 'receita' and situacao = 'a_vencer'), 0), 'vencido', coalesce(sum(valor) filter (where natureza = 'receita' and situacao = 'a_vencer' and vence_em < h), 0),
      'a_pagar', coalesce(sum(valor) filter (where natureza = 'despesa' and situacao = 'a_vencer'), 0), 'aguardando_marco', coalesce(sum(valor) filter (where natureza = 'receita' and situacao = 'previsto'), 0)) from basalto.lancamentos where empresa = e) end,
    'funil', case when v_din then coalesce((select jsonb_agg(jsonb_build_object('estagio', d.chave, 'nome', d.nome, 'n', (select count(*) from basalto.oportunidades o where o.empresa = e and o.estagio = d.chave)) order by d.ordem) from basalto.dominios d where d.empresa = e and d.tipo = 'estagio' and d.chave not in ('ganha','perdida','suspensa')), '[]') end,
    'entregas', case when e = 'basalto' and basalto.tem('socia','operacao') then jsonb_build_object('ciclos', coalesce((select jsonb_agg(basalto.ciclo_resumo(x) order by x.fim) from basalto.ciclos x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = e and x.estado = 'ativo'), '[]'),
      'versoes', coalesce((select jsonb_agg(basalto.versao_resumo(x) order by x.prevista_em nulls last) from basalto.versoes x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = e and x.estado in ('em_construcao','em_homologacao','aprovada')), '[]'),
      'chamados', (select jsonb_build_object('abertos', count(*) filter (where estado not in ('resolvido','fechado')), 'fora_do_prazo', count(*) filter (where estado in ('novo','em_andamento') and resolver_ate < now())) from basalto.chamados where empresa = e)) end,
    'processos', case when e = 'vitalis' and basalto.tem('socia','operacao') then coalesce((select jsonb_agg(basalto.processo_resumo(x) order by x.protocolado_em nulls last) from basalto.processos x where x.empresa = e and x.estado not in ('aprovado','arquivado','indeferido')), '[]') end);
end $$;

-- ============================================================================
-- Mensagens
-- ============================================================================
create or replace function basalto.f_mensagens(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('mensagens', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select m.id, m.canal, m.direcao, m.para, m.assunto, m.corpo, m.modelo, m.estado, m.autor_tipo, m.automacao, (select nome from basalto.automacoes au where au.empresa = m.empresa and au.chave = m.automacao) automacao_nome, m.ocorreu_em, m.criado_em, basalto.nome_de(m.registro) quem, basalto.nome_de(m.aprovada_por) aprovada_por, coalesce(c.nome_fantasia, c.razao_social) cliente, m.cliente_id, k.nome contato, pr.codigo projeto, o.codigo oportunidade, c.situacao cliente_situacao
    from basalto.comunicacoes m left join basalto.clientes c on c.id = m.cliente_id left join basalto.contatos k on k.id = m.contato_id left join basalto.projetos pr on pr.id = m.projeto_id left join basalto.oportunidades o on o.id = m.oportunidade_id
    where m.empresa = basalto.emp() and (basalto.tem('socia') or m.oportunidade_id is null) order by m.estado = 'aguarda_aprovacao' desc, m.ocorreu_em desc limit 300) x), '[]'),
    'modelos', coalesce((select jsonb_agg(jsonb_build_object('chave', chave, 'nome', nome, 'canal', canal) order by nome) from basalto.modelos_mensagem where empresa = basalto.emp()), '[]')) $$;
-- tudo que o sistema já sabe sobre o caso, para preencher o modelo
create or replace function basalto.contexto_mensagem(p_projeto uuid, p_oport uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare r jsonb := '{}'; pr basalto.projetos; o basalto.oportunidades; q basalto.propostas; ps basalto.processos;
begin
  select * into pr from basalto.projetos where id = p_projeto; select * into o from basalto.oportunidades where id = coalesce(p_oport, (select oportunidade_id from basalto.propostas where id = pr.proposta_id));
  select * into q from basalto.propostas where oportunidade_id = o.id and estado not in ('substituida','rascunho') order by criado_em desc limit 1; select * into ps from basalto.processos where projeto_id = pr.id order by criado_em desc limit 1;
  return jsonb_strip_nulls(jsonb_build_object('codigo', pr.codigo, 'projeto', coalesce(pr.nome, o.titulo), 'estabelecimento', (select nome from basalto.estabelecimentos where id = coalesce(pr.estabelecimento_id, o.estabelecimento_id)), 'servico', coalesce(o.titulo, pr.nome), 'validade', basalto.fmt_d(q.valida_ate),
    'lista', (select string_agg(nome, ', ' order by nome) from basalto.projeto_requisitos where projeto_id = pr.id and estado in ('falta','ilegivel','vencido')), 'prazo', pr.prazo_dias || case pr.prazo_tipo when 'uteis' then ' dias úteis' else ' dias corridos' end, 'entrega', basalto.fmt_d(pr.prazo_contratual),
    'fase', lower(basalto.nome_dominio(basalto.emp(), 'fase', pr.fase)), 'proximo', pr.proximo_passo, 'link', pr.pasta_url, 'numero', ps.protocolo, 'data', basalto.fmt_d(ps.protocolado_em),
    'historico', (select string_agg(to_char(em, 'DD/MM') || ' (' || canal || ')', ', ' order by em) from basalto.processo_consultas where processo_id = ps.id and not novidade and em >= ps.protocolado_em)));
end $$;
create or replace function basalto.f_mensagem_preparar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid; pr basalto.projetos; o basalto.oportunidades; v_cli uuid := basalto.u(p, 'cliente_id'); m basalto.modelos_mensagem;
begin
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); v_cli := pr.cliente_id; end if;
  if basalto.u(p, 'oportunidade_id') is not null then o := basalto.oportunidade_de(basalto.u(p, 'oportunidade_id')); v_cli := o.cliente_id; end if;
  perform basalto.cliente_no_ambiente(v_cli);
  if (select situacao from basalto.clientes where id = v_cli) = 'nao_contatar' then perform basalto.recusa('Este cliente pediu para não ser contatado.'); end if;
  if basalto.t(p, 'modelo') is not null then
    v := basalto.mensagem_preparar(basalto.t(p, 'modelo'), basalto.contexto_mensagem(pr.id, o.id) || coalesce(p -> 'variaveis', '{}'), jsonb_build_object('cliente_id', v_cli, 'projeto_id', pr.id, 'oportunidade_id', o.id, 'canal', basalto.t(p, 'canal'), 'contato_id', basalto.u(p, 'contato_id'), 'para', basalto.t(p, 'para')));
    if v is null then perform basalto.recusa('Modelo não encontrado.', 'modelo'); end if;
  else
    if basalto.t(p, 'corpo') is null then perform basalto.recusa('Escreva a mensagem.', 'corpo'); end if;
    insert into basalto.comunicacoes (empresa, cliente_id, contato_id, projeto_id, oportunidade_id, canal, direcao, para, assunto, corpo, estado, autor_tipo, registro) values (basalto.emp(), v_cli, basalto.u(p, 'contato_id'), pr.id, o.id, coalesce(basalto.t(p, 'canal'), 'whatsapp'), 'saida', basalto.t(p, 'para'), basalto.t(p, 'assunto'), basalto.t(p, 'corpo'), 'aguarda_aprovacao', case when basalto.ato_humano() then 'pessoa' else 'agente' end, basalto.eu()) returning id into v;
  end if;
  return jsonb_build_object('id', v);
end $$;
create or replace function basalto.f_mensagem_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update basalto.comunicacoes set corpo = coalesce(basalto.t(p, 'corpo'), corpo), assunto = coalesce(basalto.t(p, 'assunto'), assunto), para = coalesce(basalto.t(p, 'para'), para), canal = coalesce(basalto.t(p, 'canal'), canal) where id = basalto.u(p, 'id') and empresa = basalto.emp() and estado in ('rascunho','aguarda_aprovacao');
  if not found then perform basalto.recusa('Só se edita mensagem que ainda não saiu.'); end if; return '{}';
end $$;
-- Ato humano: quem manda é a pessoa; o sistema abre a conversa pronta e registra (RF-152)
create or replace function basalto.f_mensagem_decidir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.comunicacoes; v text := basalto.t(p, 'ato');
begin
  select * into m from basalto.comunicacoes where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
  if not found then perform basalto.recusa('Mensagem não encontrada.'); end if;
  if v = 'cancelar' then
    if m.estado not in ('rascunho','aguarda_aprovacao','aprovada') then perform basalto.recusa('Esta mensagem já saiu.'); end if;
    update basalto.comunicacoes set estado = 'cancelada' where id = m.id; perform basalto.registrar('mensagem.cancelar', 'comunicacao', m.id::text, left(m.corpo, 120)); return '{}';
  elsif v = 'enviada' then
    if m.estado not in ('rascunho','aguarda_aprovacao','aprovada') then perform basalto.recusa('Esta mensagem já saiu.'); end if;
    if (select situacao from basalto.clientes where id = m.cliente_id) = 'nao_contatar' then perform basalto.recusa('Este cliente pediu para não ser contatado.'); end if;
    if coalesce(m.assunto, '') || m.corpo ~ '\[[a-z_]{2,40}\]' then perform basalto.recusa('Ainda há campo entre colchetes. Preencha antes de enviar.', 'corpo'); end if;
    if m.para is null then perform basalto.recusa('Falta o telefone ou o e-mail de quem recebe.', 'para'); end if;
    update basalto.comunicacoes set estado = 'enviada', aprovada_por = basalto.eu(), ocorreu_em = now() where id = m.id;
    if m.projeto_id is not null then perform basalto.toca_projeto(m.projeto_id); perform basalto.registrar('mensagem.enviar', 'projeto', (select codigo from basalto.projetos where id = m.projeto_id), 'Mensagem enviada por ' || m.canal || coalesce(': ' || m.assunto, '')); else perform basalto.registrar('mensagem.enviar', 'comunicacao', m.id::text, left(m.corpo, 120)); end if;
    return '{}';
  end if;
  perform basalto.recusa('Ato desconhecido.'); return '{}';
end $$;
create or replace function basalto.f_comunicacao_registrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; o basalto.oportunidades; v_cli uuid := basalto.u(p, 'cliente_id'); v uuid; v_dir text := coalesce(basalto.t(p, 'direcao'), 'entrada');
begin
  if basalto.t(p, 'corpo') is null then perform basalto.recusa('Escreva o que foi dito.', 'corpo'); end if;
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); v_cli := pr.cliente_id; end if;
  if basalto.u(p, 'oportunidade_id') is not null then o := basalto.oportunidade_de(basalto.u(p, 'oportunidade_id')); v_cli := o.cliente_id; end if;
  perform basalto.cliente_no_ambiente(v_cli);
  insert into basalto.comunicacoes (empresa, cliente_id, projeto_id, oportunidade_id, canal, direcao, assunto, corpo, estado, registro, ocorreu_em) values (basalto.emp(), v_cli, pr.id, o.id, coalesce(basalto.t(p, 'canal'), 'whatsapp'), v_dir, basalto.t(p, 'assunto'), basalto.t(p, 'corpo'), 'registrada', basalto.eu(), coalesce(basalto.d(p, 'dia')::timestamptz + interval '15 hours', now())) returning id into v;
  if v_dir = 'entrada' and v_cli is not null then                                                                         -- RN-93: a resposta do cliente interrompe a cadência
    update basalto.comunicacoes set estado = 'cancelada' where empresa = basalto.emp() and cliente_id = v_cli and estado = 'aguarda_aprovacao' and automacao in (select chave from basalto.automacoes where empresa = basalto.emp() and motor in ('proposta_sem_resposta','documento_pendente','proposta_vencendo')); end if;
  if pr.id is not null then perform basalto.toca_projeto(pr.id); perform basalto.registrar('comunicacao.registrar', 'projeto', pr.codigo, case v_dir when 'entrada' then 'Recebido por ' else 'Conversa por ' end || coalesce(basalto.t(p, 'canal'), 'whatsapp')); end if;
  return jsonb_build_object('id', v);
end $$;

-- ============================================================================
-- Rotina diária (7h). Só prepara mensagem e cria atividade: nada sai sozinho.
-- ============================================================================
create or replace function basalto.rotina_diaria() returns jsonb language plpgsql security definer set search_path = '' as $$
declare e record; r record; a basalto.automacoes; n integer := 0; v_erros integer := 0; d integer; h date := basalto.hoje(); m record;
begin
  for e in select chave from basalto.empresas order by ordem loop
    perform set_config('basalto.empresa', e.chave, true); perform set_config('basalto.registro', '', true); perform set_config('basalto.ator', 'Rotina diária', true); perform set_config('basalto.via', 'automacao', true);
    update basalto.propostas set estado = 'expirada' where empresa = e.chave and estado in ('enviada','vista') and valida_ate < h;
    update basalto.projeto_requisitos q set estado = 'vencido' from basalto.projetos pr where pr.id = q.projeto_id and pr.empresa = e.chave and q.estado in ('recebido','aceito') and q.valido_ate < h;
    if basalto.ligada('mensalidade') then n := n + basalto.contratos_gerar(); end if;
    -- cada automação roda isolada: a falha de uma vira aviso na caixa e não derruba as outras (RN-95)
    for m in select x.chave, x.motor from basalto.automacoes x where x.empresa = e.chave and x.ligada and x.motor is not null order by x.chave loop
      begin
        if m.motor = 'proposta_sem_resposta' then
          for r in select q.*, o.cliente_id, o.titulo, o.id oid from basalto.propostas q join basalto.oportunidades o on o.id = q.oportunidade_id where q.empresa = e.chave and q.estado in ('enviada','vista') and q.valida_ate >= h
              and not exists (select 1 from basalto.comunicacoes c where c.cliente_id = o.cliente_id and c.direcao = 'entrada' and c.ocorreu_em > q.enviada_em) loop
            d := (select max(x) from unnest(array[3,7,15]) x where h - r.enviada_em::date >= x);
            if d is not null then a := basalto.automacao_pode(m.motor, r.id || ':' || d, jsonb_build_object('proposta', r.numero, 'dias', d)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('proposta_acompanhar', jsonb_build_object('servico', r.titulo, 'validade', basalto.fmt_d(r.valida_ate)), jsonb_build_object('cliente_id', r.cliente_id, 'oportunidade_id', r.oid), a.chave); end if; end if;
          end loop;
        elsif m.motor = 'proposta_vencendo' then
          for r in select q.*, o.cliente_id, o.titulo, o.id oid from basalto.propostas q join basalto.oportunidades o on o.id = q.oportunidade_id where q.empresa = e.chave and q.estado in ('enviada','vista') and q.valida_ate between h and h + 5 loop
            a := basalto.automacao_pode(m.motor, r.id::text, jsonb_build_object('proposta', r.numero)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('proposta_vencendo', jsonb_build_object('servico', r.titulo, 'validade', basalto.fmt_d(r.valida_ate), 'numero', r.numero), jsonb_build_object('cliente_id', r.cliente_id, 'oportunidade_id', r.oid), a.chave); end if;
          end loop;
        elsif m.motor = 'documento_pendente' then
          for r in select pr.id, pr.codigo, pr.cliente_id, min(q.pedido_em) desde from basalto.projetos pr join basalto.projeto_requisitos q on q.projeto_id = pr.id where pr.empresa = e.chave and pr.situacao not in ('paralisado','concluido','cancelado') and q.obrigatorio and q.estado in ('falta','ilegivel','vencido') group by pr.id loop
            d := (select max(x) from unnest(array[3,7,12]) x where h - r.desde >= x);
            if d is not null then a := basalto.automacao_pode(m.motor, r.id || ':' || d, jsonb_build_object('projeto', r.codigo, 'dias', d)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('documentos_pendentes', basalto.contexto_mensagem(r.id, null), jsonb_build_object('cliente_id', r.cliente_id, 'projeto_id', r.id, 'papel_contato', 'documento'), a.chave); end if; end if;
          end loop;
        elsif m.motor = 'orgao_silencio' then
          for r in select ps.*, (basalto.processo_resumo(ps) ->> 'silencio_dias')::integer silencio, g.prazo_silencio_dias, g.canais, pr.cliente_id from basalto.processos ps join basalto.orgaos g on g.id = ps.orgao_id join basalto.projetos pr on pr.id = ps.projeto_id where ps.empresa = e.chave and ps.estado in ('protocolado','em_analise') loop
            if r.silencio >= r.prazo_silencio_dias then a := basalto.automacao_pode(m.motor, r.id || ':' || (r.silencio / r.prazo_silencio_dias), jsonb_build_object('protocolo', r.protocolo, 'dias', r.silencio)); if a.chave is not null then n := n + 1;
              perform basalto.mensagem_preparar('orgao_andamento', basalto.contexto_mensagem(r.projeto_id, null), jsonb_build_object('projeto_id', r.projeto_id, 'processo_id', r.id, 'canal', 'email', 'para', coalesce((select c ->> 'valor' from jsonb_array_elements(r.canais) c where c ->> 'tipo' = 'email' limit 1), 'preencher o e-mail do órgão')), a.chave); end if; end if;
          end loop;
        elsif m.motor = 'parcela_cobranca' then
          for r in select l.* from basalto.lancamentos l where l.empresa = e.chave and l.natureza = 'receita' and l.situacao = 'a_vencer' and l.cobrado_em is null and l.vence_em <= h + 5 and l.cliente_id is not null loop
            a := basalto.automacao_pode(m.motor, r.id::text, jsonb_build_object('lancamento', r.descricao)); if a.chave is not null then n := n + 1;
              if basalto.mensagem_preparar('parcela_liberada', jsonb_build_object('marco', r.descricao, 'valor', basalto.fmt_rs(r.valor), 'pix', coalesce((select dados ->> 'pix' from basalto.empresas where chave = e.chave), ''), 'vencimento', basalto.fmt_d(r.vence_em)), jsonb_build_object('cliente_id', r.cliente_id, 'projeto_id', r.projeto_id, 'papel_contato', 'cobranca'), a.chave) is not null then update basalto.lancamentos set cobrado_em = now() where id = r.id; end if; end if;
          end loop;
        elsif m.motor = 'pos_entrega' then
          for r in select pr.* from basalto.projetos pr where pr.empresa = e.chave and (pr.tap ->> 'entregue_em')::date <= h - 10 loop
            a := basalto.automacao_pode(m.motor, r.id::text, jsonb_build_object('projeto', r.codigo)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('pesquisa', jsonb_build_object('projeto', r.nome), jsonb_build_object('cliente_id', r.cliente_id, 'projeto_id', r.id), a.chave); end if;
          end loop;
        elsif m.motor = 'renovacao' then
          for r in select s.*, c.id cid from basalto.estabelecimentos s join basalto.clientes c on c.id = s.cliente_id where c.empresa = e.chave and s.licenca_vence_em between h and h + 120 loop
            a := basalto.automacao_pode(m.motor, r.id || ':' || r.licenca_vence_em, jsonb_build_object('unidade', r.nome)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('renovacao', jsonb_build_object('estabelecimento', r.nome, 'data', basalto.fmt_d(r.licenca_vence_em)), jsonb_build_object('cliente_id', r.cid), a.chave); end if;
          end loop;
        elsif m.motor = 'andamento_cliente' then
          for r in select pr.* from basalto.projetos pr where pr.empresa = e.chave and pr.situacao not in ('paralisado','concluido','cancelado') and pr.prazo_inicia_em is not null and pr.cliente_id is not null and not exists (select 1 from basalto.comunicacoes c where c.projeto_id = pr.id and c.direcao = 'saida' and c.estado = 'enviada' and c.ocorreu_em > now() - interval '15 days') loop
            a := basalto.automacao_pode(m.motor, r.id || ':' || to_char(h, 'IYYY-') || (extract(week from h)::int / 2), jsonb_build_object('projeto', r.codigo)); if a.chave is not null then n := n + 1; perform basalto.mensagem_preparar('andamento', basalto.contexto_mensagem(r.id, null), jsonb_build_object('cliente_id', r.cliente_id, 'projeto_id', r.id, 'papel_contato', 'andamento'), a.chave); end if;
          end loop;
        elsif m.motor = 'norma_conferir' then
          select count(*) into d from basalto.normas where empresa = e.chave and vigente and (conferida_em is null or conferida_em < h - 180);
          if d > 0 then a := basalto.automacao_pode(m.motor, to_char(h, 'YYYY-"T"Q'), jsonb_build_object('normas', d)); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Conferir a vigência de ' || d || case when d = 1 then ' norma' else ' normas' end || ' na fonte oficial', jsonb_build_object('origem_tipo', 'norma', 'prazo', h + 30, 'estado', 'backlog', 'responsavel', (select registro from basalto.papeis where empresa = e.chave and papel = 'socia' and revogado_em is null order by concedido_em limit 1))); end if; end if;
        elsif m.motor = 'pacote_contadora' then
          if h = (select min(x::date) from generate_series(date_trunc('month', h), date_trunc('month', h) + interval '9 days', interval '1 day') x where basalto.dia_util(x::date)) then a := basalto.automacao_pode(m.motor, to_char(h, 'YYYY-MM')); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Conferir e enviar o pacote da contadora', jsonb_build_object('origem_tipo', 'automacao', 'prazo', basalto.soma_dias(h, 3), 'itens', '["Notas emitidas no mês","Recebimentos","Repasses e recibos","Despesas com comprovante"]'::jsonb, 'responsavel', (select registro from basalto.papeis where empresa = e.chave and papel in ('financeiro','socia') and revogado_em is null order by papel limit 1))); end if; end if;
        elsif m.motor = 'ciclo_termina' then
          for r in select x.*, pr.codigo, pr.responsavel from basalto.ciclos x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = e.chave and x.estado = 'ativo' and x.fim between h and h + 2 loop
            a := basalto.automacao_pode(m.motor, r.id::text); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Preparar a demonstração do ciclo ' || r.numero, jsonb_build_object('projeto_id', r.projeto_id, 'responsavel', r.responsavel, 'prazo', r.fim, 'origem_tipo', 'automacao', 'itens', '["Roteiro do que mostrar","Ambiente de homologação conferido","Resultado e aprendizado escritos","Próximo ciclo combinado"]'::jsonb)); end if;
          end loop;
        elsif m.motor = 'ambiente_vence' then
          for r in select t.*, pr.codigo, pr.responsavel from basalto.ambientes_tecnicos t join basalto.projetos pr on pr.id = t.projeto_id where pr.empresa = e.chave and t.vence_em between h and h + 30 loop
            a := basalto.automacao_pode(m.motor, r.id || ':' || r.vence_em); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Renovar: ' || r.nome, jsonb_build_object('projeto_id', r.projeto_id, 'responsavel', r.responsavel, 'prazo', r.vence_em - 7, 'origem_tipo', 'automacao', 'descricao', 'Vence em ' || basalto.fmt_d(r.vence_em) || coalesce('. Titular: ' || r.titular, ''))); end if;
          end loop;
        elsif m.motor = 'copia_seguranca' then
          for r in select t.*, pr.codigo, pr.responsavel from basalto.ambientes_tecnicos t join basalto.projetos pr on pr.id = t.projeto_id where pr.empresa = e.chave and t.tipo = 'producao' and pr.situacao not in ('cancelado') and (t.copia_em is null or t.copia_em < h - 30) loop
            a := basalto.automacao_pode(m.motor, r.id || ':' || to_char(h, 'YYYY-MM')); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Conferir a cópia de segurança: ' || r.nome, jsonb_build_object('projeto_id', r.projeto_id, 'responsavel', r.responsavel, 'prazo', h + 5, 'origem_tipo', 'automacao', 'itens', '["A cópia existe e é recente","Restaurar num ambiente de teste","Anotar a data no ambiente"]'::jsonb)); end if;
          end loop;
        elsif m.motor = 'banco_horas' then
          for r in select k.*, pr.codigo, pr.responsavel, (select coalesce(sum(x.minutos), 0) from basalto.horas x where x.projeto_id = k.projeto_id and date_trunc('month', x.dia) = date_trunc('month', h)) usado from basalto.contratos k join basalto.projetos pr on pr.id = k.projeto_id where k.empresa = e.chave and k.ativo and k.horas_mes > 0 loop
            if r.usado >= r.horas_mes * 60 * 0.8 then a := basalto.automacao_pode(m.motor, r.id || ':' || to_char(h, 'YYYY-MM')); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Banco de horas em ' || round(r.usado / (r.horas_mes * 60) * 100) || '%: combinar o excedente', jsonb_build_object('projeto_id', r.projeto_id, 'responsavel', r.responsavel, 'prazo', h + 2, 'origem_tipo', 'automacao')); end if; end if;
          end loop;
        elsif m.motor = 'componente_direito' then
          for r in select k.*, pr.responsavel from basalto.componentes k join basalto.projetos pr on pr.id = k.projeto_id where pr.empresa = e.chave and not k.autorizado loop
            a := basalto.automacao_pode(m.motor, r.id::text); if a.chave is not null then n := n + 1; perform basalto.atividade_criar('Registrar a autorização de uso: ' || r.nome, jsonb_build_object('projeto_id', r.projeto_id, 'responsavel', r.responsavel, 'prazo', h + 7, 'origem_tipo', 'automacao', 'descricao', 'Origem: ' || r.origem)); end if;
          end loop;
        end if;
      exception when others then
        v_erros := v_erros + 1;
        insert into basalto.automacao_execucoes (empresa, automacao, chave_unica, resultado, detalhe) values (e.chave, m.chave, 'erro:' || h, 'erro', left(sqlerrm, 300)) on conflict do nothing;
      end;
    end loop;
  end loop;
  perform set_config('basalto.empresa', '', true); perform set_config('basalto.via', '', true);
  return jsonb_build_object('acoes', n, 'erros', v_erros);
end $$;
-- rodar agora, só no ambiente em que a pessoa está? Não: a rotina é idempotente e vale para os dois.
create or replace function basalto.f_rotina_rodar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_e text := basalto.emp(); v_r integer := basalto.eu(); r jsonb;
begin r := basalto.rotina_diaria(); perform set_config('basalto.empresa', v_e, true); perform set_config('basalto.registro', v_r::text, true); perform basalto.registrar('rotina.rodar', 'automacao', 'rotina', (r ->> 'acoes') || ' ações'); return r; end $$;

-- ============================================================================
-- Busca e indicadores
-- ============================================================================
-- acha com ou sem acento, em maiúscula ou minúscula
create or replace function basalto.sem_acento(v text) returns text language sql immutable set search_path = '' as $$
  select translate(lower(coalesce(v, '')), 'áàâãäéèêëíìîïóòôõöúùûüçñ', 'aaaaaeeeeiiiiooooouuuucn') $$;
create or replace function basalto.f_buscar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q text := '%' || replace(replace(basalto.sem_acento(basalto.t(p, 'q')), '%', ''), '_', '\_') || '%'; e text := basalto.emp(); v_din boolean := basalto.ve_dinheiro(); v_ops boolean := basalto.tem('socia','operacao'); v_doc text := coalesce(basalto.digitos(basalto.t(p, 'q')), '');
begin
  if length(q) < 4 then return jsonb_build_object('achados', '[]'::jsonb); end if;
  return jsonb_build_object('achados', coalesce((select jsonb_agg(to_jsonb(z)) from (
    (select 'projeto' tipo, pr.codigo || ' ' || pr.nome titulo, coalesce(c.nome_fantasia, c.razao_social) detalhe, 'projetos/' || pr.codigo href from basalto.projetos pr left join basalto.clientes c on c.id = pr.cliente_id where pr.empresa = e and basalto.sem_acento(concat_ws(' ', pr.codigo, pr.nome, pr.codigo_externo, array_to_string(pr.apelidos, ' '), c.nome_fantasia, c.razao_social)) like q order by pr.codigo desc limit 8)
    union all (select 'cliente', coalesce(c.nome_fantasia, c.razao_social), c.grupo, 'clientes/' || c.id from basalto.clientes c where c.empresa = e and (basalto.sem_acento(concat_ws(' ', c.razao_social, c.nome_fantasia, c.grupo)) like q or (length(v_doc) > 5 and c.documento like v_doc || '%') or exists (select 1 from basalto.contatos k where k.cliente_id = c.id and basalto.sem_acento(k.nome) like q)) limit 6)
    union all (select 'oportunidade', o.codigo || ' ' || o.titulo, basalto.nome_dominio(e, 'estagio', o.estagio), 'comercial/' || o.codigo from basalto.oportunidades o where v_din and o.empresa = e and basalto.sem_acento(o.codigo || ' ' || o.titulo) like q order by o.numero desc limit 6)
    union all (select 'proposta', x.numero, o.titulo, 'propostas/' || x.numero from basalto.propostas x join basalto.oportunidades o on o.id = x.oportunidade_id where v_din and x.empresa = e and x.estado <> 'substituida' and basalto.sem_acento(x.numero || ' ' || o.titulo) like q order by x.criado_em desc limit 5)
    union all (select 'atividade', a.codigo || ' ' || a.titulo, replace(a.estado, '_', ' '), 'atividades/' || a.codigo from basalto.atividades a where a.empresa = e and not a.arquivada and basalto.sem_acento(a.codigo || ' ' || a.titulo) like q order by a.estado = 'concluida', a.criado_em desc limit 8)
    union all (select 'processo', coalesce(ps.protocolo, ps.assunto), g.nome, 'processos/' || ps.id from basalto.processos ps join basalto.orgaos g on g.id = ps.orgao_id where v_ops and ps.empresa = e and basalto.sem_acento(concat_ws(' ', ps.protocolo, g.nome)) like q limit 5)
    union all (select 'chamado', h.codigo || ' ' || h.titulo, replace(h.estado, '_', ' '), 'chamados/' || h.codigo from basalto.chamados h where v_ops and h.empresa = e and basalto.sem_acento(h.codigo || ' ' || h.titulo) like q order by h.numero desc limit 6)
    union all (select 'norma', n.sigla, n.tema, 'conhecimento/normas' from basalto.normas n where n.empresa = e and basalto.sem_acento(concat_ws(' ', n.sigla, n.tema)) like q limit 4)) z), '[]'));
end $$;

create or replace function basalto.f_indicadores(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e text := basalto.emp(); h date := basalto.hoje(); v_de date := (date_trunc('month', h) - interval '5 months')::date;
begin
  return jsonb_build_object(
    'meses', (select jsonb_agg(jsonb_build_object('mes', m::date, 'recebido', (select coalesce(sum(valor), 0) from basalto.lancamentos where empresa = e and natureza = 'receita' and situacao = 'pago' and date_trunc('month', pago_em) = m), 'despesa', (select coalesce(sum(valor), 0) from basalto.lancamentos where empresa = e and natureza = 'despesa' and situacao = 'pago' and date_trunc('month', pago_em) = m),
        'propostas', (select count(distinct numero) from basalto.propostas where empresa = e and date_trunc('month', enviada_em) = m), 'aceitas', (select count(*) from basalto.propostas where empresa = e and date_trunc('month', aceita_em) = m), 'horas', (select round(coalesce(sum(minutos), 0) / 60.0, 1) from basalto.horas where empresa = e and date_trunc('month', dia) = m),
        'versoes', (select count(*) from basalto.versoes v join basalto.projetos pr on pr.id = v.projeto_id where pr.empresa = e and date_trunc('month', v.publicada_em) = m), 'chamados', (select count(*) from basalto.chamados where empresa = e and date_trunc('month', aberto_em) = m)) order by m) from generate_series(v_de, h, interval '1 month') m),
    'conversao', (select jsonb_build_object('enviadas', count(*), 'aceitas', count(*) filter (where ganhou), 'valor_medio', round(avg(total) filter (where ganhou), 2)) from (select o.id, bool_or(q.estado = 'aceita') ganhou, max(basalto.proposta_total(q.id)) total from basalto.oportunidades o join basalto.propostas q on q.oportunidade_id = o.id where o.empresa = e and q.enviada_em is not null group by o.id) z),
    'perdas', coalesce((select jsonb_agg(jsonb_build_object('motivo', motivo_perda, 'n', n) order by n desc) from (select motivo_perda, count(*) n from basalto.oportunidades where empresa = e and estagio = 'perdida' group by 1) z), '[]'),
    'relogio', coalesce((select jsonb_object_agg(situacao, dias) from (select s.situacao, round(sum(extract(epoch from coalesce(s.ate, now()) - s.desde)) / 86400.0) dias from basalto.projeto_situacoes s join basalto.projetos pr on pr.id = s.projeto_id where pr.empresa = e and s.situacao not in ('concluido','cancelado') group by 1) z), '{}'),
    'horas_tipo', coalesce((select jsonb_agg(jsonb_build_object('tipo', basalto.nome_dominio(e, 'hora', tipo), 'horas', horas) order by horas desc) from (select tipo, round(sum(minutos) / 60.0, 1) horas from basalto.horas where empresa = e and dia >= v_de group by 1) z), '[]'),
    'prazos', (select jsonb_build_object('entregues', count(*), 'no_prazo', count(*) filter (where (tap ->> 'entregue_em')::date <= prazo_contratual)) from basalto.projetos where empresa = e and tap ->> 'entregue_em' is not null and prazo_contratual is not null),
    'exigencias', case when e = 'vitalis' then coalesce((select jsonb_agg(to_jsonb(z)) from (select g.nome orgao, count(distinct ps.id) processos, count(distinct pa.id) filter (where pa.resultado in ('exigencia','indeferido')) ciclos, count(x.id) itens, count(x.id) filter (where x.classe = 'reincidente') reincidentes, round(avg(pa.emitido_em - ps.protocolado_em)) dias
        from basalto.processos ps join basalto.orgaos g on g.id = ps.orgao_id left join basalto.pareceres pa on pa.processo_id = ps.id left join basalto.exigencias x on x.parecer_id = pa.id where ps.empresa = e group by g.nome order by itens desc) z), '[]') end,
    'chamados', case when e = 'basalto' then (select jsonb_build_object('resolvidos', count(*) filter (where resolvido_em is not null), 'no_prazo', count(*) filter (where resolvido_em <= resolver_ate), 'horas_media', round(avg(extract(epoch from resolvido_em - aberto_em) / 3600)::numeric, 1), 'defeitos', count(*) filter (where tipo in ('defeito','incidente'))) from basalto.chamados where empresa = e) end);
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('caixa','leitura','{socia,operacao,financeiro}'), ('caixa_adiar','escrita','{socia,operacao,financeiro}'), ('inicio','leitura','{socia,operacao,financeiro}'), ('mensagens','leitura','{socia,operacao}'), ('mensagem_preparar','escrita','{socia,operacao}'), ('mensagem_salvar','escrita','{socia,operacao}'),
  ('mensagem_decidir','humano','{socia}'), ('comunicacao_registrar','escrita','{socia,operacao}'), ('rotina_rodar','humano','{socia}'), ('buscar','leitura','{socia,operacao,financeiro}'), ('indicadores','leitura','{socia,financeiro}');
