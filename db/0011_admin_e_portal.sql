-- ============================================================================
-- 0011 · SESSÃO, CONVITES, CONHECIMENTO, ADMINISTRAÇÃO E PORTA PÚBLICA
-- ============================================================================
create or replace function basalto.f_sessao(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.membros; v_r integer := basalto.eu();
begin
  select * into m from basalto.membros where registro = v_r;
  return jsonb_build_object('eu', case when m.registro is not null then jsonb_build_object('registro', m.registro, 'nome', m.nome, 'funcao', m.funcao, 'externo', m.externo) end,
    'empresas', coalesce((select jsonb_agg(jsonb_build_object('chave', e.chave, 'nome', e.nome, 'descricao', e.descricao, 'papeis', z.papeis, 'acoes', (select jsonb_agg(a.acao order by a.acao) from basalto.api_acoes a where a.papeis && z.papeis),
        'razao_social', e.razao_social, 'documento', e.documento, 'dados', case when z.papeis && array['socia','operacao','financeiro','admin_tecnico'] then e.dados else '{}'::jsonb end,
        'parametros', case when z.papeis && array['socia','financeiro'] then e.parametros else e.parametros - array['valor_hora','margem','aliquota'] end,
        'dominios', (select jsonb_object_agg(tipo, itens) from (select d.tipo, jsonb_agg(jsonb_build_object('chave', d.chave, 'nome', d.nome) || d.dados order by d.ordem) itens from basalto.dominios d where d.empresa = e.chave and d.ativo group by d.tipo) y),
        'pessoas', case when z.papeis && array['socia','operacao','financeiro','admin_tecnico'] then (select jsonb_agg(distinct jsonb_build_object('registro', b.registro, 'nome', b.nome, 'funcao', b.funcao)) from basalto.papeis q join basalto.membros b using (registro) where q.empresa = e.chave and q.revogado_em is null and b.ativo and q.papel in ('socia','operacao','financeiro')) else '[]'::jsonb end,
        'tipologias', case when z.papeis && array['socia','operacao','financeiro'] then (select jsonb_agg(jsonb_build_object('chave', t.chave, 'nome', t.nome) order by t.nome) from basalto.tipologias t where t.empresa = e.chave and t.ativo) else '[]'::jsonb end,
        'orgaos', case when z.papeis && array['socia','operacao','financeiro'] and e.chave = 'vitalis' then (select jsonb_agg(jsonb_build_object('id', g.id, 'nome', g.nome, 'municipio', g.municipio, 'tipo', g.tipo, 'impedimento', g.impedimento) order by g.nome) from basalto.orgaos g where g.ativo) else '[]'::jsonb end) order by e.ordem)
      from basalto.empresas e join (select q.empresa, array_agg(q.papel) papeis from basalto.papeis q join basalto.membros mm using (registro) where q.registro = v_r and mm.ativo and q.revogado_em is null and (q.vence_em is null or q.vence_em >= basalto.hoje()) group by q.empresa) z on z.empresa = e.chave), '[]'));
end $$;

-- conta nova não vê nada até usar um convite (RN-12). O código vale uma vez.
create or replace function basalto.f_convite_aceitar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.convites; m basalto.membros; x jsonb;
begin
  if not basalto.ato_humano() then perform basalto.recusa('Use o convite entrando pelo site.'); end if;
  insert into basalto.link_tentativas (origem) values ('convite:' || auth.uid());
  if (select count(*) from basalto.link_tentativas where origem = 'convite:' || auth.uid() and em > now() - interval '15 minutes') > 8 then perform basalto.recusa('Muitas tentativas. Espere quinze minutos.'); end if;
  select * into c from basalto.convites where token_hash = basalto.resumo_de(coalesce(regexp_replace(upper(basalto.t(p, 'codigo')), '[^A-Z0-9]', '', 'g'), '')) for update;
  -- a recusa abaixo não pode desfazer o registro da tentativa: por isso devolve situação em vez de levantar erro
  if c.id is null or c.usado_em is not null or c.revogado_em is not null or c.expira_em < now() then return jsonb_build_object('aceito', false, 'mensagem', 'Este código não vale mais. Peça outro a quem convidou.'); end if;
  select * into m from basalto.membros where usuario_id = auth.uid();
  if m.registro is null then
    if coalesce(basalto.t(p, 'nome'), c.nome) is null then return jsonb_build_object('aceito', false, 'mensagem', 'Informe o seu nome.'); end if;
    insert into basalto.membros (usuario_id, nome, externo) values (auth.uid(), coalesce(basalto.t(p, 'nome'), c.nome), not exists (select 1 from jsonb_array_elements(c.acessos) z where z ->> 'papel' in ('socia','admin_tecnico','operacao','financeiro'))) returning * into m;
  end if;
  for x in select * from jsonb_array_elements(c.acessos) loop
    insert into basalto.papeis (registro, empresa, papel, parceiro_id, concedido_por, motivo, vence_em) values (m.registro, x ->> 'empresa', x ->> 'papel', basalto.u(x, 'parceiro_id'), c.criado_por, coalesce(c.motivo, 'Convite'), basalto.d(x, 'vence_em'))
      on conflict (registro, empresa, papel) do update set revogado_em = null, vence_em = excluded.vence_em, concedido_por = excluded.concedido_por, concedido_em = now(), motivo = excluded.motivo, parceiro_id = excluded.parceiro_id;
  end loop;
  update basalto.convites set usado_em = now(), usado_por = m.registro where id = c.id;
  perform set_config('basalto.registro', m.registro::text, true); perform basalto.registrar('acesso.convite', 'acesso', m.registro::text, m.nome || ' entrou por convite', null, c.acessos);
  return jsonb_build_object('aceito', true);
end $$;
create or replace function basalto.codigo_convite() returns text language sql volatile set search_path = '' as $$
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + (get_byte(b, i) % 31), 1), '' order by i) from (select decode(basalto.segredo(), 'hex') b) z, generate_series(0, 15) i $$;
create or replace function basalto.convite_criar(p_nome text, p_acessos jsonb, p_motivo text, p_dias integer default 7) returns text language plpgsql security definer set search_path = '' as $$
declare v text := basalto.codigo_convite();
begin insert into basalto.convites (token_hash, nome, acessos, motivo, expira_em, criado_por) values (basalto.resumo_de(v), p_nome, p_acessos, p_motivo, now() + make_interval(days => p_dias), basalto.eu()); return regexp_replace(v, '(.{4})(?=.)', '\1-', 'g'); end $$;
create or replace function basalto.f_convite_criar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_papel text := basalto.t(p, 'papel'); v_fim date := basalto.d(p, 'vence_em'); v text; v_onde text[] := basalto.lista(p, 'ambientes'); x text; v_aqui text := basalto.emp(); v_pode boolean;
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Para quem é o convite?', 'nome'); end if;
  -- uma empresa, a outra ou as duas: só convida para onde é da sociedade
  if coalesce(cardinality(v_onde), 0) = 0 then v_onde := array[v_aqui]; end if;
  foreach x in array v_onde loop
    if not exists (select 1 from basalto.empresas where chave = x) then perform basalto.recusa('Ambiente desconhecido.', 'ambientes'); end if;
    perform set_config('basalto.empresa', x, true); v_pode := basalto.tem('socia'); perform set_config('basalto.empresa', v_aqui, true);
    if not v_pode then perform basalto.recusa('Você só convida para um ambiente em que tem o papel de sociedade.', 'ambientes'); end if;
  end loop;
  if v_papel = 'parceiro' and v_onde <> array[v_aqui] then perform basalto.recusa('O cadastro de parceiro é de cada ambiente. Convide um de cada vez.', 'ambientes'); end if;
  if v_papel is null then perform basalto.recusa('Escolha o papel.', 'papel'); end if;
  if v_papel in ('contador','parceiro') and v_fim is null then perform basalto.recusa('Acesso externo precisa de data de fim.', 'vence_em'); end if;                                    -- RN-13
  if v_papel in ('contador','parceiro') and basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o motivo do acesso.', 'motivo'); end if;
  if v_papel = 'parceiro' and not exists (select 1 from basalto.parceiros where id = basalto.u(p, 'parceiro_id') and empresa = basalto.emp()) then perform basalto.recusa('Escolha o cadastro do parceiro.', 'parceiro_id'); end if;
  v := basalto.convite_criar(basalto.t(p, 'nome'), (select jsonb_agg(jsonb_build_object('empresa', o, 'papel', v_papel, 'vence_em', v_fim, 'parceiro_id', case when v_papel = 'parceiro' then basalto.u(p, 'parceiro_id') end)) from unnest(v_onde) o), basalto.t(p, 'motivo'));
  perform basalto.registrar('acesso.convidar', 'acesso', basalto.t(p, 'nome'), 'Convite de ' || v_papel || ' para ' || basalto.t(p, 'nome')); return jsonb_build_object('codigo', v);
