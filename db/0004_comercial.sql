-- ============================================================================
-- 0004 · CLIENTES E COMERCIAL
-- ============================================================================
create or replace function basalto.f_clientes(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('clientes', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select c.id, c.razao_social, c.nome_fantasia, c.documento, c.grupo, c.papel, c.situacao, c.canal_preferido, c.origem, c.criado_em,
      (select count(*) from basalto.projetos pr where pr.cliente_id = c.id and pr.situacao not in ('concluido','cancelado')) projetos_ativos,
      (select count(*) from basalto.projetos pr where pr.cliente_id = c.id) projetos,
      (select count(*) from basalto.estabelecimentos e where e.cliente_id = c.id) unidades,
      (select k.nome from basalto.contatos k where k.cliente_id = c.id order by k.decide desc, k.nome limit 1) contato,
      (select max(m.ocorreu_em) from basalto.comunicacoes m where m.cliente_id = c.id and m.estado in ('enviada','registrada')) ultimo_contato
    from basalto.clientes c where c.empresa = basalto.emp() order by coalesce(c.nome_fantasia, c.razao_social)) x), '[]'::jsonb)) $$;

create or replace function basalto.f_cliente(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.clientes; v_din boolean := basalto.ve_dinheiro();
begin
  select * into c from basalto.clientes where id = basalto.u(p, 'id') and empresa = basalto.emp();
  if not found then perform basalto.recusa('Cliente não encontrado neste ambiente.'); end if;
  return jsonb_build_object('cliente', to_jsonb(c) - 'dados_fiscais' || case when v_din then jsonb_build_object('dados_fiscais', c.dados_fiscais) else '{}' end,
    'indicado_por', (select coalesce(nome_fantasia, razao_social) from basalto.clientes where id = c.indicado_por),
    'contatos', coalesce((select jsonb_agg(to_jsonb(x) order by x.decide desc, x.nome) from basalto.contatos x where x.cliente_id = c.id), '[]'),
    'estabelecimentos', coalesce((select jsonb_agg(to_jsonb(x) order by x.nome) from basalto.estabelecimentos x where x.cliente_id = c.id), '[]'),
    'projetos', coalesce((select jsonb_agg(jsonb_build_object('codigo', x.codigo, 'nome', x.nome, 'fase', x.fase, 'situacao', x.situacao, 'criado_em', x.criado_em) order by x.codigo desc) from basalto.projetos x where x.cliente_id = c.id), '[]'),
    'oportunidades', case when v_din then coalesce((select jsonb_agg(jsonb_build_object('codigo', x.codigo, 'titulo', x.titulo, 'estagio', x.estagio, 'criado_em', x.criado_em) order by x.numero desc) from basalto.oportunidades x where x.cliente_id = c.id), '[]') else '[]' end,
    'comunicacoes', coalesce((select jsonb_agg(to_jsonb(x)) from (select m.id, m.canal, m.direcao, m.assunto, m.corpo, m.estado, m.ocorreu_em, basalto.nome_de(m.registro) quem from basalto.comunicacoes m where m.cliente_id = c.id order by m.ocorreu_em desc limit 40) x), '[]'),
    'dinheiro', case when v_din then (select jsonb_build_object('recebido', coalesce(sum(valor) filter (where situacao = 'pago'), 0), 'a_receber', coalesce(sum(valor) filter (where situacao in ('previsto','a_vencer')), 0))
      from basalto.lancamentos where cliente_id = c.id and natureza = 'receita') end);
end $$;

create or replace function basalto.f_cliente_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.clientes; v_antes jsonb;
begin
  if basalto.t(p, 'razao_social') is null then perform basalto.recusa('Informe o nome ou a razão social.', 'razao_social'); end if;
  if basalto.u(p, 'id') is null then
    insert into basalto.clientes (empresa, razao_social, nome_fantasia, documento, grupo, papel, origem, canal_preferido, observacao, situacao, indicado_por)
    values (basalto.emp(), basalto.t(p, 'razao_social'), basalto.t(p, 'nome_fantasia'), basalto.digitos(basalto.t(p, 'documento')), basalto.t(p, 'grupo'), coalesce(basalto.t(p, 'papel'), 'final'),
      basalto.t(p, 'origem'), basalto.t(p, 'canal_preferido'), basalto.t(p, 'observacao'), coalesce(basalto.t(p, 'situacao'), 'prospect'), basalto.u(p, 'indicado_por')) returning * into c;
    if basalto.t(p, 'contato_nome') is not null then
      insert into basalto.contatos (cliente_id, nome, funcao, email, telefone, decide, fornece_documento, recebe_andamento, recebe_cobranca)
      values (c.id, basalto.t(p, 'contato_nome'), basalto.t(p, 'contato_funcao'), basalto.t(p, 'contato_email'), basalto.t(p, 'contato_telefone'), true, true, true, true);
    end if;
    perform basalto.registrar('cliente.criar', 'cliente', c.id::text, c.razao_social);
  else
    select * into c from basalto.clientes where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
    if not found then perform basalto.recusa('Cliente não encontrado neste ambiente.'); end if;
    v_antes := to_jsonb(c);
    update basalto.clientes set razao_social = basalto.t(p, 'razao_social'), nome_fantasia = basalto.t(p, 'nome_fantasia'), documento = basalto.digitos(basalto.t(p, 'documento')),
      grupo = basalto.t(p, 'grupo'), papel = coalesce(basalto.t(p, 'papel'), papel), origem = basalto.t(p, 'origem'), canal_preferido = basalto.t(p, 'canal_preferido'),
      observacao = basalto.t(p, 'observacao'), situacao = coalesce(basalto.t(p, 'situacao'), situacao), indicado_por = basalto.u(p, 'indicado_por') where id = c.id returning * into c;
    perform basalto.registrar('cliente.salvar', 'cliente', c.id::text, c.razao_social, v_antes, to_jsonb(c));
  end if;
  return jsonb_build_object('id', c.id);
end $$;

create or replace function basalto.f_contato_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); v_cli uuid := basalto.u(p, 'cliente_id');
begin
  perform basalto.cliente_no_ambiente(v_cli);
  if v_cli is null then perform basalto.recusa('Escolha o cliente.', 'cliente_id'); end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Informe o nome do contato.', 'nome'); end if;
  if basalto.b(p, 'remover') then
    delete from basalto.contatos where id = v_id and cliente_id = v_cli; perform basalto.registrar('contato.remover', 'cliente', v_cli::text, basalto.t(p, 'nome')); return '{}';
  end if;
  if v_id is null then insert into basalto.contatos (cliente_id, nome) values (v_cli, basalto.t(p, 'nome')) returning id into v_id; end if;
  update basalto.contatos set nome = basalto.t(p, 'nome'), funcao = basalto.t(p, 'funcao'), email = basalto.t(p, 'email'), telefone = basalto.t(p, 'telefone'), observacao = basalto.t(p, 'observacao'),
    decide = basalto.b(p, 'decide'), fornece_documento = basalto.b(p, 'fornece_documento'), recebe_andamento = basalto.b(p, 'recebe_andamento'), recebe_cobranca = basalto.b(p, 'recebe_cobranca')
  where id = v_id and cliente_id = v_cli;
  perform basalto.registrar('contato.salvar', 'cliente', v_cli::text, basalto.t(p, 'nome'));
  return jsonb_build_object('id', v_id);
