-- ============================================================================
-- 0009 · FINANCEIRO. O sistema registra e prepara: não movimenta dinheiro (RN-60).
-- Um só para as duas empresas: quem tem papel financeiro em qualquer uma vê e
-- cuida do todo. O resumo é por centro de custo.
-- ============================================================================
create or replace function basalto.resultado_projeto(p uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select to_jsonb(z) || jsonb_build_object('resultado', recebido - repasses - outras - imposto, 'por_hora', case when horas > 0 then round((recebido - repasses - outras - imposto) / horas, 2) end) from (
    select coalesce(sum(l.valor) filter (where l.natureza = 'receita' and l.situacao = 'pago'), 0) recebido, coalesce(sum(l.valor) filter (where l.natureza = 'receita' and l.situacao in ('previsto','a_vencer')), 0) a_receber,
      coalesce(sum(l.valor) filter (where l.natureza = 'despesa' and l.categoria = 'parceiro' and l.situacao = 'pago'), 0) repasses, coalesce(sum(l.valor) filter (where l.natureza = 'despesa' and l.categoria = 'parceiro' and l.situacao in ('previsto','a_vencer')), 0) repasses_a_pagar,
      coalesce(sum(l.valor) filter (where l.natureza = 'despesa' and l.categoria <> 'parceiro' and l.situacao = 'pago'), 0) outras,
      round(coalesce(sum(l.valor) filter (where l.natureza = 'receita' and l.situacao = 'pago' and not l.reembolsavel), 0) * coalesce((select (e.parametros ->> 'aliquota')::numeric from basalto.empresas e join basalto.projetos pr on pr.empresa = e.chave where pr.id = p), 0), 2) imposto,
      (select round(coalesce(sum(minutos), 0) / 60.0, 1) from basalto.horas where projeto_id = p) horas
    from basalto.lancamentos l where l.projeto_id = p) z $$;

create or replace function basalto.f_financeiro(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e text := basalto.emp(); v_cont boolean := not basalto.ve_dinheiro();
begin
  return jsonb_build_object('hoje', basalto.hoje(),
    'lancamentos', coalesce((select jsonb_agg(to_jsonb(x)) from (select l.id, l.empresa, l.centro_id, l.natureza, l.categoria, l.descricao, l.parcela, l.competencia, l.valor, l.vence_em, l.gatilho, l.liberado_em, l.cobrado_em, l.situacao, l.pago_em, l.reembolsavel, l.conciliacao, l.comprovante_ref, l.estorno_motivo, l.criado_em, pr.codigo projeto, pr.nome projeto_nome, coalesce(c.nome_fantasia, c.razao_social) cliente, l.cliente_id, k.nome parceiro,
        (select jsonb_build_object('id', n.id, 'estado', n.estado, 'numero', n.numero) from basalto.notas_fiscais n where n.lancamento_id = l.id and n.estado not in ('cancelada','substituida') order by n.criado_em desc limit 1) nota
      from basalto.lancamentos l left join basalto.projetos pr on pr.id = l.projeto_id left join basalto.clientes c on c.id = l.cliente_id left join basalto.projeto_parceiros z on z.id = l.projeto_parceiro_id left join basalto.parceiros k on k.id = z.parceiro_id
      where (not v_cont or l.situacao = 'pago') order by coalesce(l.pago_em, l.vence_em) nulls last, l.criado_em) x), '[]'),
    'notas', coalesce((select jsonb_agg(to_jsonb(n) || jsonb_build_object('cliente', coalesce(c.nome_fantasia, c.razao_social), 'projeto', pr.codigo) order by n.criado_em desc) from basalto.notas_fiscais n join basalto.clientes c on c.id = n.cliente_id left join basalto.projetos pr on pr.id = n.projeto_id where (not v_cont or n.estado in ('emitida','cancelada','substituida'))), '[]'),
    'contratos', case when v_cont then '[]' else coalesce((select jsonb_agg(to_jsonb(k) || jsonb_build_object('cliente', coalesce(c.nome_fantasia, c.razao_social), 'projeto', pr.codigo, 'minutos_mes', (select coalesce(sum(h.minutos), 0) from basalto.horas h where h.projeto_id = k.projeto_id and date_trunc('month', h.dia) = date_trunc('month', basalto.hoje()))) order by not k.ativo, k.natureza desc, k.nome) from basalto.contratos k left join basalto.clientes c on c.id = k.cliente_id left join basalto.projetos pr on pr.id = k.projeto_id where true), '[]') end,
    'projetos', case when v_cont then '[]' else coalesce((select jsonb_agg(jsonb_build_object('codigo', pr.codigo, 'empresa', pr.empresa, 'nome', pr.nome, 'situacao', pr.situacao, 'resultado', basalto.resultado_projeto(pr.id)) order by pr.codigo desc) from basalto.projetos pr where exists (select 1 from basalto.lancamentos l where l.projeto_id = pr.id)), '[]') end,
    -- previsão de 90 dias: contratado é o que tem data; provável é o que espera um marco ou uma proposta (RF-126)
    'provavel', case when v_cont then null else jsonb_build_object('aguardando_marco', (select coalesce(sum(valor), 0) from basalto.lancamentos where natureza = 'receita' and situacao = 'previsto'), 'propostas', (select coalesce(sum(basalto.proposta_total(id)), 0) from basalto.propostas where estado in ('enviada','vista'))) end,
    'centros', coalesce((select jsonb_agg(to_jsonb(k) order by k.ordem, k.nome) from basalto.centros_custo k), '[]'),
    'categorias', (select jsonb_agg(jsonb_build_array(chave, nome) order by o, nome) from (select chave, min(nome) nome, min(ordem) o from basalto.dominios where tipo = 'categoria' and ativo group by chave) z),
    'aliquota', basalto.param('aliquota'));
end $$;

create or replace function basalto.lancamento_de(p_id uuid) returns basalto.lancamentos language plpgsql security definer set search_path = '' as $$
declare r basalto.lancamentos;
begin select * into r from basalto.lancamentos where id = p_id for update; if not found then perform basalto.recusa('Lançamento não encontrado.'); end if;
  -- o financeiro é um só: a trilha, a mensagem e a nota saem pela empresa de onde o valor veio
  perform set_config('basalto.empresa', r.empresa, true); return r; end $$;
create or replace function basalto.f_lancamento_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos; pr basalto.projetos;
begin
  if basalto.t(p, 'descricao') is null then perform basalto.recusa('Descreva o lançamento.', 'descricao'); end if;
  if coalesce(basalto.n(p, 'valor'), 0) <= 0 then perform basalto.recusa('Informe o valor.', 'valor'); end if;
  if basalto.d(p, 'vence_em') is null then perform basalto.recusa('Informe o vencimento.', 'vence_em'); end if;
  perform basalto.valida('categoria', basalto.t(p, 'categoria'), 'categoria'); perform basalto.cliente_no_ambiente(basalto.u(p, 'cliente_id'));
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); end if;
  if basalto.u(p, 'id') is null then
    insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, cliente_id, valor, vence_em, gatilho, liberado_em, situacao, reembolsavel, comprovante_ref, centro_id) values (basalto.emp(), coalesce(basalto.t(p, 'natureza'), 'despesa'), coalesce(basalto.t(p, 'categoria'), 'outros'), basalto.t(p, 'descricao'), pr.id, coalesce(basalto.u(p, 'cliente_id'), pr.cliente_id),
      basalto.n(p, 'valor'), basalto.d(p, 'vence_em'), 'data', now(), 'a_vencer', basalto.b(p, 'reembolsavel'), basalto.t(p, 'comprovante_ref'), coalesce(basalto.u(p, 'centro_id'), basalto.centro_padrao())) returning * into l;
  else
    l := basalto.lancamento_de(basalto.u(p, 'id'));
    if l.situacao not in ('previsto','a_vencer') then perform basalto.recusa('Lançamento pago ou cancelado não se edita.'); end if;
    if l.parcela is not null and l.valor <> basalto.n(p, 'valor') then perform basalto.recusa('O valor da parcela vem da proposta aceita. Mudança de valor vira aditivo.', 'valor'); end if;
    update basalto.lancamentos set descricao = basalto.t(p, 'descricao'), categoria = coalesce(basalto.t(p, 'categoria'), categoria), valor = basalto.n(p, 'valor'), vence_em = basalto.d(p, 'vence_em'), reembolsavel = basalto.b(p, 'reembolsavel'), comprovante_ref = basalto.t(p, 'comprovante_ref'), centro_id = coalesce(basalto.u(p, 'centro_id'), centro_id) where id = l.id;
  end if;
  perform basalto.registrar('lancamento.salvar', 'lancamento', l.id::text, basalto.t(p, 'descricao') || ' ' || basalto.fmt_rs(basalto.n(p, 'valor'))); return jsonb_build_object('id', l.id);