end $$;
create or replace function basalto.f_convite_revogar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin update basalto.convites set revogado_em = now() where id = basalto.u(p, 'id') and usado_em is null and acessos @> jsonb_build_array(jsonb_build_object('empresa', basalto.emp())); if not found then perform basalto.recusa('Convite não encontrado ou já usado.'); end if; return '{}'; end $$;
create or replace function basalto.f_acesso_mudar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare q basalto.papeis; v_reg integer := basalto.i(p, 'registro'); v_papel text := basalto.t(p, 'papel'); v_ato text := basalto.t(p, 'ato');
begin
  if v_ato = 'conceder' then
    if v_papel in ('contador','parceiro') then perform basalto.recusa('Acesso externo entra por convite.'); end if;
    if not exists (select 1 from basalto.membros where registro = v_reg and not externo) then perform basalto.recusa('Pessoa não encontrada.'); end if;
    insert into basalto.papeis (registro, empresa, papel, concedido_por, motivo) values (v_reg, basalto.emp(), v_papel, basalto.eu(), basalto.t(p, 'motivo')) on conflict (registro, empresa, papel) do update set revogado_em = null, concedido_por = basalto.eu(), concedido_em = now();
  else
    select * into q from basalto.papeis where registro = v_reg and empresa = basalto.emp() and papel = v_papel and revogado_em is null for update;
    if not found then perform basalto.recusa('Acesso não encontrado.'); end if;
    if v_ato = 'revogar' then
      if v_papel = 'socia' and (select count(*) from basalto.papeis z join basalto.membros b using (registro) where z.empresa = basalto.emp() and z.papel = 'socia' and z.revogado_em is null and b.ativo) = 1 then perform basalto.recusa('É a única pessoa com este papel. Conceda a outra antes.'); end if;
      update basalto.papeis set revogado_em = now() where registro = v_reg and empresa = basalto.emp() and papel = v_papel;
    elsif v_ato = 'renovar' then if basalto.d(p, 'vence_em') is null or basalto.d(p, 'vence_em') <= basalto.hoje() then perform basalto.recusa('Escolha uma data futura.', 'vence_em'); end if; update basalto.papeis set vence_em = basalto.d(p, 'vence_em') where registro = v_reg and empresa = basalto.emp() and papel = v_papel;
    else perform basalto.recusa('Ato desconhecido.'); end if;
  end if;
  perform basalto.registrar('acesso.' || v_ato, 'acesso', v_reg::text, basalto.nome_de(v_reg) || ': ' || v_papel); return '{}';