end $$;

create or replace function basalto.f_estabelecimento_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid := basalto.u(p, 'id'); v_cli uuid := basalto.u(p, 'cliente_id');
begin
  perform basalto.cliente_no_ambiente(v_cli);
  if v_cli is null then perform basalto.recusa('Escolha o cliente.', 'cliente_id'); end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Informe o nome da unidade.', 'nome'); end if;
  if basalto.t(p, 'municipio') is null then perform basalto.recusa('Informe o município.', 'municipio'); end if;
  if v_id is null then
    insert into basalto.estabelecimentos (cliente_id, nome, municipio, uf) values (v_cli, basalto.t(p, 'nome'), basalto.t(p, 'municipio'), upper(coalesce(basalto.t(p, 'uf'), 'MG'))) returning id into v_id;
  end if;
  update basalto.estabelecimentos set nome = basalto.t(p, 'nome'), documento = basalto.digitos(basalto.t(p, 'documento')), tipologia = basalto.t(p, 'tipologia'), cnaes = basalto.lista(p, 'cnaes'),
    endereco = basalto.t(p, 'endereco'), municipio = basalto.t(p, 'municipio'), uf = upper(coalesce(basalto.t(p, 'uf'), 'MG')), area_m2 = basalto.n(p, 'area_m2'),
    situacao_imovel = basalto.t(p, 'situacao_imovel'), licenca_vence_em = basalto.d(p, 'licenca_vence_em') where id = v_id and cliente_id = v_cli;
  perform basalto.registrar('estabelecimento.salvar', 'cliente', v_cli::text, basalto.t(p, 'nome'));
  return jsonb_build_object('id', v_id);
end $$;

-- ============================================================================
-- Funil
-- ============================================================================
create or replace function basalto.proposta_total(p_id uuid) returns numeric language sql stable security definer set search_path = '' as $$
  select coalesce(sum(i.valor), 0) from basalto.proposta_itens i join basalto.propostas p on p.id = i.proposta_id
  where i.proposta_id = p_id and (i.tipo <> 'opcional' or coalesce(p.aceite -> 'opcionais', '[]'::jsonb) ? i.id::text) $$;

