-- ============================================================================
-- 0006 · CONFERÊNCIA E PROCESSOS NOS ÓRGÃOS
-- ============================================================================
create or replace function basalto.conferencia_placar(p uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('total', count(*), 'atende', count(*) filter (where resposta = 'atende'), 'nao_atende', count(*) filter (where resposta = 'nao_atende'), 'nao_se_aplica', count(*) filter (where resposta = 'nao_se_aplica'),
    'nao_conferi', count(*) filter (where resposta = 'nao_conferi'), 'travando', count(*) filter (where bloqueia and resposta in ('nao_conferi','nao_atende'))) from basalto.conferencia_respostas where conferencia_id = p $$;
create or replace function basalto.f_conferencia(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conferencias;
begin
  select * into c from basalto.conferencias where id = basalto.u(p, 'id') and empresa = basalto.emp();
  if not found then perform basalto.recusa('Conferência não encontrada.'); end if;
  return jsonb_build_object('conferencia', to_jsonb(c) || jsonb_build_object('concluida_por_nome', basalto.nome_de(c.concluida_por), 'placar', basalto.conferencia_placar(c.id)), 'projeto', (select jsonb_build_object('codigo', codigo, 'nome', nome) from basalto.projetos where id = c.projeto_id),
    'versao', (select numero from basalto.versoes where id = c.versao_id),
    'itens', coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object('atividade', (select codigo from basalto.atividades where id = r.atividade_id)) order by r.ordem) from basalto.conferencia_respostas r where r.conferencia_id = c.id), '[]'));