end $$;

create or replace function basalto.f_admin(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('empresa', (select case when basalto.tem('socia') then to_jsonb(e) else to_jsonb(e) - 'parametros' - 'dados' end from basalto.empresas e where e.chave = basalto.emp()),
    'acessos', coalesce((select jsonb_agg(jsonb_build_object('registro', m.registro, 'nome', m.nome, 'externo', m.externo, 'papel', q.papel, 'concedido_em', q.concedido_em, 'concedido_por', basalto.nome_de(q.concedido_por), 'motivo', q.motivo, 'vence_em', q.vence_em, 'revogado_em', q.revogado_em,
      'outros', (select coalesce(jsonb_agg(distinct w.empresa), '[]') from basalto.papeis w where w.registro = q.registro and w.empresa <> q.empresa and w.revogado_em is null and (w.vence_em is null or w.vence_em >= basalto.hoje()))) order by q.revogado_em nulls first, m.nome) from basalto.papeis q join basalto.membros m using (registro) where q.empresa = basalto.emp()), '[]'),
    -- quem já entra na outra empresa e pode receber acesso a esta
    'de_fora', case when basalto.tem('socia') then coalesce((select jsonb_agg(jsonb_build_object('registro', m.registro, 'nome', m.nome) order by m.nome) from basalto.membros m where m.ativo and not m.externo and not exists (select 1 from basalto.papeis q where q.registro = m.registro and q.empresa = basalto.emp() and q.revogado_em is null)), '[]') else '[]' end,
    'convites', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'acessos', c.acessos, 'expira_em', c.expira_em, 'criado_em', c.criado_em, 'usado_em', c.usado_em, 'revogado_em', c.revogado_em) order by c.criado_em desc) from basalto.convites c where c.acessos @> jsonb_build_array(jsonb_build_object('empresa', basalto.emp()))), '[]'),
    'automacoes', coalesce((select jsonb_agg(to_jsonb(a) || jsonb_build_object('ultima', (select max(criado_em) from basalto.automacao_execucoes r where r.empresa = a.empresa and r.automacao = a.chave), 'no_mes', (select count(*) from basalto.automacao_execucoes r where r.empresa = a.empresa and r.automacao = a.chave and r.criado_em > now() - interval '30 days' and r.resultado = 'ok')) order by a.chave) from basalto.automacoes a where a.empresa = basalto.emp()), '[]'),
    'trilha', case when basalto.tem('socia') then coalesce((select jsonb_agg(to_jsonb(x)) from (select t.id, t.em, t.ator, t.via, t.acao, t.objeto, t.objeto_id, t.resumo from basalto.trilha t where t.empresa = basalto.emp() order by t.id desc limit 300) x), '[]') else '[]' end) $$;
