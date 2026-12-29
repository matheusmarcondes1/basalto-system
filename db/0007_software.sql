-- ============================================================================
-- 0007 · PROCESSOS DA BASALTO: ciclos, versões, chamados, ambientes técnicos
--
-- Mesma ideia do pré-protocolo da Vitalis: nada vai para o cliente sem
-- conferência, aceite e responsável. Aqui o "órgão" é o cliente homologando,
-- e o "protocolo" é a publicação.
-- ============================================================================
create or replace function basalto.so_basalto() returns void language plpgsql stable set search_path = '' as $$
begin if basalto.emp() is distinct from 'basalto' then perform basalto.recusa('Este recurso é do ambiente da Basalto.'); end if; end $$;

create or replace function basalto.ciclo_resumo(x basalto.ciclos) returns jsonb language sql stable security definer set search_path = '' as $$
  select to_jsonb(x) || jsonb_build_object('projeto', pr.codigo, 'projeto_nome', pr.nome,
    'atividades', (select jsonb_build_object('total', count(*), 'feitas', count(*) filter (where a.estado = 'concluida'), 'estimado_min', coalesce(sum(a.estimativa_min), 0), 'feito_min', coalesce(sum(a.estimativa_min) filter (where a.estado = 'concluida'), 0)) from basalto.atividades a where a.ciclo_id = x.id and not a.arquivada),
    'minutos', (select coalesce(sum(h.minutos), 0) from basalto.horas h where h.projeto_id = x.projeto_id and h.dia between x.inicio and x.fim))
  from basalto.projetos pr where pr.id = x.projeto_id $$;
create or replace function basalto.versao_resumo(x basalto.versoes) returns jsonb language sql stable security definer set search_path = '' as $$
  select to_jsonb(x) || jsonb_build_object('projeto', pr.codigo, 'projeto_nome', pr.nome, 'cliente', coalesce(c.nome_fantasia, c.razao_social), 'publicada_por_nome', basalto.nome_de(x.publicada_por),
    'chamados', (select count(*) from basalto.chamados h where h.versao_id = x.id),
    'conferencia', (select jsonb_build_object('id', k.id, 'concluida_em', k.concluida_em, 'placar', basalto.conferencia_placar(k.id)) from basalto.conferencias k where k.versao_id = x.id and k.momento = 'pre_publicacao' order by k.criado_em desc limit 1))
  from basalto.projetos pr left join basalto.clientes c on c.id = pr.cliente_id where pr.id = x.projeto_id $$;

create or replace function basalto.f_entregas(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object(
    'ciclos', coalesce((select jsonb_agg(basalto.ciclo_resumo(x) order by x.estado = 'encerrado', x.inicio desc) from basalto.ciclos x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = basalto.emp()), '[]'),
    'versoes', coalesce((select jsonb_agg(basalto.versao_resumo(x) order by x.publicada_em desc nulls first, x.prevista_em nulls last) from basalto.versoes x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = basalto.emp()), '[]'),
    'ambientes', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('projeto', pr.codigo, 'projeto_nome', pr.nome) order by x.vence_em nulls last, x.nome) from basalto.ambientes_tecnicos x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = basalto.emp()), '[]'),
    'componentes', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('projeto', pr.codigo) order by x.autorizado, x.nome) from basalto.componentes x join basalto.projetos pr on pr.id = x.projeto_id where pr.empresa = basalto.emp()), '[]')) $$;