end $$;
-- a conferência copia os itens vigentes: mudar o checklist depois não muda o que já foi conferido
create or replace function basalto.f_conferencia_abrir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_id uuid; v_m text := basalto.t(p, 'momento'); v_org uuid; v_proc uuid := basalto.u(p, 'processo_id'); v_ver uuid := basalto.u(p, 'versao_id');
begin
  if v_proc is not null then select orgao_id into v_org from basalto.processos where id = v_proc and projeto_id = pr.id; if not found then perform basalto.recusa('Processo de outro projeto.'); end if; end if;
  if v_ver is not null and not exists (select 1 from basalto.versoes where id = v_ver and projeto_id = pr.id) then perform basalto.recusa('Versão de outro projeto.'); end if;
  select id into v_id from basalto.conferencias where projeto_id = pr.id and momento = v_m and processo_id is not distinct from v_proc and versao_id is not distinct from v_ver and concluida_em is null limit 1;
  if v_id is not null then return jsonb_build_object('id', v_id); end if;
  insert into basalto.conferencias (empresa, projeto_id, processo_id, versao_id, momento) values (pr.empresa, pr.id, v_proc, v_ver, v_m) returning id into v_id;
  insert into basalto.conferencia_respostas (conferencia_id, item_id, ordem, texto, norma, bloqueia)
    select v_id, i.id, row_number() over (order by i.tipologia nulls first, i.orgao_id nulls first, i.ordem), i.texto, n.sigla, i.bloqueia from basalto.checklist_itens i left join basalto.normas n on n.id = i.norma_id
    where i.empresa = pr.empresa and i.momento = v_m and i.estado = 'ativo' and (i.tipologia is null or i.tipologia = pr.tipologia) and (i.orgao_id is null or i.orgao_id = v_org);
  if not found then perform basalto.recusa('Não há itens de checklist ativos para este momento. Cadastre em Conhecimento.'); end if;
  perform basalto.registrar('conferencia.abrir', 'projeto', pr.codigo, 'Conferência aberta: ' || basalto.nome_dominio(pr.empresa, 'momento', v_m)); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_conferencia_responder(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r basalto.conferencia_respostas; c basalto.conferencias; v text := basalto.t(p, 'resposta'); a basalto.atividades; pr basalto.projetos;
begin
  select x.* into r from basalto.conferencia_respostas x join basalto.conferencias y on y.id = x.conferencia_id where x.id = basalto.u(p, 'id') and y.empresa = basalto.emp() for update of x;
  if not found then perform basalto.recusa('Item não encontrado.'); end if;
  select * into c from basalto.conferencias where id = r.conferencia_id;
  if c.concluida_em is not null then perform basalto.recusa('Conferência concluída não muda. Abra outra.'); end if;
  if v = 'nao_se_aplica' and coalesce(basalto.t(p, 'evidencia'), r.evidencia) is null then perform basalto.recusa('Diga por que não se aplica.', 'evidencia'); end if;
  if v = 'nao_atende' and r.atividade_id is null then                                                                      -- RF-082
    select * into pr from basalto.projetos where id = c.projeto_id;
    a := basalto.atividade_criar('Corrigir: ' || r.texto, jsonb_build_object('projeto_id', pr.id, 'responsavel', pr.responsavel, 'origem_tipo', 'conferencia', 'origem_id', r.id, 'descricao', basalto.t(p, 'evidencia')));
  elsif v in ('atende','nao_se_aplica') then perform basalto.atividades_resolver('conferencia', r.id); end if;
  update basalto.conferencia_respostas set resposta = v, evidencia = coalesce(basalto.t(p, 'evidencia'), evidencia), atividade_id = coalesce(a.id, atividade_id), registro = basalto.eu(), em = now() where id = r.id;
  return jsonb_build_object('atividade', a.codigo, 'placar', basalto.conferencia_placar(c.id));
end $$;
-- Ato humano: concluir a conferência
create or replace function basalto.f_conferencia_concluir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.conferencias; v jsonb;
begin
  select * into c from basalto.conferencias where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
  if not found or c.concluida_em is not null then perform basalto.recusa('Conferência não encontrada ou já concluída.'); end if;
  v := basalto.conferencia_placar(c.id);
  if (v ->> 'travando')::int > 0 then perform basalto.recusa(format('%s itens que bloqueiam ainda não atendem.', v ->> 'travando')); end if;
  if (v ->> 'nao_conferi')::int > 0 then perform basalto.recusa(format('Faltam %s itens por conferir.', v ->> 'nao_conferi')); end if;
  update basalto.conferencias set concluida_em = now(), concluida_por = basalto.eu() where id = c.id;
  perform basalto.registrar('conferencia.concluir', 'projeto', (select codigo from basalto.projetos where id = c.projeto_id), 'Conferência concluída: ' || basalto.nome_dominio(c.empresa, 'momento', c.momento)); return '{}';
end $$;

-- ============================================================================
-- Processos
-- ============================================================================
create or replace function basalto.processo_resumo(x basalto.processos) returns jsonb language sql stable security definer set search_path = '' as $$
  select to_jsonb(x) || jsonb_build_object('orgao', g.nome, 'portal_url', g.portal_url, 'projeto', pr.codigo, 'projeto_nome', pr.nome, 'cliente', coalesce(c.nome_fantasia, c.razao_social), 'impedimento', g.impedimento,
    'consultar_em', case when x.estado in ('protocolado','em_analise') then coalesce(x.ultima_consulta, x.protocolado_em, x.criado_em::date) + x.consultar_a_cada_dias end,
    'silencio_dias', case when x.estado in ('protocolado','em_analise') then basalto.hoje() - greatest(x.protocolado_em, (select max(em) from basalto.processo_consultas q where q.processo_id = x.id and q.novidade)) end, 'prazo_silencio', g.prazo_silencio_dias,
    'pareceres', (select count(*) from basalto.pareceres pa where pa.processo_id = x.id),
    'exigencias', (select jsonb_build_object('total', count(*), 'abertas', count(*) filter (where e.estado not in ('atendida','aceita_pelo_orgao'))) from basalto.exigencias e join basalto.pareceres pa on pa.id = e.parecer_id where pa.processo_id = x.id))
  from basalto.orgaos g, basalto.projetos pr left join basalto.clientes c on c.id = pr.cliente_id where g.id = x.orgao_id and pr.id = x.projeto_id $$;
create or replace function basalto.f_processos(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('processos', coalesce((select jsonb_agg(basalto.processo_resumo(x) order by x.criado_em desc) from basalto.processos x where x.empresa = basalto.emp()), '[]')) $$;
create or replace function basalto.processo_de(p_id uuid) returns basalto.processos language plpgsql security definer set search_path = '' as $$
declare r basalto.processos;
begin select * into r from basalto.processos where id = p_id and empresa = basalto.emp() for update; if not found then perform basalto.recusa('Processo não encontrado neste ambiente.'); end if; return r; end $$;
create or replace function basalto.f_processo(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.processos := basalto.processo_de(basalto.u(p, 'id'));
begin
  return jsonb_build_object('processo', basalto.processo_resumo(x), 'orgao', (select to_jsonb(g) from basalto.orgaos g where g.id = x.orgao_id),
    'consultas', coalesce((select jsonb_agg(to_jsonb(q) || jsonb_build_object('quem', basalto.nome_de(q.registro)) order by q.em desc, q.id desc) from basalto.processo_consultas q where q.processo_id = x.id), '[]'),
    'pareceres', coalesce((select jsonb_agg(to_jsonb(pa) || jsonb_build_object('exigencias', coalesce((select jsonb_agg(to_jsonb(e) || jsonb_build_object('responsavel_nome', basalto.nome_de(e.responsavel), 'atividade', (select codigo from basalto.atividades where id = e.atividade_id)) order by e.ordem) from basalto.exigencias e where e.parecer_id = pa.id), '[]')) order by pa.emitido_em desc, pa.numero desc) from basalto.pareceres pa where pa.processo_id = x.id), '[]'),
    'pranchas', coalesce((select jsonb_agg(to_jsonb(f) order by f.folha) from basalto.pranchas f where f.projeto_id = x.projeto_id), '[]'),
    'conferencias', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'momento', c.momento, 'concluida_em', c.concluida_em, 'criado_em', c.criado_em, 'placar', basalto.conferencia_placar(c.id)) order by c.criado_em desc) from basalto.conferencias c where c.processo_id = x.id), '[]'),
    'estabelecimento', (select to_jsonb(e) from basalto.estabelecimentos e join basalto.projetos pr on pr.estabelecimento_id = e.id where pr.id = x.projeto_id), 'pacote', basalto.pacote_pendencias(x));