create or replace function basalto.f_comercial(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object(
    'oportunidades', coalesce((select jsonb_agg(to_jsonb(x)) from (
      select o.id, o.codigo, o.titulo, o.estagio, o.estagio_desde, o.valor_estimado, o.proximo_passo, o.proximo_em, o.impedimento, o.servicos, o.origem, o.motivo_perda, o.criado_em, o.tipologia, o.modalidade,
        o.responsavel, coalesce(c.nome_fantasia, c.razao_social) cliente, c.id cliente_id, g.nome orgao, e.municipio,
        (select jsonb_build_object('numero', q.numero, 'revisao', q.revisao, 'estado', q.estado, 'valida_ate', q.valida_ate, 'total', basalto.proposta_total(q.id)) from basalto.propostas q
          where q.oportunidade_id = o.id and q.estado <> 'substituida' order by (q.estado = 'aceita') desc, q.criado_em desc limit 1) proposta,
        (select codigo from basalto.projetos pr where pr.proposta_id in (select id from basalto.propostas where oportunidade_id = o.id) limit 1) projeto
      from basalto.oportunidades o join basalto.clientes c on c.id = o.cliente_id left join basalto.orgaos g on g.id = o.orgao_id left join basalto.estabelecimentos e on e.id = o.estabelecimento_id
      where o.empresa = basalto.emp() order by o.numero desc) x), '[]'),
    'propostas', coalesce((select jsonb_agg(to_jsonb(x)) from (
      select q.id, q.numero, q.revisao, q.estado, q.valida_ate, q.enviada_em, q.vista_em, q.aceita_em, q.criado_em, basalto.proposta_total(q.id) total, o.codigo oportunidade, o.titulo,
        coalesce(c.nome_fantasia, c.razao_social) cliente
      from basalto.propostas q join basalto.oportunidades o on o.id = q.oportunidade_id join basalto.clientes c on c.id = o.cliente_id where q.empresa = basalto.emp() order by q.criado_em desc) x), '[]')) $$;

create or replace function basalto.f_oportunidade(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades; c basalto.clientes;
begin
  select * into o from basalto.oportunidades x where x.empresa = basalto.emp() and (x.codigo = upper(basalto.t(p, 'codigo')) or x.id = basalto.u(p, 'id'));
  if not found then perform basalto.recusa('Oportunidade não encontrada neste ambiente.'); end if;
  select * into c from basalto.clientes where id = o.cliente_id;
  return jsonb_build_object('oportunidade', to_jsonb(o), 'cliente', jsonb_build_object('id', c.id, 'nome', coalesce(c.nome_fantasia, c.razao_social), 'razao_social', c.razao_social, 'documento', c.documento, 'canal', c.canal_preferido, 'situacao', c.situacao),
    'contatos', coalesce((select jsonb_agg(to_jsonb(x) order by x.decide desc, x.nome) from basalto.contatos x where x.cliente_id = c.id), '[]'),
    'estabelecimento', (select to_jsonb(e) from basalto.estabelecimentos e where e.id = o.estabelecimento_id),
    'orgao', (select jsonb_build_object('id', g.id, 'nome', g.nome, 'impedimento', g.impedimento, 'tipo', g.tipo, 'municipio', g.municipio) from basalto.orgaos g where g.id = o.orgao_id),
    'briefing', (select to_jsonb(b) from basalto.briefings b where b.oportunidade_id = o.id),
    'tipologia', (select jsonb_build_object('chave', t.chave, 'nome', t.nome, 'briefing', t.briefing, 'documentos', t.documentos) from basalto.tipologias t where t.chave = o.tipologia),
    'propostas', coalesce((select jsonb_agg(to_jsonb(x)) from (select q.id, q.numero, q.revisao, q.estado, q.valida_ate, q.enviada_em, q.vista_em, q.aceita_em, q.motivo_recusa, q.criado_em, basalto.proposta_total(q.id) total
      from basalto.propostas q where q.oportunidade_id = o.id order by q.criado_em desc) x), '[]'),
    'projeto', (select codigo from basalto.projetos where proposta_id in (select id from basalto.propostas where oportunidade_id = o.id) limit 1),
    'comunicacoes', coalesce((select jsonb_agg(to_jsonb(x)) from (select m.id, m.canal, m.direcao, m.assunto, m.corpo, m.estado, m.ocorreu_em, basalto.nome_de(m.registro) quem from basalto.comunicacoes m where m.oportunidade_id = o.id order by m.ocorreu_em desc limit 40) x), '[]'),
    'agenda', coalesce((select jsonb_agg(to_jsonb(x) order by x.dia desc) from basalto.agenda_itens x where x.oportunidade_id = o.id), '[]'),
    'links', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'tipo', l.tipo, 'expira_em', l.expira_em, 'usos', l.usos, 'ultimo_uso', l.ultimo_uso, 'revogado_em', l.revogado_em) order by l.criado_em desc) from basalto.links l
      where l.alvo_id = o.id or l.alvo_id in (select id from basalto.propostas where oportunidade_id = o.id)), '[]'),
    'trilha', coalesce((select jsonb_agg(to_jsonb(x)) from (select t.em, t.ator, t.acao, t.resumo from basalto.trilha t where t.objeto = 'oportunidade' and t.objeto_id = o.id::text order by t.id desc limit 30) x), '[]'));
end $$;

create or replace function basalto.f_oportunidade_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades; v_antes jsonb; v_cli uuid := basalto.u(p, 'cliente_id'); x text;
begin
  perform basalto.cliente_no_ambiente(v_cli);
  if basalto.t(p, 'titulo') is null then perform basalto.recusa('Diga em uma linha o que o cliente quer.', 'titulo'); end if;
  perform basalto.valida('modalidade', basalto.t(p, 'modalidade'), 'modalidade');
  foreach x in array basalto.lista(p, 'servicos') loop perform basalto.valida('servico', x, 'servicos'); end loop;
  perform basalto.membro_no_ambiente(basalto.i(p, 'responsavel'));
  if basalto.u(p, 'estabelecimento_id') is not null and not exists (select 1 from basalto.estabelecimentos where id = basalto.u(p, 'estabelecimento_id') and cliente_id = v_cli) then
    perform basalto.recusa('A unidade escolhida é de outro cliente.', 'estabelecimento_id'); end if;
  if basalto.u(p, 'id') is null then
    if v_cli is null then perform basalto.recusa('Escolha o cliente.', 'cliente_id'); end if;
    insert into basalto.oportunidades (empresa, numero, cliente_id, estabelecimento_id, orgao_id, tipologia, modalidade, titulo, servicos, origem, valor_estimado, proximo_passo, proximo_em, responsavel)
    values (basalto.emp(), basalto.proximo(basalto.emp(), 'oportunidade'), v_cli, basalto.u(p, 'estabelecimento_id'), basalto.u(p, 'orgao_id'), basalto.t(p, 'tipologia'), basalto.t(p, 'modalidade'), basalto.t(p, 'titulo'),
      basalto.lista(p, 'servicos'), basalto.t(p, 'origem'), basalto.n(p, 'valor_estimado'), basalto.t(p, 'proximo_passo'), basalto.d(p, 'proximo_em'), coalesce(basalto.i(p, 'responsavel'), basalto.eu())) returning * into o;
    insert into basalto.briefings (oportunidade_id, tipologia) values (o.id, o.tipologia);
    perform basalto.registrar('oportunidade.criar', 'oportunidade', o.id::text, o.codigo || ' ' || o.titulo);
  else
    o := basalto.oportunidade_de(basalto.u(p, 'id')); v_antes := to_jsonb(o);
    if o.orgao_id is distinct from basalto.u(p, 'orgao_id') and o.impedimento = 'liberada_por_escrito' then
      update basalto.oportunidades set impedimento = 'nao_avaliado', liberacao = null where id = o.id;                    -- a liberação valia para o outro órgão
    end if;
    update basalto.oportunidades set cliente_id = coalesce(v_cli, cliente_id), estabelecimento_id = basalto.u(p, 'estabelecimento_id'), orgao_id = basalto.u(p, 'orgao_id'), tipologia = basalto.t(p, 'tipologia'),
      modalidade = basalto.t(p, 'modalidade'), titulo = basalto.t(p, 'titulo'), servicos = basalto.lista(p, 'servicos'), origem = basalto.t(p, 'origem'), valor_estimado = basalto.n(p, 'valor_estimado'),
      proximo_passo = basalto.t(p, 'proximo_passo'), proximo_em = basalto.d(p, 'proximo_em'), responsavel = coalesce(basalto.i(p, 'responsavel'), responsavel) where id = o.id returning * into o;
    update basalto.briefings set tipologia = o.tipologia where oportunidade_id = o.id;
    perform basalto.registrar('oportunidade.salvar', 'oportunidade', o.id::text, o.codigo, v_antes, to_jsonb(o));
  end if;
  return jsonb_build_object('id', o.id, 'codigo', o.codigo, 'impedimento', o.impedimento);