create or replace function basalto.f_automacao_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare a basalto.automacoes;
begin
  if p ? 'pausar_tudo' then update basalto.empresas set parametros = parametros || jsonb_build_object('automacoes_pausadas', basalto.b(p, 'pausar_tudo')) where chave = basalto.emp(); perform basalto.registrar('automacao.pausar', 'automacao', 'todas', case when basalto.b(p, 'pausar_tudo') then 'Todas pausadas' else 'Retomadas' end); return '{}'; end if;
  select * into a from basalto.automacoes where empresa = basalto.emp() and chave = basalto.t(p, 'chave') for update;
  if not found then perform basalto.recusa('Automação não encontrada.'); end if;
  if a.motor is null then perform basalto.recusa('Esta automação está desenhada, mas ainda não tem motor.'); end if;
  update basalto.automacoes set ligada = basalto.b(p, 'ligada', ligada), limite_dia = coalesce(basalto.i(p, 'limite_dia'), limite_dia) where empresa = a.empresa and chave = a.chave;
  perform basalto.registrar('automacao.salvar', 'automacao', a.chave, a.nome || ': ' || case when basalto.b(p, 'ligada', a.ligada) then 'ligada' else 'desligada' end); return '{}';
end $$;
create or replace function basalto.f_empresa_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.empresas;
begin
  select * into e from basalto.empresas where chave = basalto.emp() for update;
  update basalto.empresas set razao_social = coalesce(basalto.t(p, 'razao_social'), razao_social), documento = coalesce(basalto.digitos(basalto.t(p, 'documento')), documento), dados = dados || coalesce(p -> 'dados', '{}'), parametros = parametros || coalesce(p -> 'parametros', '{}') where chave = e.chave;
  perform basalto.registrar('empresa.salvar', 'empresa', e.chave, 'Configuração atualizada', jsonb_build_object('parametros', e.parametros), jsonb_build_object('parametros', p -> 'parametros')); return '{}';
end $$;