end $$;
-- o que falta para protocolar: vale na tela e vale no banco (RF-092)
create or replace function basalto.pacote_pendencias(x basalto.processos) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare r text[] := '{}'; v integer; v_f text;
begin
  select count(*), string_agg(folha, ', ' order by folha) into v, v_f from basalto.pranchas where projeto_id = x.projeto_id and estado not in ('pronta','protocolada');
  if v > 0 then r := r || format('%s da lista sem estar pronta: %s', case when v = 1 then '1 prancha' else v || ' pranchas' end, v_f); end if;
  if not exists (select 1 from basalto.pranchas where projeto_id = x.projeto_id) then r := r || 'A lista de pranchas está vazia'::text; end if;
  if not exists (select 1 from basalto.conferencias where processo_id = x.id and momento = 'pre_protocolo' and concluida_em is not null) then r := r || 'Conferência antes do protocolo não concluída'::text; end if;
  select count(*) into v from basalto.exigencias e join basalto.pareceres pa on pa.id = e.parecer_id where pa.processo_id = x.id and (e.caminho is null or e.resposta is null);
  if v > 0 then r := r || format('%s do parecer sem caminho ou sem resposta', case when v = 1 then '1 item' else v || ' itens' end); end if;
  return to_jsonb(r);
end $$;
create or replace function basalto.f_processo_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos; x basalto.processos; g basalto.orgaos;
begin
  select * into g from basalto.orgaos where id = basalto.u(p, 'orgao_id');
  if not found then perform basalto.recusa('Escolha o órgão.', 'orgao_id'); end if;
  if basalto.u(p, 'id') is null then
    pr := basalto.projeto_de(p);
    if pr.modalidade = 'consultoria' then perform basalto.recusa('Projeto de consultoria não tem protocolo em nome da Vitalis.'); end if;                                              -- RN-31
    if g.impedimento and not exists (select 1 from basalto.oportunidades o join basalto.propostas q on q.oportunidade_id = o.id where q.id = pr.proposta_id and o.orgao_id = g.id and o.impedimento = 'liberada_por_escrito') then
      perform basalto.recusa('Este órgão tem impedimento e não há liberação por escrito para este projeto.', 'orgao_id'); end if;
    insert into basalto.processos (empresa, projeto_id, orgao_id, assunto, consultar_a_cada_dias) values (pr.empresa, pr.id, g.id, coalesce(basalto.t(p, 'assunto'), 'Análise de projeto'), coalesce(basalto.i(p, 'consultar_a_cada_dias'), 7)) returning * into x;
    perform basalto.registrar('processo.preparar', 'projeto', pr.codigo, 'Processo aberto: ' || g.nome);
  else
    x := basalto.processo_de(basalto.u(p, 'id'));
    if x.estado <> 'preparacao' and g.id <> x.orgao_id then perform basalto.recusa('O órgão não muda depois do protocolo.'); end if;
    if g.impedimento and g.id <> x.orgao_id then perform basalto.recusa('Este órgão tem impedimento.', 'orgao_id'); end if;
    update basalto.processos set orgao_id = g.id, assunto = coalesce(basalto.t(p, 'assunto'), assunto), consultar_a_cada_dias = coalesce(basalto.i(p, 'consultar_a_cada_dias'), consultar_a_cada_dias), responde_ate = basalto.d(p, 'responde_ate') where id = x.id;
  end if;
  return jsonb_build_object('id', x.id);