end $$;
-- o marco aconteceu fora do sistema: liberar a parcela na mão, com o motivo
create or replace function basalto.f_lancamento_liberar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'id'));
begin
  if l.situacao <> 'previsto' then perform basalto.recusa('Este valor já está liberado.'); end if;
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga qual marco aconteceu.', 'motivo'); end if;
  update basalto.lancamentos set situacao = 'a_vencer', liberado_em = now(), vence_em = coalesce(basalto.d(p, 'vence_em'), basalto.hoje() + coalesce((basalto.param('dias_para_pagar'))::text::integer, 5)) where id = l.id;
  perform basalto.registrar('lancamento.liberar', 'lancamento', l.id::text, l.descricao || ': ' || basalto.t(p, 'motivo')); return '{}';
end $$;
-- entrega do projeto: libera o que esperava por ela
create or replace function basalto.f_projeto_entregar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); n integer;
begin
  if basalto.t(p, 'como') is null then perform basalto.recusa('Diga o que foi entregue e por onde.', 'como'); end if;
  update basalto.projetos set tap = tap || jsonb_build_object('entregue_em', basalto.hoje(), 'entrega', basalto.t(p, 'como')), movido_em = now() where id = pr.id;
  n := basalto.gatilho_ocorreu(pr.id, 'entrega'); perform basalto.registrar('projeto.entrega', 'projeto', pr.codigo, 'Entrega registrada: ' || basalto.t(p, 'como')); return jsonb_build_object('liberados', n);