-- ============================================================================
-- Conhecimento
-- ============================================================================
create or replace function basalto.f_conhecimento(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('normas', coalesce((select jsonb_agg(to_jsonb(n) || jsonb_build_object('conferida_por_nome', basalto.nome_de(n.conferida_por)) order by n.tema, n.sigla) from basalto.normas n where n.empresa = basalto.emp()), '[]'),
    'checklists', coalesce((select jsonb_agg(to_jsonb(i) || jsonb_build_object('norma', (select sigla from basalto.normas where id = i.norma_id), 'orgao', (select nome from basalto.orgaos where id = i.orgao_id), 'tipologia_nome', (select nome from basalto.tipologias where chave = i.tipologia)) order by i.momento, i.ordem) from basalto.checklist_itens i where i.empresa = basalto.emp() and i.estado <> 'arquivado'), '[]'),
    'mensagens', coalesce((select jsonb_agg(to_jsonb(m) order by m.nome) from basalto.modelos_mensagem m where m.empresa = basalto.emp()), '[]'), 'atividades', coalesce((select jsonb_agg(to_jsonb(m) order by m.servico nulls first, m.ordem) from basalto.modelos_atividade m where m.empresa = basalto.emp()), '[]'),
    'blocos', coalesce((select jsonb_agg(to_jsonb(b) order by b.secao, b.servico nulls first, b.ordem) from basalto.blocos_proposta b where b.empresa = basalto.emp()), '[]'), 'tipologias', coalesce((select jsonb_agg(to_jsonb(t) order by t.nome) from basalto.tipologias t where t.empresa = basalto.emp()), '[]'),
    'orgaos', case when basalto.emp() = 'vitalis' then coalesce((select jsonb_agg(to_jsonb(g) || jsonb_build_object('processos', (select count(*) from basalto.processos ps where ps.orgao_id = g.id)) order by g.nome) from basalto.orgaos g), '[]') else '[]' end) $$;
create or replace function basalto.f_norma_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'id');
begin
  if basalto.b(p, 'conferir') then
    if basalto.t(p, 'url_oficial') is null and (select url_oficial from basalto.normas where id = v) is null then perform basalto.recusa('Informe o link da fonte oficial em que você conferiu.', 'url_oficial'); end if;
    update basalto.normas set conferida_em = basalto.hoje(), conferida_por = basalto.eu(), vigente = basalto.b(p, 'vigente', true), url_oficial = coalesce(basalto.t(p, 'url_oficial'), url_oficial) where id = v and empresa = basalto.emp(); perform basalto.registrar('norma.conferir', 'norma', v::text, (select sigla from basalto.normas where id = v)); return '{}'; end if;
  if basalto.t(p, 'sigla') is null then perform basalto.recusa('Informe a norma.', 'sigla'); end if;
  if v is null then insert into basalto.normas (empresa, sigla, ambito) values (basalto.emp(), basalto.t(p, 'sigla'), coalesce(basalto.t(p, 'ambito'), 'federal')) returning id into v; end if;
  update basalto.normas set sigla = basalto.t(p, 'sigla'), tema = basalto.t(p, 'tema'), ementa = basalto.t(p, 'ementa'), ambito = coalesce(basalto.t(p, 'ambito'), ambito), url_oficial = basalto.t(p, 'url_oficial'), vigente = basalto.b(p, 'vigente', true) where id = v and empresa = basalto.emp();
  perform basalto.registrar('norma.salvar', 'norma', v::text, basalto.t(p, 'sigla')); return jsonb_build_object('id', v);
end $$;
create or replace function basalto.f_checklist_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'id'); v_est text := basalto.t(p, 'estado');
begin
  if v is not null and v_est is not null then update basalto.checklist_itens set estado = v_est, texto = coalesce(basalto.t(p, 'texto'), texto), bloqueia = basalto.b(p, 'bloqueia', bloqueia) where id = v and empresa = basalto.emp(); perform basalto.registrar('checklist.' || v_est, 'checklist', v::text, basalto.t(p, 'texto')); return '{}'; end if;
  if basalto.t(p, 'texto') is null then perform basalto.recusa('Escreva o item.', 'texto'); end if;
  if v is null then insert into basalto.checklist_itens (empresa, momento, texto, ordem) values (basalto.emp(), basalto.t(p, 'momento'), basalto.t(p, 'texto'), (select coalesce(max(ordem), 0) + 1 from basalto.checklist_itens where empresa = basalto.emp() and momento = basalto.t(p, 'momento'))) returning id into v; end if;
  update basalto.checklist_itens set momento = basalto.t(p, 'momento'), texto = basalto.t(p, 'texto'), tipologia = basalto.t(p, 'tipologia'), orgao_id = basalto.u(p, 'orgao_id'), norma_id = basalto.u(p, 'norma_id'), bloqueia = basalto.b(p, 'bloqueia') where id = v and empresa = basalto.emp();
  perform basalto.registrar('checklist.salvar', 'checklist', v::text, basalto.t(p, 'texto')); return jsonb_build_object('id', v);