create or replace function basalto.f_ciclo_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); c basalto.ciclos; v text := basalto.t(p, 'estado'); n integer;
begin
  perform basalto.so_basalto();
  if basalto.u(p, 'id') is null then
    if basalto.t(p, 'objetivo') is null then perform basalto.recusa('Escreva o objetivo do ciclo em uma frase.', 'objetivo'); end if;
    if basalto.d(p, 'inicio') is null or basalto.d(p, 'fim') is null then perform basalto.recusa('Informe início e fim.', 'inicio'); end if;
    select coalesce(max(numero), 0) + 1 into n from basalto.ciclos where projeto_id = pr.id;
    insert into basalto.ciclos (projeto_id, numero, objetivo, inicio, fim, horas_previstas) values (pr.id, n, basalto.t(p, 'objetivo'), basalto.d(p, 'inicio'), basalto.d(p, 'fim'), basalto.n(p, 'horas_previstas')) returning * into c;
    perform basalto.registrar('ciclo.criar', 'projeto', pr.codigo, 'Ciclo ' || n || ': ' || c.objetivo);
  else
    select * into c from basalto.ciclos where id = basalto.u(p, 'id') and projeto_id = pr.id for update;
    if not found then perform basalto.recusa('Ciclo não encontrado.'); end if;
    if v = 'ativo' and exists (select 1 from basalto.ciclos where projeto_id = pr.id and estado = 'ativo' and id <> c.id) then perform basalto.recusa('Já há um ciclo ativo neste projeto. Encerre-o antes.'); end if;
    if v = 'encerrado' and c.estado <> 'encerrado' then
      if basalto.t(p, 'resultado') is null then perform basalto.recusa('Escreva o que foi entregue no ciclo.', 'resultado'); end if;
      -- o que não terminou volta para a fila, sem se perder
      update basalto.atividades set ciclo_id = null, estado = case when estado = 'backlog' then estado else 'a_fazer' end where ciclo_id = c.id and estado <> 'concluida';
    end if;
    update basalto.ciclos set objetivo = coalesce(basalto.t(p, 'objetivo'), objetivo), inicio = coalesce(basalto.d(p, 'inicio'), inicio), fim = coalesce(basalto.d(p, 'fim'), fim), horas_previstas = coalesce(basalto.n(p, 'horas_previstas'), horas_previstas), estado = coalesce(v, estado),
      resultado = coalesce(basalto.t(p, 'resultado'), resultado), aprendizado = coalesce(basalto.t(p, 'aprendizado'), aprendizado) where id = c.id returning * into c;
    perform basalto.registrar('ciclo.salvar', 'projeto', pr.codigo, 'Ciclo ' || c.numero || ': ' || c.estado);
  end if;
  perform basalto.toca_projeto(pr.id); return jsonb_build_object('id', c.id, 'numero', c.numero);
end $$;

create or replace function basalto.f_versao_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); x basalto.versoes; v text := basalto.t(p, 'estado');
begin
  perform basalto.so_basalto();
  if basalto.u(p, 'id') is null then
    if basalto.t(p, 'titulo') is null then perform basalto.recusa('Dê um título à versão.', 'titulo'); end if;
    if coalesce(basalto.t(p, 'numero'), '') !~ '^[0-9]+\.[0-9]+\.[0-9]+$' then perform basalto.recusa('Use o formato 1.2.0.', 'numero'); end if;
    insert into basalto.versoes (projeto_id, ciclo_id, numero, titulo, notas, prevista_em) values (pr.id, basalto.u(p, 'ciclo_id'), basalto.t(p, 'numero'), basalto.t(p, 'titulo'), basalto.t(p, 'notas'), basalto.d(p, 'prevista_em')) returning * into x;
    perform basalto.registrar('versao.criar', 'projeto', pr.codigo, 'Versão ' || x.numero || ': ' || x.titulo);
  else
    select * into x from basalto.versoes where id = basalto.u(p, 'id') and projeto_id = pr.id for update;
    if not found then perform basalto.recusa('Versão não encontrada.'); end if;
    if x.estado in ('publicada','revertida') then perform basalto.recusa('Versão publicada não muda. Crie a próxima.'); end if;
    if v is not null and v not in ('planejada','em_construcao','em_homologacao') then perform basalto.recusa('Aprovar e publicar são atos próprios.'); end if;
    if v = 'em_homologacao' and coalesce(basalto.t(p, 'notas'), x.notas) is null then perform basalto.recusa('Escreva o que muda nesta versão antes de pedir a homologação.', 'notas'); end if;
    if v = 'em_homologacao' and not exists (select 1 from basalto.ambientes_tecnicos where projeto_id = pr.id and tipo = 'homologacao') then perform basalto.recusa('Cadastre o ambiente de homologação do projeto: é lá que o cliente confere.'); end if;
    update basalto.versoes set titulo = coalesce(basalto.t(p, 'titulo'), titulo), notas = coalesce(basalto.t(p, 'notas'), notas), prevista_em = coalesce(basalto.d(p, 'prevista_em'), prevista_em), ciclo_id = coalesce(basalto.u(p, 'ciclo_id'), ciclo_id), plano_volta = coalesce(basalto.t(p, 'plano_volta'), plano_volta),
      estado = coalesce(v, estado), homologar_ate = case when v = 'em_homologacao' then basalto.soma_dias(basalto.hoje(), coalesce((basalto.param('homologacao_dias'))::text::integer, 5)) else homologar_ate end,
      aprovacao = case when v is not null then null else aprovacao end, aprovada_em = case when v is not null then null else aprovada_em end where id = x.id returning * into x;
    perform basalto.registrar('versao.salvar', 'projeto', pr.codigo, 'Versão ' || x.numero || ': ' || replace(x.estado, '_', ' '));
    if v = 'em_homologacao' then
      if (basalto.automacao_pode('homologacao_avisa_cliente', x.id::text || ':' || coalesce(x.homologar_ate::text, ''))).chave is not null then
        perform basalto.mensagem_preparar('homologacao', jsonb_build_object('codigo', pr.codigo, 'versao', x.numero, 'notas', x.notas, 'link', coalesce((select url from basalto.ambientes_tecnicos where projeto_id = pr.id and tipo = 'homologacao' limit 1), ''), 'data', basalto.fmt_d(x.homologar_ate)),
          jsonb_build_object('cliente_id', pr.cliente_id, 'projeto_id', pr.id, 'papel_contato', 'decide'), 'B-07'); end if;
      if pr.situacao = 'em_andamento' then perform basalto.projeto_situar(pr, 'aguarda_cliente', 'Homologação da versão ' || x.numero); end if;
    end if;
  end if;
  perform basalto.toca_projeto(pr.id); return jsonb_build_object('id', x.id);