end $$;
create or replace function basalto.f_lancamento_cobrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'id')); v uuid; e basalto.empresas;
begin
  if l.natureza <> 'receita' or l.situacao <> 'a_vencer' then perform basalto.recusa('Só se cobra um valor a receber já liberado.'); end if;
  select * into e from basalto.empresas where chave = l.empresa;
  v := basalto.mensagem_preparar('parcela_liberada', jsonb_build_object('marco', l.descricao, 'valor', basalto.fmt_rs(l.valor), 'pix', coalesce(e.dados ->> 'pix', ''), 'vencimento', basalto.fmt_d(l.vence_em)), jsonb_build_object('cliente_id', l.cliente_id, 'projeto_id', l.projeto_id, 'papel_contato', 'cobranca'));
  if v is null then perform basalto.recusa('Não foi possível preparar: cliente sem contato autorizado.'); end if;
  update basalto.lancamentos set cobrado_em = now() where id = l.id; perform basalto.registrar('lancamento.cobrar', 'lancamento', l.id::text, 'Cobrança preparada: ' || l.descricao); return jsonb_build_object('mensagem_id', v);
end $$;
-- Ato humano: dar baixa
create or replace function basalto.f_lancamento_baixar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'id')); v_dia date := coalesce(basalto.d(p, 'pago_em'), basalto.hoje()); n integer := 0; pr basalto.projetos;
begin
  if l.situacao not in ('previsto','a_vencer') then perform basalto.recusa('Este lançamento já foi baixado ou cancelado.'); end if;
  if v_dia > basalto.hoje() then perform basalto.recusa('A data do pagamento não pode ser futura.', 'pago_em'); end if;
  update basalto.lancamentos set situacao = 'pago', pago_em = v_dia, liberado_em = coalesce(liberado_em, now()), comprovante_ref = coalesce(basalto.t(p, 'comprovante_ref'), comprovante_ref) where id = l.id;
  perform basalto.registrar('lancamento.baixar', 'lancamento', l.id::text, l.descricao || ' ' || basalto.fmt_rs(l.valor) || ' em ' || basalto.fmt_d(v_dia));
  if l.projeto_id is not null then
    select * into pr from basalto.projetos where id = l.projeto_id; perform basalto.registrar('parcela.paga', 'projeto', pr.codigo, l.descricao || ' ' || basalto.fmt_rs(l.valor));
    if l.natureza = 'receita' then
      update basalto.lancamentos set situacao = 'a_vencer', liberado_em = now(), vence_em = basalto.hoje() + 5 where projeto_id = l.projeto_id and natureza = 'despesa' and gatilho = 'recebimento_cliente' and situacao = 'previsto' and parcela is not distinct from l.parcela; get diagnostics n = row_count;        -- RF-124
      if l.parcela = 1 then update basalto.condicoes_inicio set cumprida_em = v_dia, como = 'Recebida em ' || basalto.fmt_d(v_dia) where projeto_id = l.projeto_id and chave = 'primeira_parcela' and cumprida_em is null; perform basalto.conferir_inicio(l.projeto_id); end if;
      if (basalto.automacao_pode('pagamento_agradece', l.id::text)).chave is not null then perform basalto.mensagem_preparar('pagamento_recebido', jsonb_build_object('valor', basalto.fmt_rs(l.valor), 'marco', l.descricao), jsonb_build_object('cliente_id', l.cliente_id, 'projeto_id', l.projeto_id, 'papel_contato', 'cobranca'), case basalto.emp() when 'vitalis' then 'A-14' else 'B-14' end); end if;
    end if;
  end if;
  return jsonb_build_object('repasses', n);