end $$;
create or replace function basalto.f_modelo_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if basalto.t(p, 'corpo') is null then perform basalto.recusa('Escreva o texto.', 'corpo'); end if;
  update basalto.modelos_mensagem set nome = coalesce(basalto.t(p, 'nome'), nome), canal = coalesce(basalto.t(p, 'canal'), canal), assunto = basalto.t(p, 'assunto'), corpo = basalto.t(p, 'corpo'), versao = versao + 1 where empresa = basalto.emp() and chave = basalto.t(p, 'chave');
  if not found then perform basalto.recusa('Modelo não encontrado.'); end if; perform basalto.registrar('modelo.salvar', 'modelo', basalto.t(p, 'chave'), basalto.t(p, 'nome')); return '{}';
end $$;
create or replace function basalto.f_bloco_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'id');
begin
  if basalto.b(p, 'remover') then delete from basalto.blocos_proposta where id = v and empresa = basalto.emp(); return '{}'; end if;
  if basalto.t(p, 'texto') is null then perform basalto.recusa('Escreva o texto.', 'texto'); end if;
  if v is null then insert into basalto.blocos_proposta (empresa, secao, texto, ordem) values (basalto.emp(), basalto.t(p, 'secao'), basalto.t(p, 'texto'), 99) returning id into v; end if;
  update basalto.blocos_proposta set secao = coalesce(basalto.t(p, 'secao'), secao), servico = basalto.t(p, 'servico'), titulo = basalto.t(p, 'titulo'), texto = basalto.t(p, 'texto') where id = v and empresa = basalto.emp();
  perform basalto.registrar('bloco.salvar', 'bloco', v::text, coalesce(basalto.t(p, 'titulo'), left(basalto.t(p, 'texto'), 80))); return jsonb_build_object('id', v);
end $$;
create or replace function basalto.f_orgao_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v uuid := basalto.u(p, 'id'); g basalto.orgaos;
begin
  if basalto.emp() <> 'vitalis' then perform basalto.recusa('Órgãos são do ambiente da Vitalis.'); end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Informe o nome do órgão.', 'nome'); end if;
  if v is null then insert into basalto.orgaos (nome, tipo) values (basalto.t(p, 'nome'), coalesce(basalto.t(p, 'tipo'), 'visa_municipal')) returning id into v; end if;
  select * into g from basalto.orgaos where id = v for update;
  -- desligar o impedimento é decisão registrada, com o documento que a sustenta (RN-04, P-01)
  if g.impedimento and not basalto.b(p, 'impedimento') and basalto.t(p, 'motivo') is null then perform basalto.recusa('Para desligar o impedimento, informe o documento que autoriza.', 'motivo'); end if;
  update basalto.orgaos set nome = basalto.t(p, 'nome'), tipo = coalesce(basalto.t(p, 'tipo'), tipo), municipio = basalto.t(p, 'municipio'), uf = upper(basalto.t(p, 'uf')), portal_url = basalto.t(p, 'portal_url'), canais = coalesce(p -> 'canais', canais), regras = coalesce(p -> 'regras', regras), regras_fonte = basalto.t(p, 'regras_fonte'), regras_conferidas_em = basalto.d(p, 'regras_conferidas_em'),
    prazo_silencio_dias = coalesce(basalto.i(p, 'prazo_silencio_dias'), prazo_silencio_dias), impedimento = basalto.b(p, 'impedimento'), ativo = basalto.b(p, 'ativo', true) where id = v;
  if g.impedimento is distinct from basalto.b(p, 'impedimento') then update basalto.oportunidades set atualizado_em = now() where orgao_id = v and estagio = 'nova'; end if;                            -- reavalia pelo gatilho
  perform basalto.registrar('orgao.salvar', 'orgao', v::text, basalto.t(p, 'nome') || case when g.impedimento and not basalto.b(p, 'impedimento') then '. Impedimento desligado: ' || basalto.t(p, 'motivo') when basalto.b(p, 'impedimento') and not g.impedimento then '. Impedimento ligado' else '' end); return jsonb_build_object('id', v);
end $$;