end $$;
-- Ato humano: o aceite da homologação, com nome e prova
create or replace function basalto.f_versao_aprovar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.versoes; pr basalto.projetos;
begin
  select v.* into x from basalto.versoes v join basalto.projetos z on z.id = v.projeto_id where v.id = basalto.u(p, 'id') and z.empresa = basalto.emp() for update of v;
  if x.estado is distinct from 'em_homologacao' then perform basalto.recusa('O aceite entra numa versão em homologação.'); end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Quem aprovou pelo cliente?', 'nome'); end if;
  if basalto.t(p, 'prova') is null then perform basalto.recusa('Informe a prova: link do e-mail, da mensagem ou da ata.', 'prova'); end if;
  update basalto.versoes set estado = 'aprovada', aprovada_em = now(), aprovacao = jsonb_build_object('nome', basalto.t(p, 'nome'), 'prova', basalto.t(p, 'prova'), 'registrado_por', basalto.eu()) where id = x.id;
  select * into pr from basalto.projetos where id = x.projeto_id for update;
  perform basalto.registrar('versao.aprovar', 'projeto', pr.codigo, 'Versão ' || x.numero || ' homologada por ' || basalto.t(p, 'nome'));
  if pr.situacao = 'aguarda_cliente' then perform basalto.projeto_situar(pr, 'em_andamento', null); end if;
  perform basalto.gatilho_ocorreu(pr.id, 'homologacao'); return '{}';
end $$;
create or replace function basalto.versao_pendencias(x basalto.versoes) returns text[] language plpgsql stable security definer set search_path = '' as $$
declare r text[] := '{}';
begin
  if x.aprovacao is null then r := r || 'falta o aceite do cliente'::text; end if;
  if x.plano_volta is null then r := r || 'falta o plano de volta'::text; end if;
  if not exists (select 1 from basalto.conferencias where versao_id = x.id and momento = 'pre_publicacao' and concluida_em is not null) then r := r || 'falta concluir a conferência antes de publicar'::text; end if;
  if not exists (select 1 from basalto.ambientes_tecnicos where projeto_id = x.projeto_id and tipo = 'producao') then r := r || 'falta cadastrar o ambiente de produção'::text; end if;
  if exists (select 1 from basalto.componentes where projeto_id = x.projeto_id and not autorizado) then r := r || 'há componente reaproveitado sem autorização registrada'::text; end if;
  return r;