end $$;
create or replace function basalto.f_lancamento_estornar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'id'));
begin
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
  if l.situacao in ('previsto','a_vencer') then update basalto.lancamentos set situacao = 'cancelado', estorno_motivo = basalto.t(p, 'motivo') where id = l.id;
  elsif l.situacao = 'pago' then
    if exists (select 1 from basalto.notas_fiscais where lancamento_id = l.id and estado = 'emitida') then perform basalto.recusa('Há nota emitida para esta parcela. Cancele a nota antes de estornar.'); end if;
    update basalto.lancamentos set situacao = 'estornado', estorno_motivo = basalto.t(p, 'motivo') where id = l.id;
  else perform basalto.recusa('Este lançamento não pode ser estornado.'); end if;
  perform basalto.registrar('lancamento.estornar', 'lancamento', l.id::text, l.descricao || ': ' || basalto.t(p, 'motivo'), to_jsonb(l)); return '{}';
end $$;

-- ---------- nota fiscal, etapa 1: o sistema monta, a pessoa emite no portal ----------
create or replace function basalto.f_nota_preparar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'lancamento_id')); c basalto.clientes; n uuid; e basalto.empresas; v_est basalto.estabelecimentos;
begin
  if l.natureza <> 'receita' or l.reembolsavel then perform basalto.recusa('Nota de serviço só para receita de serviço.'); end if;
  select id into n from basalto.notas_fiscais where lancamento_id = l.id and estado not in ('cancelada','substituida','rejeitada');
  if n is not null then return jsonb_build_object('id', n, 'ja_existia', true); end if;                                     -- RN-70
  select * into c from basalto.clientes where id = l.cliente_id; if not found then perform basalto.recusa('O lançamento não tem cliente.'); end if;
  if c.documento is null then perform basalto.recusa('O cliente está sem CPF ou CNPJ. Preencha a ficha antes.'); end if;
  select * into e from basalto.empresas where chave = l.empresa; select x.* into v_est from basalto.estabelecimentos x join basalto.projetos pr on pr.estabelecimento_id = x.id where pr.id = l.projeto_id;
  insert into basalto.notas_fiscais (empresa, projeto_id, cliente_id, lancamento_id, chave_idempotencia, competencia, valor, codigo_servico, tomador, descricao)
  values (l.empresa, l.projeto_id, c.id, l.id, l.id::text || ':' || (select count(*) from basalto.notas_fiscais where lancamento_id = l.id), date_trunc('month', basalto.hoje())::date, l.valor, e.dados ->> 'codigo_servico', jsonb_build_object('nome', c.razao_social, 'documento', c.documento, 'municipio', v_est.municipio, 'uf', v_est.uf, 'documento_unidade', v_est.documento),
    coalesce(basalto.t(p, 'descricao'), 'Prestação de serviços: ' || l.descricao)) returning id into n;
  perform basalto.registrar('nota.preparar', 'nota', n::text, l.descricao || ' ' || basalto.fmt_rs(l.valor)); return jsonb_build_object('id', n);