-- ============================================================================
-- Porta pública: link com código longo, prazo e uma tarefa só (RNF-25)
-- Devolve só campo listado. Nunca custo, margem, comentário ou outro cliente.
-- ============================================================================
create or replace function public.basalto_publico(p_acao text, p_codigo text, p_dados jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare l basalto.links; q basalto.propostas; o basalto.oportunidades; e basalto.empresas; b basalto.briefings; v_h jsonb := nullif(current_setting('request.headers', true), '')::jsonb; v_ip text; v_msg text; v_det text; r jsonb; t basalto.tipologias;
begin
  v_ip := coalesce(btrim(split_part(v_h ->> 'x-forwarded-for', ',', 1)), 'local');
  if length(coalesce(p_codigo, '')) <> 48 then return jsonb_build_object('status', 'invalido'); end if;
  if (select count(*) from basalto.link_tentativas where origem = v_ip and em > now() - interval '10 minutes') > 30 then return jsonb_build_object('status', 'muitas_tentativas'); end if;
  select * into l from basalto.links where token_hash = basalto.resumo_de(p_codigo);
  if l.id is null then insert into basalto.link_tentativas (origem) values (v_ip); delete from basalto.link_tentativas where em < now() - interval '1 day'; return jsonb_build_object('status', 'invalido'); end if;
  if l.revogado_em is not null or l.expira_em < now() then return jsonb_build_object('status', 'vencido'); end if;
  perform set_config('basalto.empresa', l.empresa, true); perform set_config('basalto.registro', '', true); perform set_config('basalto.ator', 'Cliente pelo link', true); perform set_config('basalto.via', 'portal do cliente', true);
  select * into e from basalto.empresas where chave = l.empresa;
  r := jsonb_build_object('status', 'ok', 'empresa', jsonb_build_object('chave', e.chave, 'nome', e.nome, 'contato', e.dados ->> 'email', 'telefone', e.dados ->> 'telefone'));
  if p_acao = 'abrir' then update basalto.links set usos = usos + 1, ultimo_uso = now() where id = l.id; end if;
  if l.tipo = 'briefing' then
    select * into o from basalto.oportunidades where id = l.alvo_id; select * into b from basalto.briefings where oportunidade_id = o.id; select * into t from basalto.tipologias where chave = o.tipologia;
    if p_acao = 'abrir' then return r || jsonb_build_object('tipo', 'briefing', 'titulo', o.titulo, 'secoes', t.briefing, 'respostas', b.respostas, 'concluido_em', b.concluido_em); end if;
    if p_acao in ('salvar','concluir') then
      if octet_length((p_dados -> 'respostas')::text) > 60000 then return jsonb_build_object('status', 'recusado', 'mensagem', 'Resposta grande demais.'); end if;
      -- só entram perguntas que existem no modelo
      update basalto.briefings set respostas = respostas || coalesce((select jsonb_object_agg(k, v) from jsonb_each(coalesce(p_dados -> 'respostas', '{}')) x(k, v) where k in (select c ->> 'chave' from jsonb_array_elements(t.briefing) s, jsonb_array_elements(s -> 'campos') c)), '{}'), salvo_em = now(), concluido_em = case when p_acao = 'concluir' then now() else concluido_em end where id = b.id;
      if p_acao = 'concluir' then update basalto.oportunidades set proximo_passo = 'Ler o briefing e formar o preço', proximo_em = basalto.hoje() where id = o.id; perform basalto.registrar('briefing.concluir', 'oportunidade', o.id::text, 'O cliente concluiu o briefing'); end if;
      return r;
    end if;
  elsif l.tipo = 'proposta' then
    select * into q from basalto.propostas where id = l.alvo_id for update; select * into o from basalto.oportunidades where id = q.oportunidade_id;
    if q.estado not in ('enviada','vista','aceita') then return jsonb_build_object('status', 'vencido', 'motivo', q.estado); end if;
    if p_acao = 'abrir' then
      if q.estado = 'enviada' then update basalto.propostas set estado = 'vista', vista_em = now() where id = q.id; perform basalto.registrar('proposta.vista', 'proposta', q.numero, 'O cliente abriu a proposta'); end if;
      return r || jsonb_build_object('tipo', 'proposta', 'numero', q.numero, 'revisao', q.revisao, 'titulo', o.titulo, 'valida_ate', q.valida_ate, 'aceita_em', q.aceita_em, 'conteudo', q.conteudo, 'prazo_dias', q.prazo_dias, 'prazo_tipo', q.prazo_tipo, 'parcelas', q.condicoes -> 'parcelas', 'total', basalto.proposta_total(q.id), 'sha256', q.pdf_sha256,
        'itens', (select jsonb_agg(jsonb_build_object('id', i.id, 'descricao', i.descricao, 'tipo', i.tipo, 'valor', i.valor) order by i.ordem) from basalto.proposta_itens i where i.proposta_id = q.id), 'cliente', (select razao_social from basalto.clientes where id = o.cliente_id));
    elsif p_acao = 'pdf' then return r || jsonb_build_object('base64', (select replace(encode(bytes, 'base64'), E'\n', '') from basalto.gerados where id = q.gerado_id), 'nome', q.numero || '.pdf');
    elsif p_acao = 'aceitar' then
      if length(coalesce(basalto.t(p_dados, 'nome'), '')) < 5 then return jsonb_build_object('status', 'recusado', 'mensagem', 'Informe o nome completo de quem aceita.', 'campo', 'nome'); end if;
      if length(coalesce(basalto.digitos(basalto.t(p_dados, 'documento')), '')) not in (11, 14) then return jsonb_build_object('status', 'recusado', 'mensagem', 'Informe o CPF ou o CNPJ de quem aceita.', 'campo', 'documento'); end if;
      if not basalto.b(p_dados, 'concordo') then return jsonb_build_object('status', 'recusado', 'mensagem', 'Marque que leu e concorda.', 'campo', 'concordo'); end if;
      if basalto.t(p_dados, 'sha256') is distinct from q.pdf_sha256 then return jsonb_build_object('status', 'recusado', 'mensagem', 'A proposta mudou desde que a página foi aberta. Recarregue.'); end if;
      perform basalto.proposta_aceitar(q, jsonb_build_object('nome', basalto.t(p_dados, 'nome'), 'documento', basalto.digitos(basalto.t(p_dados, 'documento')), 'forma', 'link', 'destino', l.contato, 'ip', v_ip, 'navegador', left(v_h ->> 'user-agent', 300), 'termos', coalesce(e.parametros ->> 'termos_versao', '1'),
        'opcionais', coalesce((select jsonb_agg(i.id) from basalto.proposta_itens i where i.proposta_id = q.id and i.tipo = 'opcional' and coalesce(p_dados -> 'opcionais', '[]') ? i.id::text), '[]')));
      return r || jsonb_build_object('aceita_em', now());
    end if;
  end if;
  return jsonb_build_object('status', 'desconhecida');
exception
  when sqlstate 'BS001' then get stacked diagnostics v_msg = message_text; return jsonb_build_object('status', 'recusado', 'mensagem', v_msg);
end $$;
comment on function public.basalto_publico(text, text, jsonb) is 'Porta do cliente por link individual (briefing e proposta). O código é guardado só como hash, tem prazo e serve para uma tarefa.';
revoke all on function public.basalto_publico(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.basalto_publico(text, text, jsonb) to anon, authenticated;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('sessao','sessao','{}'), ('convite_aceitar','sessao','{}'), ('convite_criar','humano','{socia}'), ('convite_revogar','humano','{socia}'), ('acesso_mudar','humano','{socia}'), ('admin','leitura','{socia,admin_tecnico}'), ('automacao_salvar','humano','{socia}'), ('empresa_salvar','humano','{socia}'),
  ('conhecimento','leitura','{socia,operacao,financeiro}'), ('norma_salvar','humano','{socia,operacao}'), ('checklist_salvar','humano','{socia}'), ('modelo_salvar','humano','{socia}'), ('bloco_salvar','humano','{socia}'), ('orgao_salvar','humano','{socia}');

-- toda ação registrada tem função, e nenhuma função do esquema é chamável por fora
do $$ declare r record; begin
  for r in select acao from basalto.api_acoes loop
    if to_regprocedure('basalto.f_' || r.acao || '(jsonb)') is null then raise exception 'ação sem função: %', r.acao; end if;
  end loop;
end $$;
select basalto.fechar_tudo();