end $$;

create or replace function basalto.f_oportunidade_mover(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades := basalto.oportunidade_de(basalto.u(p, 'id')); v text := basalto.t(p, 'estagio');
begin
  if v = 'ganha' then perform basalto.recusa('Uma oportunidade é ganha quando a proposta é aceita. Registre o aceite na proposta.'); end if;
  if v = 'proposta_enviada' and not exists (select 1 from basalto.propostas where oportunidade_id = o.id and estado in ('enviada','vista')) then
    perform basalto.recusa('Só chega aqui quando a proposta é enviada.'); end if;
  if o.estagio = 'ganha' then perform basalto.recusa('Oportunidade ganha não volta no funil.'); end if;
  if v = 'perdida' and basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo da perda.', 'motivo'); end if;
  update basalto.oportunidades set estagio = v, motivo_perda = case when v = 'perdida' then basalto.t(p, 'motivo') else null end,
    proximo_passo = coalesce(basalto.t(p, 'proximo_passo'), proximo_passo), proximo_em = coalesce(basalto.d(p, 'proximo_em'), proximo_em) where id = o.id;
  perform basalto.registrar('oportunidade.mover', 'oportunidade', o.id::text, o.codigo || ': ' || basalto.nome_dominio(o.empresa, 'estagio', o.estagio) || ' → ' || basalto.nome_dominio(o.empresa, 'estagio', v) || coalesce('. ' || basalto.t(p, 'motivo'), ''));
  return '{}';
end $$;

-- RN-04: só anda com a autorização escrita de quem pode autorizar. Ato humano.
create or replace function basalto.f_oportunidade_liberar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades := basalto.oportunidade_de(basalto.u(p, 'id'));
begin
  if o.impedimento <> 'impedida' then perform basalto.recusa('Esta oportunidade não está impedida.'); end if;
  if basalto.t(p, 'por') is null then perform basalto.recusa('Diga quem autorizou.', 'por'); end if;
  if basalto.t(p, 'documento') is null then perform basalto.recusa('Informe o documento que autoriza: número, data ou link.', 'documento'); end if;
  update basalto.oportunidades set impedimento = 'liberada_por_escrito',
    liberacao = jsonb_build_object('por', basalto.t(p, 'por'), 'documento', basalto.t(p, 'documento'), 'em', basalto.hoje(), 'registrado_por', basalto.eu()) where id = o.id;
  perform basalto.registrar('oportunidade.liberar', 'oportunidade', o.id::text, 'Impedimento liberado por escrito: ' || basalto.t(p, 'por'), null, jsonb_build_object('documento', basalto.t(p, 'documento')));
  return '{}';
end $$;

create or replace function basalto.f_briefing_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades := basalto.oportunidade_de(basalto.u(p, 'oportunidade_id'));
begin
  update basalto.briefings set respostas = respostas || coalesce(p -> 'respostas', '{}'), salvo_em = now(),
    concluido_em = case when basalto.b(p, 'concluir') then now() else concluido_em end where oportunidade_id = o.id;
  if o.estagio = 'nova' and o.impedimento <> 'impedida' then update basalto.oportunidades set estagio = 'briefing' where id = o.id; end if;
  perform basalto.registrar('briefing.salvar', 'oportunidade', o.id::text, 'Briefing ' || case when basalto.b(p, 'concluir') then 'concluído' else 'atualizado' end);
  return '{}';
end $$;

-- o código do link só aparece uma vez, para quem o criou
create or replace function basalto.link_criar(p_tipo text, p_alvo uuid, p_contato text, p_dias integer) returns text language plpgsql security definer set search_path = '' as $$
declare v text := basalto.segredo();
begin
  update basalto.links set revogado_em = now() where alvo_id = p_alvo and tipo = p_tipo and revogado_em is null;
  insert into basalto.links (empresa, tipo, alvo_id, token_hash, contato, expira_em, criado_por) values (basalto.emp(), p_tipo, p_alvo, basalto.resumo_de(v), p_contato, now() + make_interval(days => p_dias), basalto.eu());
  return v;
end $$;
create or replace function basalto.f_briefing_link(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades := basalto.oportunidade_de(basalto.u(p, 'oportunidade_id')); v text;
begin
  if o.impedimento = 'impedida' then perform basalto.recusa('Oportunidade impedida: não envie briefing antes da liberação por escrito.'); end if;
  if o.tipologia is null then perform basalto.recusa('Escolha o tipo antes de enviar o briefing: é ele que define as perguntas.', 'tipologia'); end if;
  v := basalto.link_criar('briefing', o.id, basalto.t(p, 'contato'), 30);
  update basalto.briefings set enviado_em = now() where oportunidade_id = o.id;
  if o.estagio = 'nova' then update basalto.oportunidades set estagio = 'briefing' where id = o.id; end if;
  perform basalto.registrar('briefing.link', 'oportunidade', o.id::text, 'Link do briefing criado, vale 30 dias');
  return jsonb_build_object('codigo', v, 'expira_em', now() + interval '30 days');
end $$;
create or replace function basalto.f_link_revogar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update basalto.links set revogado_em = now() where id = basalto.u(p, 'id') and empresa = basalto.emp() and revogado_em is null;
  if not found then perform basalto.recusa('Link não encontrado ou já encerrado.'); end if;
  perform basalto.registrar('link.revogar', 'link', p ->> 'id'); return '{}';
end $$;

-- ============================================================================
-- Propostas
-- ============================================================================
create or replace function basalto.f_proposta(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas; o basalto.oportunidades; c basalto.clientes; k basalto.proposta_custos;
begin
  select * into q from basalto.propostas x where x.empresa = basalto.emp() and (x.id = basalto.u(p, 'id') or (x.numero = upper(basalto.t(p, 'numero')) and (basalto.i(p, 'revisao') is null or x.revisao = basalto.i(p, 'revisao')))) order by x.revisao desc limit 1;
  if not found then perform basalto.recusa('Proposta não encontrada neste ambiente.'); end if;
  select * into o from basalto.oportunidades where id = q.oportunidade_id; select * into c from basalto.clientes where id = o.cliente_id;
  select * into k from basalto.proposta_custos where proposta_id = q.id;
  return jsonb_build_object('proposta', to_jsonb(q) || jsonb_build_object('total', basalto.proposta_total(q.id), 'aprovada_por_nome', basalto.nome_de(q.aprovada_por)),
    'itens', coalesce((select jsonb_agg(to_jsonb(i) order by i.ordem) from basalto.proposta_itens i where i.proposta_id = q.id), '[]'),
    'custos', case when k.proposta_id is not null then to_jsonb(k) end,
    'revisoes', (select jsonb_agg(jsonb_build_object('revisao', x.revisao, 'estado', x.estado, 'criado_em', x.criado_em) order by x.revisao) from basalto.propostas x where x.numero = q.numero),
    'oportunidade', jsonb_build_object('id', o.id, 'codigo', o.codigo, 'titulo', o.titulo, 'estagio', o.estagio, 'impedimento', o.impedimento, 'servicos', o.servicos, 'tipologia', o.tipologia, 'modalidade', o.modalidade,
      'tipologia_nome', (select nome from basalto.tipologias where chave = o.tipologia)),
    'cliente', jsonb_build_object('id', c.id, 'razao_social', c.razao_social, 'nome', coalesce(c.nome_fantasia, c.razao_social), 'documento', c.documento),
    'contato', (select to_jsonb(x) from basalto.contato_para(c.id) x),
    'estabelecimento', (select to_jsonb(e) from basalto.estabelecimentos e where e.id = o.estabelecimento_id),
    'orgao', (select nome from basalto.orgaos where id = o.orgao_id),
    'projeto', (select codigo from basalto.projetos where proposta_id = q.id),
    'historico', coalesce((select jsonb_agg(to_jsonb(x)) from (select pr.codigo, pr.nome, basalto.proposta_total(pr.proposta_id) total, e.area_m2,
        (select round(sum(h.minutos) / 60.0, 1) from basalto.horas h where h.projeto_id = pr.id) horas,
        (select count(*) from basalto.pareceres pa join basalto.processos ps on ps.id = pa.processo_id where ps.projeto_id = pr.id and pa.resultado in ('exigencia','indeferido')) ciclos
      from basalto.projetos pr left join basalto.estabelecimentos e on e.id = pr.estabelecimento_id where pr.empresa = q.empresa and pr.tipologia = o.tipologia and pr.proposta_id is not null and pr.proposta_id <> q.id order by pr.criado_em desc limit 6) x), '[]'),
    'trilha', coalesce((select jsonb_agg(to_jsonb(x)) from (select t.em, t.ator, t.acao, t.resumo from basalto.trilha t where t.objeto = 'proposta' and t.objeto_id = q.numero order by t.id desc limit 30) x), '[]'));
end $$;

-- Nova proposta já montada pelos blocos dos serviços escolhidos (RF-033)
create or replace function basalto.f_proposta_criar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades := basalto.oportunidade_de(basalto.u(p, 'oportunidade_id')); v_emp basalto.empresas; v_num text; v_dia text; q basalto.propostas; v_parc jsonb; v_serv text; k integer := 0; v_sub uuid;
begin
  if o.estagio in ('ganha','perdida') then perform basalto.recusa('Esta oportunidade já foi encerrada.'); end if;
  if o.estagio in ('nova','briefing','visita') then update basalto.oportunidades set estagio = 'precificacao' where id = o.id; end if;          -- o gatilho confere o impedimento
  select * into v_emp from basalto.empresas where chave = o.empresa;
  v_dia := to_char(basalto.hoje(), 'YYMMDD');
  v_num := v_emp.prefixo_proposta || '-' || v_dia || '-' || lpad(basalto.proximo(o.empresa, 'proposta-' || v_dia)::text, 2, '0');
  select id into v_sub from basalto.propostas where oportunidade_id = o.id and estado in ('enviada','vista') order by criado_em desc limit 1;
  v_parc := coalesce(v_emp.parametros -> 'parcelas_padrao', '[{"nome":"No aceite","percentual":50,"gatilho":"aceite"},{"nome":"Na conclusão","percentual":50,"gatilho":"entrega"}]');
  insert into basalto.propostas (empresa, oportunidade_id, numero, conteudo, condicoes, valida_ate, prazo_dias, prazo_tipo, substitui_id, criado_por)
  values (o.empresa, o.id, v_num, jsonb_build_object('objeto', o.titulo,
      'escopo', coalesce((select jsonb_agg(jsonb_build_object('titulo', b.titulo, 'texto', b.texto) order by b.servico nulls last, b.ordem) from basalto.blocos_proposta b where b.empresa = o.empresa and b.secao = 'escopo' and b.servico = any(o.servicos)), '[]'),
      'responsabilidades', coalesce((select jsonb_agg(b.texto order by b.ordem) from basalto.blocos_proposta b where b.empresa = o.empresa and b.secao = 'responsabilidades' and (b.servico is null or b.servico = any(o.servicos))), '[]'),
      'nao_incluidos', coalesce((select jsonb_agg(b.texto order by b.ordem) from basalto.blocos_proposta b where b.empresa = o.empresa and b.secao = 'nao_incluidos' and (b.servico is null or b.servico = any(o.servicos))), '[]'),
      'condicoes_gerais', coalesce((select jsonb_agg(b.texto order by b.ordem) from basalto.blocos_proposta b where b.empresa = o.empresa and b.secao = 'condicoes' and (b.servico is null or b.servico = any(o.servicos))), '[]')),
    jsonb_build_object('parcelas', v_parc), basalto.hoje() + coalesce((v_emp.parametros ->> 'validade_dias')::integer, 30), coalesce((v_emp.parametros ->> 'prazo_padrao')::integer, 30), 'uteis', v_sub, basalto.eu()) returning * into q;
  foreach v_serv in array o.servicos loop k := k + 1;
    insert into basalto.proposta_itens (proposta_id, ordem, descricao, valor) values (q.id, k, basalto.nome_dominio(o.empresa, 'servico', v_serv), 0); end loop;
  insert into basalto.proposta_custos (proposta_id, valor_hora, aliquota, margem) values (q.id, coalesce((v_emp.parametros ->> 'valor_hora')::numeric, 0), coalesce((v_emp.parametros ->> 'aliquota')::numeric, 0), coalesce((v_emp.parametros ->> 'margem')::numeric, 0));
  perform basalto.registrar('proposta.criar', 'proposta', q.numero, 'Criada para ' || o.codigo);
  return jsonb_build_object('id', q.id, 'numero', q.numero);
end $$;

create or replace function basalto.f_proposta_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id')); x jsonb; k integer := 0; v_soma numeric := 0; c jsonb := p -> 'custos';
begin
  if q.estado not in ('rascunho','em_revisao') then perform basalto.recusa('Proposta aprovada ou enviada não muda. Reabra ou crie uma revisão.'); end if;      -- RN-20
  if jsonb_typeof(p -> 'condicoes' -> 'parcelas') = 'array' then
    select coalesce(sum((z ->> 'percentual')::numeric), 0) into v_soma from jsonb_array_elements(p -> 'condicoes' -> 'parcelas') z;
    if v_soma <> 100 then perform basalto.recusa(format('As parcelas somam %s%%. Precisam somar 100%%.', trim(to_char(v_soma, 'FM990.##'), '.')), 'parcelas'); end if;
  end if;
  update basalto.propostas set conteudo = coalesce(p -> 'conteudo', conteudo), condicoes = coalesce(p -> 'condicoes', condicoes), valida_ate = coalesce(basalto.d(p, 'valida_ate'), valida_ate),
    prazo_dias = coalesce(basalto.i(p, 'prazo_dias'), prazo_dias), prazo_tipo = coalesce(basalto.t(p, 'prazo_tipo'), prazo_tipo) where id = q.id;
  if jsonb_typeof(p -> 'itens') = 'array' then
    delete from basalto.proposta_itens where proposta_id = q.id;
    for x in select * from jsonb_array_elements(p -> 'itens') loop k := k + 1;
      if basalto.t(x, 'descricao') is not null then insert into basalto.proposta_itens (proposta_id, ordem, descricao, tipo, valor) values (q.id, k, basalto.t(x, 'descricao'), coalesce(basalto.t(x, 'tipo'), 'servico'), coalesce(basalto.n(x, 'valor'), 0)); end if;
    end loop;
  end if;
  if c is not null then
    insert into basalto.proposta_custos (proposta_id) values (q.id) on conflict do nothing;
    update basalto.proposta_custos set horas_previstas = coalesce(basalto.n(c, 'horas_previstas'), 0), valor_hora = coalesce(basalto.n(c, 'valor_hora'), 0), parceiros = coalesce(basalto.n(c, 'parceiros'), 0), taxas = coalesce(basalto.n(c, 'taxas'), 0),
      deslocamento = coalesce(basalto.n(c, 'deslocamento'), 0), aliquota = coalesce(basalto.n(c, 'aliquota'), 0), reserva_h = coalesce(basalto.n(c, 'reserva_h'), 0), margem = coalesce(basalto.n(c, 'margem'), 0) where proposta_id = q.id;
  end if;
  perform basalto.registrar('proposta.salvar', 'proposta', q.numero, 'Rev. ' || lpad(q.revisao::text, 2, '0') || ' salva');
  return jsonb_build_object('total', basalto.proposta_total(q.id));
end $$;

-- Ato humano: aprovar preço
create or replace function basalto.f_proposta_aprovar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id'));
begin
  if q.estado not in ('rascunho','em_revisao') then perform basalto.recusa('Só um rascunho pode ser aprovado.'); end if;
  if basalto.proposta_total(q.id) <= 0 then perform basalto.recusa('A proposta está sem valor. Preencha o investimento antes de aprovar.', 'itens'); end if;
  if exists (select 1 from basalto.proposta_itens where proposta_id = q.id and tipo = 'servico' and valor = 0) then perform basalto.recusa('Há item sem valor no investimento.', 'itens'); end if;
  if q.valida_ate is null or q.valida_ate < basalto.hoje() then perform basalto.recusa('A validade precisa ser uma data futura.', 'valida_ate'); end if;
  if q.conteudo::text ~ '\[[A-Za-zÀ-ú_ ]{2,40}\]' then perform basalto.recusa('Ainda há campo entre colchetes no texto. Preencha ou retire.'); end if;           -- RN-30
  update basalto.propostas set estado = 'aprovada', aprovada_por = basalto.eu(), aprovada_em = now() where id = q.id;
  perform basalto.registrar('proposta.aprovar', 'proposta', q.numero, 'Aprovada por ' || basalto.fmt_rs(basalto.proposta_total(q.id)));
  return '{}';
end $$;
create or replace function basalto.f_proposta_reabrir(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id'));
begin
  if q.estado <> 'aprovada' then perform basalto.recusa('Só uma proposta aprovada e ainda não enviada pode ser reaberta.'); end if;
  update basalto.propostas set estado = 'rascunho', aprovada_por = null, aprovada_em = null, gerado_id = null, pdf_sha256 = null where id = q.id;
  perform basalto.registrar('proposta.reabrir', 'proposta', q.numero); return '{}';
end $$;

-- o PDF é gerado no navegador a partir da proposta aprovada; o banco guarda e calcula o hash
create or replace function basalto.f_proposta_pdf(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id')); v_bytes bytea; g basalto.gerados;
begin
  if q.estado <> 'aprovada' then perform basalto.recusa('O PDF definitivo sai da proposta aprovada e ainda não enviada.'); end if;
  v_bytes := decode(coalesce(p ->> 'base64', ''), 'base64');
  if substr(v_bytes, 1, 5) <> convert_to('%PDF-', 'UTF8') then perform basalto.recusa('O arquivo recebido não é um PDF.'); end if;
  insert into basalto.gerados (empresa, tipo, nome, bytes, criado_por) values (q.empresa, 'proposta', q.numero || case when q.revisao > 0 then '_REV' || lpad(q.revisao::text, 2, '0') else '' end || '.pdf', v_bytes, basalto.eu()) returning * into g;
  update basalto.propostas set gerado_id = g.id, pdf_sha256 = g.sha256 where id = q.id;
  perform basalto.registrar('proposta.pdf', 'proposta', q.numero, 'PDF gerado', null, jsonb_build_object('sha256', g.sha256));
  return jsonb_build_object('gerado_id', g.id, 'sha256', g.sha256);
end $$;
create or replace function basalto.f_gerado(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare g basalto.gerados;
begin
  select * into g from basalto.gerados where id = basalto.u(p, 'id') and empresa = basalto.emp();
  if not found then perform basalto.recusa('Arquivo não encontrado.'); end if;
  if g.tipo in ('proposta','recibo','nota') and not basalto.ve_dinheiro() then perform basalto.recusa('Este arquivo é da área comercial.'); end if;
  return jsonb_build_object('nome', g.nome, 'sha256', g.sha256, 'base64', replace(encode(g.bytes, 'base64'), E'\n', ''));
end $$;

-- Ato humano: enviar. O sistema registra e entrega o link; quem manda a mensagem é a pessoa.
create or replace function basalto.f_proposta_enviar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id')); o basalto.oportunidades; v_link text; v_msg uuid;
begin
  if q.estado <> 'aprovada' then perform basalto.recusa('Aprove a proposta antes de enviar.'); end if;
  if q.pdf_sha256 is null then perform basalto.recusa('Gere o PDF antes de enviar: é ele que o cliente aceita.'); end if;
  o := basalto.oportunidade_de(q.oportunidade_id);
  if (select situacao from basalto.clientes where id = o.cliente_id) = 'nao_contatar' then perform basalto.recusa('Este cliente pediu para não ser contatado.'); end if;                       -- RN-81
  update basalto.propostas set estado = 'substituida' where oportunidade_id = o.id and id <> q.id and estado in ('enviada','vista','aprovada','rascunho','em_revisao');                    -- RF-038
  update basalto.propostas set estado = 'enviada', enviada_em = now() where id = q.id;
  update basalto.oportunidades set estagio = 'proposta_enviada', proximo_passo = 'Acompanhar a proposta', proximo_em = basalto.soma_dias(basalto.hoje(), 3) where id = o.id;
  v_link := basalto.link_criar('proposta', q.id, basalto.t(p, 'para'), greatest(q.valida_ate - basalto.hoje(), 1));
  v_msg := basalto.mensagem_preparar('proposta_envio', jsonb_build_object('numero', q.numero, 'titulo', o.titulo, 'validade', basalto.fmt_d(q.valida_ate), 'link', coalesce(basalto.t(p, 'base'), '') || v_link),
    jsonb_build_object('cliente_id', o.cliente_id, 'oportunidade_id', o.id, 'canal', basalto.t(p, 'canal')));
  perform basalto.registrar('proposta.enviar', 'proposta', q.numero, 'Enviada, vale até ' || basalto.fmt_d(q.valida_ate));
  perform basalto.registrar('proposta.enviar', 'oportunidade', o.id::text, q.numero || ' enviada');
  return jsonb_build_object('codigo', v_link, 'mensagem_id', v_msg);
end $$;

create or replace function basalto.f_proposta_revisar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id')); n basalto.propostas;
begin
  if q.estado not in ('enviada','vista','recusada','expirada') then perform basalto.recusa('Revisão nasce de uma proposta já enviada.'); end if;
  if exists (select 1 from basalto.propostas where numero = q.numero and revisao > q.revisao) then perform basalto.recusa('Já existe uma revisão mais nova desta proposta.'); end if;
  insert into basalto.propostas (empresa, oportunidade_id, numero, revisao, conteudo, condicoes, valida_ate, prazo_dias, prazo_tipo, substitui_id, criado_por)
  values (q.empresa, q.oportunidade_id, q.numero, q.revisao + 1, q.conteudo, q.condicoes, greatest(q.valida_ate, basalto.hoje() + 30), q.prazo_dias, q.prazo_tipo, q.id, basalto.eu()) returning * into n;
  insert into basalto.proposta_itens (proposta_id, ordem, descricao, tipo, valor) select n.id, ordem, descricao, tipo, valor from basalto.proposta_itens where proposta_id = q.id;
  insert into basalto.proposta_custos select n.id, horas_previstas, valor_hora, parceiros, taxas, deslocamento, aliquota, reserva_h, margem from basalto.proposta_custos where proposta_id = q.id;
  perform basalto.registrar('proposta.revisar', 'proposta', q.numero, 'Revisão ' || lpad(n.revisao::text, 2, '0') || ' criada');
  return jsonb_build_object('id', n.id, 'numero', n.numero, 'revisao', n.revisao);
end $$;

-- aceite: um caminho só, usado pela tela (com prova) e pelo link do cliente
create or replace function basalto.proposta_aceitar(q basalto.propostas, p_aceite jsonb) returns text language plpgsql security definer set search_path = '' as $$
declare o basalto.oportunidades; v_proj text;
begin
  if q.estado not in ('enviada','vista') then perform basalto.recusa('Esta proposta não está aberta para aceite.'); end if;
  if q.valida_ate < basalto.hoje() then perform basalto.recusa('A validade desta proposta terminou em ' || basalto.fmt_d(q.valida_ate) || '. Peça uma revisão.'); end if;
  update basalto.propostas set estado = 'aceita', aceita_em = now(), aceite = p_aceite || jsonb_build_object('sha256', q.pdf_sha256, 'em', now()) where id = q.id;
  select * into o from basalto.oportunidades where id = q.oportunidade_id for update;
  update basalto.oportunidades set estagio = 'ganha', proximo_passo = null, proximo_em = null where id = o.id;
  update basalto.clientes set situacao = 'ativo' where id = o.cliente_id and situacao in ('prospect','inativo');
  update basalto.links set revogado_em = now() where tipo = 'briefing' and alvo_id = o.id and revogado_em is null;
  perform basalto.registrar('proposta.aceite', 'proposta', q.numero, 'Aceita: ' || coalesce(p_aceite ->> 'nome', '') || ' (' || coalesce(p_aceite ->> 'forma', 'link') || ')', null, p_aceite);
  perform basalto.registrar('proposta.aceite', 'oportunidade', o.id::text, q.numero || ' aceita');
  if (basalto.automacao_pode('aceite_abre_projeto', q.id::text, jsonb_build_object('proposta', q.numero))).chave is not null then v_proj := basalto.projeto_abrir(q.id); end if;     -- A-01
  return v_proj;
end $$;
create or replace function basalto.f_proposta_aceite(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id'));
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Diga quem aceitou.', 'nome'); end if;
  if basalto.t(p, 'forma') is null then perform basalto.recusa('Diga por onde veio o aceite.', 'forma'); end if;
  if basalto.t(p, 'prova') is null then perform basalto.recusa('Informe a prova do aceite: link do e-mail, print guardado ou comprovante.', 'prova'); end if;               -- RF-041
  return jsonb_build_object('projeto', basalto.proposta_aceitar(q, jsonb_build_object('nome', basalto.t(p, 'nome'), 'forma', basalto.t(p, 'forma'), 'prova', basalto.t(p, 'prova'), 'registrado_por', basalto.eu(), 'opcionais', coalesce(p -> 'opcionais', '[]'))));
end $$;
create or replace function basalto.f_proposta_recusar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.propostas := basalto.proposta_de(basalto.u(p, 'id'));
begin
  if q.estado not in ('enviada','vista','expirada') then perform basalto.recusa('Só uma proposta enviada pode ser recusada.'); end if;
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo.', 'motivo'); end if;
  update basalto.propostas set estado = 'recusada', motivo_recusa = basalto.t(p, 'motivo') where id = q.id;
  if basalto.b(p, 'perder') then update basalto.oportunidades set estagio = 'perdida', motivo_perda = basalto.t(p, 'motivo') where id = q.oportunidade_id;
  else update basalto.oportunidades set estagio = 'negociacao' where id = q.oportunidade_id; end if;
  perform basalto.registrar('proposta.recusar', 'proposta', q.numero, basalto.t(p, 'motivo')); return '{}';
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('clientes','leitura','{socia,operacao,financeiro}'), ('cliente','leitura','{socia,operacao,financeiro}'), ('cliente_salvar','escrita','{socia,operacao}'), ('contato_salvar','escrita','{socia,operacao}'),
  ('estabelecimento_salvar','escrita','{socia,operacao}'), ('comercial','leitura','{socia,financeiro}'), ('oportunidade','leitura','{socia,financeiro}'), ('oportunidade_salvar','escrita','{socia}'),
  ('oportunidade_mover','escrita','{socia}'), ('oportunidade_liberar','humano','{socia}'), ('briefing_salvar','escrita','{socia}'), ('briefing_link','humano','{socia}'), ('link_revogar','escrita','{socia}'),
  ('proposta','leitura','{socia,financeiro}'), ('proposta_criar','escrita','{socia}'), ('proposta_salvar','escrita','{socia}'), ('proposta_aprovar','humano','{socia}'), ('proposta_reabrir','humano','{socia}'),
  ('proposta_pdf','humano','{socia}'), ('gerado','leitura','{socia,operacao,financeiro}'), ('proposta_enviar','humano','{socia}'), ('proposta_revisar','escrita','{socia}'), ('proposta_aceite','humano','{socia}'),
  ('proposta_recusar','humano','{socia}');