end $$;
create or replace function basalto.nota_de(p_id uuid) returns basalto.notas_fiscais language plpgsql security definer set search_path = '' as $$
declare r basalto.notas_fiscais; begin select * into r from basalto.notas_fiscais where id = p_id for update; if not found then perform basalto.recusa('Nota não encontrada.'); end if; perform set_config('basalto.empresa', r.empresa, true); return r; end $$;
create or replace function basalto.f_nota_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare n basalto.notas_fiscais := basalto.nota_de(basalto.u(p, 'id')); v text := basalto.t(p, 'estado');
begin
  if v = 'aprovada' and n.estado in ('rascunho','rejeitada') then
    if not basalto.tem('socia') then perform basalto.recusa('Só a sócia aprova a nota.'); end if;
    if basalto.t(p, 'codigo_servico') is null and n.codigo_servico is null then perform basalto.recusa('Falta o código do serviço. Quem informa é a contadora.', 'codigo_servico'); end if;
    update basalto.notas_fiscais set estado = 'aprovada', aprovada_por = basalto.eu(), codigo_servico = coalesce(basalto.t(p, 'codigo_servico'), codigo_servico), descricao = coalesce(basalto.t(p, 'descricao'), descricao), motivo = null where id = n.id;
  elsif v = 'emitida' and n.estado = 'aprovada' then
    if basalto.t(p, 'numero') is null then perform basalto.recusa('Informe o número da nota emitida.', 'numero'); end if;
    update basalto.notas_fiscais set estado = 'emitida', numero = basalto.t(p, 'numero'), chave_acesso = basalto.t(p, 'chave_acesso'), arquivo_ref = basalto.t(p, 'arquivo_ref'), emitida_em = now() where id = n.id;
  elsif v = 'rejeitada' and n.estado = 'aprovada' then
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Cole a mensagem do emissor.', 'motivo'); end if;          -- RN-71
    update basalto.notas_fiscais set estado = 'rejeitada', motivo = basalto.t(p, 'motivo'), aprovada_por = null where id = n.id;
  elsif v = 'cancelada' and n.estado in ('rascunho','aprovada','emitida','rejeitada') then
    if not basalto.tem('socia') then perform basalto.recusa('Só a sócia cancela a nota.'); end if;
    if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
    update basalto.notas_fiscais set estado = 'cancelada', motivo = basalto.t(p, 'motivo') where id = n.id;
  else perform basalto.recusa('Esta nota não pode ir para esse estado agora.'); end if;
  perform basalto.registrar('nota.' || v, 'nota', n.id::text, n.descricao || coalesce(' nº ' || basalto.t(p, 'numero'), '') || coalesce(': ' || basalto.t(p, 'motivo'), '')); return '{}';