end $$;
-- Ato humano: publicar
create or replace function basalto.f_versao_publicar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.versoes; pr basalto.projetos; r text[];
begin
  select v.* into x from basalto.versoes v join basalto.projetos z on z.id = v.projeto_id where v.id = basalto.u(p, 'id') and z.empresa = basalto.emp() for update of v;
  if not found then perform basalto.recusa('Versão não encontrada.'); end if;
  if x.estado in ('publicada','revertida') then perform basalto.recusa('Esta versão já foi publicada.'); end if;
  r := basalto.versao_pendencias(x);
  if array_length(r, 1) > 0 then perform basalto.recusa('Ainda não dá para publicar: ' || array_to_string(r, '; ') || '.'); end if;
  update basalto.versoes set estado = 'publicada', publicada_em = now(), publicada_por = basalto.eu() where id = x.id;
  update basalto.ambientes_tecnicos set versao_atual = x.numero where projeto_id = x.projeto_id and tipo = 'producao';
  update basalto.chamados set estado = 'resolvido', resolvido_em = now(), solucao = coalesce(solucao, 'Resolvido na versão ' || x.numero) where versao_id = x.id and estado not in ('resolvido','fechado');
  select * into pr from basalto.projetos where id = x.projeto_id for update;
  perform basalto.toca_projeto(pr.id); perform basalto.registrar('versao.publicar', 'projeto', pr.codigo, 'Versão ' || x.numero || ' publicada');
  perform basalto.gatilho_ocorreu(pr.id, 'publicacao'); return '{}';
end $$;
create or replace function basalto.f_versao_reverter(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare x basalto.versoes; pr basalto.projetos; v_ant text;
begin
  select v.* into x from basalto.versoes v join basalto.projetos z on z.id = v.projeto_id where v.id = basalto.u(p, 'id') and z.empresa = basalto.emp() for update of v;
  if x.estado is distinct from 'publicada' then perform basalto.recusa('Só uma versão publicada pode ser revertida.'); end if;
  if basalto.t(p, 'motivo') is null then perform basalto.recusa('Diga o que aconteceu.', 'motivo'); end if;
  update basalto.versoes set estado = 'revertida', revertida_motivo = basalto.t(p, 'motivo') where id = x.id;
  select numero into v_ant from basalto.versoes where projeto_id = x.projeto_id and estado = 'publicada' order by publicada_em desc limit 1;
  update basalto.ambientes_tecnicos set versao_atual = v_ant where projeto_id = x.projeto_id and tipo = 'producao';
  select * into pr from basalto.projetos where id = x.projeto_id;
  perform basalto.atividade_criar('Entender a volta da versão ' || x.numero, jsonb_build_object('projeto_id', pr.id, 'responsavel', pr.responsavel, 'urgente', true, 'origem_tipo', 'versao', 'origem_id', x.id, 'descricao', basalto.t(p, 'motivo'), 'itens', '["O que aconteceu, com horário","Por que a conferência não pegou","O que muda no checklist"]'::jsonb));
  perform basalto.registrar('versao.reverter', 'projeto', pr.codigo, 'Versão ' || x.numero || ' revertida: ' || basalto.t(p, 'motivo')); return '{}';
end $$;

-- ---------- chamados ----------
create or replace function basalto.f_chamados(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('chamados', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select h.*, pr.codigo projeto, pr.nome projeto_nome, coalesce(c.nome_fantasia, c.razao_social) cliente, v.numero versao, a.codigo atividade, (select coalesce(sum(minutos), 0) from basalto.horas o where o.chamado_id = h.id) minutos
    from basalto.chamados h join basalto.projetos pr on pr.id = h.projeto_id left join basalto.clientes c on c.id = pr.cliente_id left join basalto.versoes v on v.id = h.versao_id left join basalto.atividades a on a.id = h.atividade_id
    where h.empresa = basalto.emp() order by h.estado in ('resolvido','fechado'), h.resolver_ate nulls last, h.numero desc) x), '[]')) $$;