end $$;
-- Ato humano: registrar o protocolo. O sistema não entra no portal do órgão (RN-41).
create or replace function basalto.f_processo_protocolar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.processos := basalto.processo_de(basalto.u(p, 'id')); v jsonb; pr basalto.projetos; v_dia date := coalesce(basalto.d(p, 'protocolado_em'), basalto.hoje());
begin
  if x.estado not in ('preparacao','com_exigencia') then perform basalto.recusa('Este processo já está com o órgão.'); end if;
  v := basalto.pacote_pendencias(x);
  if jsonb_array_length(v) > 0 then perform basalto.recusa('Ainda não dá para protocolar: ' || (select string_agg(z, '; ') from jsonb_array_elements_text(v) z) || '.'); end if;
  if coalesce(basalto.t(p, 'protocolo'), x.protocolo) is null then perform basalto.recusa('Informe o número do protocolo.', 'protocolo'); end if;
  if v_dia > basalto.hoje() then perform basalto.recusa('A data do protocolo não pode ser futura.', 'protocolado_em'); end if;
  update basalto.processos set protocolo = coalesce(basalto.t(p, 'protocolo'), protocolo), protocolado_em = v_dia, ultima_consulta = v_dia, estado = 'protocolado', responde_ate = null where id = x.id;
  update basalto.pareceres set respondido_em = v_dia where processo_id = x.id and respondido_em is null and resultado in ('exigencia','indeferido');
  update basalto.exigencias set estado = 'atendida' where estado in ('aberta','em_correcao','em_conferencia') and parecer_id in (select id from basalto.pareceres where processo_id = x.id);
  update basalto.pranchas set estado = 'protocolada' where projeto_id = x.projeto_id and estado = 'pronta';
  select * into pr from basalto.projetos where id = x.projeto_id for update;
  perform basalto.registrar('processo.protocolar', 'projeto', pr.codigo, 'Protocolado em ' || (select nome from basalto.orgaos where id = x.orgao_id) || ': ' || coalesce(basalto.t(p, 'protocolo'), x.protocolo));
  perform basalto.projeto_situar(pr, 'aguarda_orgao', null); perform basalto.gatilho_ocorreu(pr.id, 'protocolo');
  return '{}';