end $$;

-- ---------- contratos recorrentes ----------
create or replace function basalto.f_contrato_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); pr basalto.projetos;
begin
  if v_id is not null then perform set_config('basalto.empresa', coalesce((select empresa from basalto.contratos where id = v_id), basalto.emp()), true); end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome.', 'nome'); end if;
  if coalesce(basalto.n(p, 'valor'), 0) <= 0 then perform basalto.recusa('Informe o valor mensal.', 'valor'); end if;
  perform basalto.valida('categoria', basalto.t(p, 'categoria'), 'categoria'); perform basalto.cliente_no_ambiente(basalto.u(p, 'cliente_id'));
  if basalto.t(p, 'projeto') is not null then pr := basalto.projeto_de(p); end if;
  if v_id is null then insert into basalto.contratos (empresa, natureza, nome, categoria, valor, dia_vencimento, inicio) values (basalto.emp(), coalesce(basalto.t(p, 'natureza'), 'despesa'), basalto.t(p, 'nome'), coalesce(basalto.t(p, 'categoria'), 'outros'), basalto.n(p, 'valor'), coalesce(basalto.i(p, 'dia_vencimento'), 10), coalesce(basalto.d(p, 'inicio'), basalto.hoje())) returning id into v_id; end if;
  update basalto.contratos set centro_id = coalesce(basalto.u(p, 'centro_id'), centro_id), nome = basalto.t(p, 'nome'), categoria = coalesce(basalto.t(p, 'categoria'), categoria), valor = basalto.n(p, 'valor'), dia_vencimento = coalesce(basalto.i(p, 'dia_vencimento'), dia_vencimento), horas_mes = basalto.n(p, 'horas_mes'), cliente_id = coalesce(basalto.u(p, 'cliente_id'), pr.cliente_id), projeto_id = pr.id, inicio = coalesce(basalto.d(p, 'inicio'), inicio), fim = basalto.d(p, 'fim'), ativo = basalto.b(p, 'ativo', true)
  where id = v_id; if not found then perform basalto.recusa('Contrato não encontrado.'); end if;
  perform basalto.contratos_gerar(); perform basalto.registrar('contrato.salvar', 'contrato', v_id::text, basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;
-- a mensalidade do mês nasce uma vez só: a chave é contrato + competência
create or replace function basalto.contratos_gerar() returns integer language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  insert into basalto.lancamentos (empresa, natureza, categoria, descricao, projeto_id, cliente_id, contrato_id, competencia, valor, vence_em, gatilho, liberado_em, situacao, centro_id)
  select k.empresa, k.natureza, k.categoria, k.nome || ' · ' || to_char(m, 'MM/YYYY'), k.projeto_id, k.cliente_id, k.id, m, k.valor, m + (k.dia_vencimento - 1), 'data', now(), 'a_vencer', k.centro_id from basalto.contratos k cross join (select date_trunc('month', basalto.hoje())::date m) z
  where k.empresa = basalto.emp() and k.ativo and k.inicio <= m + (k.dia_vencimento - 1) and (k.fim is null or k.fim >= m) on conflict (contrato_id, competencia) where contrato_id is not null do nothing;
  get diagnostics n = row_count; return n;
end $$;

-- ---------- centros de custo ----------
create or replace function basalto.f_centro_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); v_ativo boolean := basalto.b(p, 'ativo', true); v_cod text := upper(basalto.t(p, 'codigo'));
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome ao centro de custo.', 'nome'); end if;
  if v_cod is null or v_cod !~ '^[A-Z0-9][A-Z0-9-]{1,11}$' then perform basalto.recusa('Use de 2 a 12 letras, números ou traço.', 'codigo'); end if;
  if exists (select 1 from basalto.centros_custo where (codigo = v_cod or lower(nome) = lower(basalto.t(p, 'nome'))) and id is distinct from v_id) then perform basalto.recusa('Já existe um centro de custo com este nome ou código.', 'nome'); end if;
  if v_id is not null and not v_ativo and not exists (select 1 from basalto.centros_custo where ativo and id <> v_id) then perform basalto.recusa('É o único centro de custo ativo. Crie outro antes.', 'ativo'); end if;
  if v_id is null then insert into basalto.centros_custo (codigo, nome, ordem) values (v_cod, basalto.t(p, 'nome'), (select coalesce(max(ordem), 0) + 1 from basalto.centros_custo)) returning id into v_id;
  else update basalto.centros_custo set codigo = v_cod, nome = basalto.t(p, 'nome'), ativo = v_ativo where id = v_id; if not found then perform basalto.recusa('Centro de custo não encontrado.'); end if; end if;
  perform basalto.registrar('centro.salvar', 'centro', v_id::text, v_cod || ' ' || basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;

-- ---------- conciliação: o extrato é lido no navegador; aqui só a sugestão (RF-123) ----------
create or replace function basalto.f_conciliar_sugerir(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('linhas', coalesce(jsonb_agg(x.linha || jsonb_build_object('sugestoes', coalesce((select jsonb_agg(to_jsonb(s)) from (
      select l.id, l.descricao, l.valor, coalesce(l.pago_em, l.vence_em) dia, l.situacao, coalesce(c.nome_fantasia, c.razao_social) cliente from basalto.lancamentos l left join basalto.clientes c on c.id = l.cliente_id
      where l.conciliacao = 'pendente' and l.situacao in ('previsto','a_vencer','pago') and l.valor = abs((x.linha ->> 'valor')::numeric) and l.natureza = case when (x.linha ->> 'valor')::numeric > 0 then 'receita' else 'despesa' end
      order by abs(coalesce(l.pago_em, l.vence_em, basalto.hoje()) - (x.linha ->> 'data')::date) limit 3) s), '[]')) order by x.n), '[]'))
  from jsonb_array_elements(coalesce(p -> 'linhas', '[]')) with ordinality x(linha, n) where x.n <= 400 $$;
create or replace function basalto.f_conciliar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.lancamentos := basalto.lancamento_de(basalto.u(p, 'id'));
begin
  if l.situacao in ('previsto','a_vencer') then perform basalto.f_lancamento_baixar(jsonb_build_object('id', l.id, 'pago_em', p ->> 'data', 'comprovante_ref', p ->> 'referencia')); end if;
  update basalto.lancamentos set conciliacao = 'conciliado', comprovante_ref = coalesce(comprovante_ref, basalto.t(p, 'referencia')) where id = l.id; perform basalto.registrar('lancamento.conciliar', 'lancamento', l.id::text, l.descricao); return '{}';
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('financeiro','leitura','{socia,financeiro,contador}'), ('lancamento_salvar','escrita','{socia,financeiro}'), ('lancamento_liberar','humano','{socia,financeiro}'), ('projeto_entregar','humano','{socia}'), ('lancamento_cobrar','escrita','{socia,financeiro}'), ('lancamento_baixar','humano','{socia,financeiro}'),
  ('lancamento_estornar','humano','{socia}'), ('nota_preparar','escrita','{socia,financeiro}'), ('nota_mover','humano','{socia,financeiro}'), ('contrato_salvar','humano','{socia,financeiro}'), ('centro_salvar','humano','{socia,financeiro}'), ('conciliar_sugerir','leitura','{socia,financeiro}'), ('conciliar','humano','{socia,financeiro}');