create or replace function basalto.f_chamado_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); h basalto.chamados; v_sla jsonb; v_sev text := coalesce(basalto.t(p, 'severidade'), 'media'); v text := basalto.t(p, 'estado'); a basalto.atividades;
begin
  perform basalto.so_basalto(); v_sla := coalesce(basalto.param('sla') -> v_sev, '{}');
  if basalto.u(p, 'id') is null then
    if basalto.t(p, 'titulo') is null then perform basalto.recusa('Resuma o chamado em uma linha.', 'titulo'); end if;
    if basalto.t(p, 'tipo') is null then perform basalto.recusa('Escolha o tipo.', 'tipo'); end if;
    insert into basalto.chamados (empresa, numero, projeto_id, tipo, severidade, titulo, descricao, relator, cobravel, responder_ate, resolver_ate)
    values (pr.empresa, basalto.proximo(pr.empresa, 'chamado'), pr.id, basalto.t(p, 'tipo'), v_sev, basalto.t(p, 'titulo'), basalto.t(p, 'descricao'), basalto.t(p, 'relator'), basalto.b(p, 'cobravel', basalto.t(p, 'tipo') = 'melhoria'),
      now() + make_interval(hours => (v_sla ->> 'responder_h')::integer), now() + make_interval(hours => (v_sla ->> 'resolver_h')::integer)) returning * into h;
    a := basalto.atividade_criar(h.codigo || ' ' || h.titulo, jsonb_build_object('projeto_id', pr.id, 'responsavel', coalesce(basalto.i(p, 'responsavel'), pr.responsavel), 'urgente', v_sev = 'critica', 'prazo', (h.resolver_ate at time zone 'America/Sao_Paulo')::date, 'origem_tipo', 'chamado', 'origem_id', h.id, 'descricao', h.descricao));
    update basalto.chamados set atividade_id = a.id where id = h.id;
    perform basalto.registrar('chamado.abrir', 'projeto', pr.codigo, h.codigo || ' (' || v_sev || '): ' || h.titulo);
  else
    select * into h from basalto.chamados where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
    if not found then perform basalto.recusa('Chamado não encontrado.'); end if;
    if v in ('resolvido','fechado') and coalesce(basalto.t(p, 'solucao'), h.solucao) is null then perform basalto.recusa('Escreva a solução.', 'solucao'); end if;
    if v in ('resolvido','fechado') and h.tipo in ('defeito','incidente') and coalesce(basalto.t(p, 'causa'), h.causa) is null then perform basalto.recusa('Escreva a causa: é ela que evita o próximo.', 'causa'); end if;
    if basalto.u(p, 'versao_id') is not null and not exists (select 1 from basalto.versoes where id = basalto.u(p, 'versao_id') and projeto_id = h.projeto_id) then perform basalto.recusa('Versão de outro projeto.', 'versao_id'); end if;
    update basalto.chamados set titulo = coalesce(basalto.t(p, 'titulo'), titulo), descricao = coalesce(basalto.t(p, 'descricao'), descricao), severidade = coalesce(basalto.t(p, 'severidade'), severidade), cobravel = basalto.b(p, 'cobravel', cobravel), versao_id = coalesce(basalto.u(p, 'versao_id'), versao_id),
      causa = coalesce(basalto.t(p, 'causa'), causa), solucao = coalesce(basalto.t(p, 'solucao'), solucao), estado = coalesce(v, estado), respondido_em = case when v is not null and v <> 'novo' then coalesce(respondido_em, now()) else respondido_em end,
      resolvido_em = case when v in ('resolvido','fechado') then coalesce(resolvido_em, now()) when v is not null then null else resolvido_em end,
      responder_ate = case when basalto.t(p, 'severidade') is not null and basalto.t(p, 'severidade') <> severidade then aberto_em + make_interval(hours => (v_sla ->> 'responder_h')::integer) else responder_ate end,
      resolver_ate = case when basalto.t(p, 'severidade') is not null and basalto.t(p, 'severidade') <> severidade then aberto_em + make_interval(hours => (v_sla ->> 'resolver_h')::integer) else resolver_ate end where id = h.id;
    if v in ('resolvido','fechado') then perform basalto.atividades_resolver('chamado', h.id); end if;
    perform basalto.registrar('chamado.salvar', 'projeto', pr.codigo, h.codigo || coalesce(': ' || replace(v, '_', ' '), ' atualizado'));
  end if;
  perform basalto.toca_projeto(pr.id); return jsonb_build_object('id', h.id, 'codigo', h.codigo);
end $$;