end $$;
create or replace function basalto.f_processo_consultado(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.processos := basalto.processo_de(basalto.u(p, 'id'));
begin
  if x.estado not in ('protocolado','em_analise') then perform basalto.recusa('Só se consulta processo que está com o órgão.'); end if;
  insert into basalto.processo_consultas (processo_id, canal, novidade, texto, registro) values (x.id, coalesce(basalto.t(p, 'canal'), 'portal'), basalto.b(p, 'novidade'), basalto.t(p, 'texto'), basalto.eu());
  update basalto.processos set ultima_consulta = basalto.hoje(), estado = case when basalto.b(p, 'em_analise') then 'em_analise' else estado end where id = x.id;
  perform basalto.registrar('processo.consultado', 'projeto', (select codigo from basalto.projetos where id = x.projeto_id), 'Consulta em ' || (select nome from basalto.orgaos where id = x.orgao_id) || case when basalto.b(p, 'novidade') then ': ' || coalesce(basalto.t(p, 'texto'), 'com novidade') else ': sem novidade' end);
  return '{}';
end $$;
-- parecer com os itens separados; "aprovado" exige o documento do órgão (RN-42)
create or replace function basalto.f_parecer_registrar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.processos := basalto.processo_de(basalto.u(p, 'processo_id')); v_res text := basalto.t(p, 'resultado'); pa uuid; z jsonb; k integer := 0; pr basalto.projetos; e uuid; a basalto.atividades; v_reinc boolean;
begin
  if x.estado not in ('protocolado','em_analise') then perform basalto.recusa('O parecer entra num processo que está com o órgão.'); end if;
  if v_res is null then perform basalto.recusa('Escolha o resultado.', 'resultado'); end if;
  if v_res in ('aprovado','aprovado_condicionado') and basalto.t(p, 'documento_ref') is null then perform basalto.recusa('Aprovado exige o documento do órgão: cole o link ou o número dele.', 'documento_ref'); end if;
  if v_res = 'exigencia' and coalesce(jsonb_array_length(p -> 'itens'), 0) = 0 then perform basalto.recusa('Separe os itens do parecer.', 'itens'); end if;
  select * into pr from basalto.projetos where id = x.projeto_id for update;
  insert into basalto.pareceres (processo_id, numero, resultado, emitido_em, documento_ref, protocolado_em) values (x.id, coalesce(basalto.t(p, 'numero'), (select (count(*) + 1)::text from basalto.pareceres where processo_id = x.id)), v_res, coalesce(basalto.d(p, 'emitido_em'), basalto.hoje()), basalto.t(p, 'documento_ref'), x.protocolado_em) returning id into pa;
  for z in select * from jsonb_array_elements(coalesce(p -> 'itens', '[]')) loop
    if basalto.t(z, 'texto') is null then continue; end if; k := k + 1;
    select exists (select 1 from basalto.exigencias y join basalto.pareceres q on q.id = y.parecer_id where q.processo_id = x.id and q.id <> pa and basalto.nome_limpo(y.texto) = basalto.nome_limpo(basalto.t(z, 'texto'))) into v_reinc;
    insert into basalto.exigencias (parecer_id, item, ordem, texto, norma_texto, classe, responsavel) values (pa, coalesce(basalto.t(z, 'item'), k::text), k, basalto.t(z, 'texto'), basalto.t(z, 'norma'), coalesce(basalto.t(z, 'classe'), case when v_reinc then 'reincidente' else 'nova' end), pr.responsavel) returning id into e;
    a := basalto.atividade_criar('Exigência ' || coalesce(basalto.t(z, 'item'), k::text) || ': ' || left(basalto.t(z, 'texto'), 180), jsonb_build_object('projeto_id', pr.id, 'responsavel', pr.responsavel, 'origem_tipo', 'exigencia', 'origem_id', e, 'prazo', basalto.d(p, 'responde_ate')));
    update basalto.exigencias set atividade_id = a.id where id = e;
  end loop;
  update basalto.processos set estado = case v_res when 'aprovado' then 'aprovado' when 'aprovado_condicionado' then 'aprovado' when 'indeferido' then 'com_exigencia' else 'com_exigencia' end, responde_ate = basalto.d(p, 'responde_ate'), ultima_consulta = basalto.hoje() where id = x.id;
  insert into basalto.processo_consultas (processo_id, novidade, texto, registro) values (x.id, true, 'Parecer: ' || replace(v_res, '_', ' '), basalto.eu());
  perform basalto.registrar('parecer.registrar', 'projeto', pr.codigo, 'Parecer ' || replace(v_res, '_', ' ') || case when k > 0 then ' com ' || k || ' itens' else '' end);
  perform basalto.projeto_situar(pr, 'em_andamento', null);
  if v_res in ('aprovado','aprovado_condicionado') then
    update basalto.pranchas set estado = 'protocolada' where projeto_id = pr.id and estado = 'pronta'; perform basalto.gatilho_ocorreu(pr.id, 'aprovacao');
    if (basalto.automacao_pode('aprovacao_prepara_entrega', pa::text)).chave is not null then
      perform basalto.atividade_criar('Montar o pacote de entrega', jsonb_build_object('projeto_id', pr.id, 'responsavel', pr.responsavel, 'prazo', basalto.soma_dias(basalto.hoje(), 3), 'origem_tipo', 'automacao', 'itens', '["Pranchas carimbadas na pasta 04_Entregas","Documento do órgão anexado","Saldo final cobrado","Mensagem de encerramento enviada"]'::jsonb)); end if;
  elsif (basalto.automacao_pode('parecer_avisa_cliente', pa::text)).chave is not null then
    perform basalto.mensagem_preparar('exigencia_recebida', jsonb_build_object('quantidade', k, 'lista_ou_nada', 'nada por enquanto', 'data', coalesce(basalto.fmt_d(basalto.d(p, 'responde_ate')), '')), jsonb_build_object('cliente_id', pr.cliente_id, 'projeto_id', pr.id, 'processo_id', x.id, 'papel_contato', 'andamento'), 'A-12');
  end if;
  return jsonb_build_object('id', pa, 'itens', k);
end $$;
create or replace function basalto.f_exigencia_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.exigencias; v_est text := basalto.t(p, 'estado'); v_proj uuid;
begin
  select x.* into e from basalto.exigencias x join basalto.pareceres pa on pa.id = x.parecer_id join basalto.processos ps on ps.id = pa.processo_id where x.id = basalto.u(p, 'id') and ps.empresa = basalto.emp() for update of x;
  if not found then perform basalto.recusa('Exigência não encontrada.'); end if;
  if v_est in ('em_conferencia','atendida') and (coalesce(basalto.t(p, 'caminho'), e.caminho) is null or coalesce(basalto.t(p, 'resposta'), e.resposta) is null) then perform basalto.recusa('Escolha o caminho e escreva a resposta.', 'resposta'); end if;
  update basalto.exigencias set classe = coalesce(basalto.t(p, 'classe'), classe), caminho = coalesce(basalto.t(p, 'caminho'), caminho), resposta = coalesce(basalto.t(p, 'resposta'), resposta), prancha = coalesce(basalto.t(p, 'prancha'), prancha), norma_texto = coalesce(basalto.t(p, 'norma_texto'), norma_texto),
    responsavel = coalesce(basalto.i(p, 'responsavel'), responsavel), causa_raiz = coalesce(basalto.t(p, 'causa_raiz'), causa_raiz), estado = coalesce(v_est, estado) where id = e.id;
  if v_est in ('em_conferencia','atendida') then perform basalto.atividades_resolver('exigencia', e.id); end if;
  if basalto.i(p, 'responsavel') is not null then update basalto.atividades set responsavel = basalto.i(p, 'responsavel') where id = e.atividade_id; end if;
  select ps.projeto_id into v_proj from basalto.pareceres pa join basalto.processos ps on ps.id = pa.processo_id where pa.id = e.parecer_id;
  perform basalto.toca_projeto(v_proj); perform basalto.registrar('exigencia.salvar', 'projeto', (select codigo from basalto.projetos where id = v_proj), 'Item ' || e.item || coalesce(': ' || v_est, ' atualizado'));
  return '{}';
end $$;
-- RF-085: a exigência vira sugestão de item permanente; a sócia aprova em Conhecimento
create or replace function basalto.f_exigencia_ensina(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e record; v uuid;
begin
  select x.id, x.texto, x.checklist_id, x.norma_id, pr.tipologia, ps.orgao_id, pr.codigo into e from basalto.exigencias x join basalto.pareceres pa on pa.id = x.parecer_id join basalto.processos ps on ps.id = pa.processo_id join basalto.projetos pr on pr.id = ps.projeto_id where x.id = basalto.u(p, 'id') and ps.empresa = basalto.emp();
  if not found then perform basalto.recusa('Exigência não encontrada.'); end if;
  if e.checklist_id is not null then perform basalto.recusa('Esta exigência já virou item do checklist.'); end if;
  insert into basalto.checklist_itens (empresa, tipologia, orgao_id, momento, ordem, texto, norma_id, origem, estado) values (basalto.emp(), e.tipologia, e.orgao_id, coalesce(basalto.t(p, 'momento'), 'desenho'), 900, coalesce(basalto.t(p, 'texto'), e.texto), e.norma_id, 'Exigência no projeto ' || e.codigo, 'sugerido') returning id into v;
  update basalto.exigencias set checklist_id = v where id = e.id; perform basalto.registrar('checklist.sugerir', 'checklist', v::text, coalesce(basalto.t(p, 'texto'), e.texto)); return jsonb_build_object('id', v);
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('conferencia','leitura','{socia,operacao}'), ('conferencia_abrir','escrita','{socia,operacao}'), ('conferencia_responder','humano','{socia,operacao}'), ('conferencia_concluir','humano','{socia,operacao}'),
  ('processos','leitura','{socia,operacao}'), ('processo','leitura','{socia,operacao}'), ('processo_salvar','escrita','{socia,operacao}'), ('processo_protocolar','humano','{socia}'), ('processo_consultado','escrita','{socia,operacao}'),
  ('parecer_registrar','escrita','{socia,operacao}'), ('exigencia_salvar','escrita','{socia,operacao}'), ('exigencia_ensina','escrita','{socia,operacao}');