-- ---------- ambientes técnicos: ONDE está a credencial, nunca a credencial ----------
create or replace function basalto.f_ambiente_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_id uuid := basalto.u(p, 'id');
begin
  perform basalto.so_basalto();
  if basalto.b(p, 'remover') then delete from basalto.ambientes_tecnicos where id = v_id and projeto_id = pr.id; perform basalto.registrar('ambiente.remover', 'projeto', pr.codigo, basalto.t(p, 'nome')); return '{}'; end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Dê um nome ao ambiente.', 'nome'); end if;
  if basalto.t(p, 'tipo') is null then perform basalto.recusa('Escolha o tipo.', 'tipo'); end if;
  if concat_ws(' ', basalto.t(p, 'cofre_ref'), basalto.t(p, 'observacao'), basalto.t(p, 'url')) ~* '(senha|password|passwd|secret|token|api[_-]?key)\s*[:=]|sk_live|sk-ant|ghp_|eyJ[A-Za-z0-9_-]{20}|service_role|://[^/@\s]+:[^/@\s]+@' then
    perform basalto.recusa('Isto parece uma credencial. Guarde no cofre e escreva aqui só onde ela está.', 'cofre_ref'); end if;
  if v_id is null then insert into basalto.ambientes_tecnicos (projeto_id, tipo, nome) values (pr.id, basalto.t(p, 'tipo'), basalto.t(p, 'nome')) returning id into v_id; end if;
  update basalto.ambientes_tecnicos set tipo = basalto.t(p, 'tipo'), nome = basalto.t(p, 'nome'), url = basalto.t(p, 'url'), repositorio = basalto.t(p, 'repositorio'), hospedagem = basalto.t(p, 'hospedagem'), titular = basalto.t(p, 'titular'), custo_mensal = basalto.n(p, 'custo_mensal'),
    vence_em = basalto.d(p, 'vence_em'), cofre_ref = basalto.t(p, 'cofre_ref'), copia_em = basalto.d(p, 'copia_em'), observacao = basalto.t(p, 'observacao') where id = v_id and projeto_id = pr.id;
  perform basalto.registrar('ambiente.salvar', 'projeto', pr.codigo, 'Ambiente: ' || basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;
create or replace function basalto.f_componente_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare pr basalto.projetos := basalto.projeto_de(p); v_id uuid := basalto.u(p, 'id'); v_ok boolean := basalto.b(p, 'autorizado');
begin
  perform basalto.so_basalto();
  if basalto.b(p, 'remover') then delete from basalto.componentes where id = v_id and projeto_id = pr.id; perform basalto.registrar('componente.remover', 'projeto', pr.codigo, basalto.t(p, 'nome')); return '{}'; end if;
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Diga o que foi reaproveitado.', 'nome'); end if;
  if basalto.t(p, 'origem') is null then perform basalto.recusa('Diga de onde veio.', 'origem'); end if;
  if v_ok and basalto.t(p, 'licenca') is null and basalto.t(p, 'autorizacao_ref') is null then perform basalto.recusa('Para marcar como autorizado, informe a licença ou o documento que autoriza.', 'licenca'); end if;
  if v_id is null then insert into basalto.componentes (projeto_id, nome, origem) values (pr.id, basalto.t(p, 'nome'), basalto.t(p, 'origem')) returning id into v_id; end if;
  update basalto.componentes set nome = basalto.t(p, 'nome'), origem = basalto.t(p, 'origem'), versao = basalto.t(p, 'versao'), licenca = basalto.t(p, 'licenca'), uso = basalto.t(p, 'uso'), autorizado = v_ok, autorizacao_ref = basalto.t(p, 'autorizacao_ref') where id = v_id and projeto_id = pr.id;
  perform basalto.registrar('componente.salvar', 'projeto', pr.codigo, 'Componente: ' || basalto.t(p, 'nome')); return jsonb_build_object('id', v_id);
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('entregas','leitura','{socia,operacao}'), ('ciclo_salvar','escrita','{socia,operacao}'), ('versao_salvar','escrita','{socia,operacao}'), ('versao_aprovar','humano','{socia}'), ('versao_publicar','humano','{socia}'), ('versao_reverter','humano','{socia}'),
  ('chamados','leitura','{socia,operacao}'), ('chamado_salvar','escrita','{socia,operacao}'), ('ambiente_salvar','escrita','{socia,operacao}'), ('componente_salvar','escrita','{socia,operacao}');
