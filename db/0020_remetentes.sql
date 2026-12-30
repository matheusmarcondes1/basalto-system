-- ============================================================================
-- 0020 · De quem sai cada mensagem
-- O que o sistema manda para a equipe sai de um endereço só, o do Panorama.
-- O que vai para o cliente sai do endereço de clientes da empresa que atende,
-- pelo próprio Panorama, depois que uma pessoa leu e aprovou.
-- Mensagem para órgão não tem cliente: continua saindo do e-mail de quem escreve.
-- ============================================================================

update basalto.empresas set dados = dados || jsonb_build_object('email_clientes', case chave when 'vitalis' then 'clientes@vitalisarquitetura.com' else 'cliente@basaltolabs.com' end) where chave in ('vitalis','basalto');

alter table basalto.comunicacoes add column de text, add column enviando_em timestamptz, add column falha text;
comment on column basalto.comunicacoes.enviando_em is 'Preenchido enquanto a função manda. Passados dois minutos sem resposta, a pessoa pode tentar de novo.';

create or replace function basalto.email_clientes(p_empresa text) returns text language sql stable security definer set search_path = '' as $$
  select lower(basalto.t(dados, 'email_clientes')) from basalto.empresas where chave = p_empresa $$;

-- só envia quem é do domínio da empresa: endereço de fora seria recusado ou iria para o spam
create or replace function basalto.f_empresa_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.empresas; v text := lower(basalto.t(p -> 'dados', 'email_clientes'));
begin
  select * into e from basalto.empresas where chave = basalto.emp() for update;
  if v is not null then
    if v !~ '^[a-z0-9]([a-z0-9._-]*[a-z0-9])?@[a-z0-9.-]+$' or not exists (select 1 from basalto.dominios_email d where d.empresa = e.chave and d.dominio = split_part(v, '@', 2)) then
      perform basalto.recusa('Use um endereço ' || coalesce((select string_agg('@' || d.dominio, ' ou ' order by d.dominio) from basalto.dominios_email d where d.empresa = e.chave), 'da empresa') || '. É dele que a mensagem sai.', 'email_clientes'); end if;
    if exists (select 1 from basalto.emails_casa c where c.endereco = v and c.estado <> 'desligado') then perform basalto.recusa('Este endereço é de uma pessoa da equipe. Use um da empresa.', 'email_clientes'); end if;
    p := jsonb_set(p, '{dados,email_clientes}', to_jsonb(v));
  end if;
  update basalto.empresas set razao_social = coalesce(basalto.t(p, 'razao_social'), razao_social), documento = coalesce(basalto.digitos(basalto.t(p, 'documento')), documento), dados = dados || coalesce(p -> 'dados', '{}'), parametros = parametros || coalesce(p -> 'parametros', '{}') where chave = e.chave;
  perform basalto.registrar('empresa.salvar', 'empresa', e.chave, 'Configuração atualizada', jsonb_build_object('parametros', e.parametros), jsonb_build_object('parametros', p -> 'parametros')); return '{}';
end $$;

-- o endereço da empresa não vira o de uma pessoa: quem o tivesse receberia a resposta dos clientes
create or replace function basalto.apelido_da_empresa() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.apelido in ('cliente','clientes','panorama') or exists (select 1 from basalto.empresas e where new.apelido || '@' || new.dominio in (lower(e.dados ->> 'email_clientes'), lower(e.dados ->> 'email'))) then
    perform basalto.recusa('Este nome é da empresa. Use o seu, como nome.sobrenome.', 'apelido'); end if;
  return new;
end $$;
create trigger apelido_da_empresa before insert or update of apelido, dominio on basalto.emails_casa for each row when (new.apelido is not null) execute function basalto.apelido_da_empresa();

create or replace function basalto.f_mensagens(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object('mensagens', coalesce((select jsonb_agg(to_jsonb(x)) from (
    select m.id, m.canal, m.direcao, m.para, m.assunto, m.corpo, m.modelo, m.estado, m.autor_tipo, m.automacao, (select nome from basalto.automacoes au where au.empresa = m.empresa and au.chave = m.automacao) automacao_nome, m.ocorreu_em, m.criado_em, basalto.nome_de(m.registro) quem, basalto.nome_de(m.aprovada_por) aprovada_por, coalesce(c.nome_fantasia, c.razao_social) cliente, m.cliente_id, k.nome contato, pr.codigo projeto, o.codigo oportunidade, c.situacao cliente_situacao,
      coalesce(m.falha, case when m.estado = 'aprovada' and m.enviando_em < now() - interval '2 minutes' then 'O resultado do envio não voltou, e a mensagem pode ter saído. Confira com o cliente antes de mandar de novo.' end) falha,
      case when m.estado in ('rascunho','aguarda_aprovacao','aprovada') then case when m.canal = 'email' and m.direcao = 'saida' and m.cliente_id is not null then basalto.email_clientes(m.empresa) end else m.de end de
    from basalto.comunicacoes m left join basalto.clientes c on c.id = m.cliente_id left join basalto.contatos k on k.id = m.contato_id left join basalto.projetos pr on pr.id = m.projeto_id left join basalto.oportunidades o on o.id = m.oportunidade_id
    where m.empresa = basalto.emp() and (basalto.tem('socia') or m.oportunidade_id is null) order by m.estado in ('aguarda_aprovacao','aprovada') desc, m.ocorreu_em desc limit 300) x), '[]'),
    'modelos', coalesce((select jsonb_agg(jsonb_build_object('chave', chave, 'nome', nome, 'canal', canal) order by nome) from basalto.modelos_mensagem where empresa = basalto.emp()), '[]')) $$;

-- Ato humano: a pessoa leu e mandou sair. Quem entrega é a função basalto-acesso, que conta aqui o resultado
create or replace function basalto.f_mensagem_enviar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.comunicacoes; v_de text := basalto.email_clientes(basalto.emp());
begin
  select * into m from basalto.comunicacoes where id = basalto.u(p, 'id') and empresa = basalto.emp() for update;
  if not found then perform basalto.recusa('Mensagem não encontrada.'); end if;
  if m.canal <> 'email' or m.direcao <> 'saida' or m.cliente_id is null then perform basalto.recusa('Só e-mail para cliente sai pelo Panorama.'); end if;
  if m.estado not in ('rascunho','aguarda_aprovacao','aprovada') then perform basalto.recusa('Esta mensagem já saiu ou foi cancelada.'); end if;
  if m.enviando_em > now() - interval '2 minutes' then perform basalto.recusa('Esta mensagem já está saindo. Espere um instante.'); end if;
  if v_de is null then perform basalto.recusa('Falta o e-mail para clientes. Preencha em Administração, Empresa.'); end if;
  if (select situacao from basalto.clientes where id = m.cliente_id) = 'nao_contatar' then perform basalto.recusa('Este cliente pediu para não ser contatado.'); end if;
  if coalesce(m.assunto, '') || m.corpo ~ '\[[a-z_]{2,40}\]' then perform basalto.recusa('Ainda há campo entre colchetes. Preencha antes de enviar.', 'corpo'); end if;
  if coalesce(btrim(m.para), '') !~ '^[^@\s,;<>]+@[^@\s,;<>]+\.[^@\s,;<>]+$' then perform basalto.recusa('Falta o e-mail de quem recebe, ou ele está incompleto.', 'para'); end if;
  if coalesce(btrim(m.assunto), '') = '' then perform basalto.recusa('Escreva o assunto antes de enviar.', 'assunto'); end if;
  update basalto.comunicacoes set estado = 'aprovada', aprovada_por = basalto.eu(), enviando_em = now(), falha = null where id = m.id;
  perform basalto.registrar('mensagem.aprovar', 'comunicacao', m.id::text, 'Para sair de ' || v_de || ': ' || btrim(m.assunto));
  return jsonb_build_object('id', m.id, 'de', v_de, 'nome', (select nome from basalto.empresas where chave = m.empresa), 'para', btrim(m.para), 'assunto', btrim(m.assunto), 'corpo', m.corpo);
end $$;

-- o que aconteceu com o envio. Se não saiu, a mensagem volta a esperar a pessoa, com o motivo
create or replace function basalto.mensagem_saiu(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.comunicacoes;
begin
  select * into m from basalto.comunicacoes where id = basalto.u(p, 'id') and enviando_em is not null for update;
  if not found then return '{"status":"desconhecido"}'; end if;
  perform set_config('basalto.empresa', m.empresa, true), set_config('basalto.registro', coalesce(m.aprovada_por::text, ''), true), set_config('basalto.via', 'portal', true);
  if basalto.b(p, 'saiu') then
    update basalto.comunicacoes set estado = 'enviada', de = basalto.t(p, 'de'), ocorreu_em = now(), enviando_em = null, falha = null where id = m.id;
    if m.projeto_id is not null then perform basalto.toca_projeto(m.projeto_id); perform basalto.registrar('mensagem.enviar', 'projeto', (select codigo from basalto.projetos where id = m.projeto_id), 'E-mail enviado de ' || basalto.t(p, 'de') || ': ' || m.assunto);
    else perform basalto.registrar('mensagem.enviar', 'comunicacao', m.id::text, 'E-mail enviado de ' || basalto.t(p, 'de') || ': ' || m.assunto); end if;
  else
    update basalto.comunicacoes set estado = 'aguarda_aprovacao', aprovada_por = null, enviando_em = null, falha = left(coalesce(basalto.t(p, 'falha'), 'Não saiu.'), 300) where id = m.id;
    perform basalto.registrar('mensagem.falhar', 'comunicacao', m.id::text, 'Não saiu: ' || m.assunto);
  end if;
  return '{"status":"ok"}';
end $$;

-- a porta da função continua a mesma; o resultado do envio entra por ela com o nome dele
alter function public.basalto_servico(text, jsonb) rename to servico_cadastro;
alter function public.servico_cadastro(text, jsonb) set schema basalto;
revoke all on function basalto.servico_cadastro(text, jsonb) from service_role;
create function public.basalto_servico(p_acao text, p_dados jsonb default '{}'::jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select case when p_acao = 'mensagem_saiu' then basalto.mensagem_saiu(p_dados) else basalto.servico_cadastro(p_acao, p_dados) end $$;
comment on function public.basalto_servico(text, jsonb) is 'Porta da função basalto-acesso. Só a chave de serviço executa; navegador e conector, nunca.';
revoke all on function public.basalto_servico(text, jsonb) from public, anon, authenticated;
grant execute on function public.basalto_servico(text, jsonb) to service_role;

-- na página do cliente, o contato também é o endereço de clientes
create or replace function basalto.com_contato(r jsonb) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when r #>> '{empresa,chave}' is null then r else jsonb_set(r, '{empresa,contato}', coalesce(to_jsonb(basalto.email_clientes(r #>> '{empresa,chave}')), r #> '{empresa,contato}', 'null')) end $$;
create or replace function public.basalto_publico(p_acao text, p_codigo text, p_dados jsonb default '{}'::jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select case when p_acao = 'convite' then basalto.convite_publico(p_codigo) else basalto.com_contato(basalto.publico_link(p_acao, p_codigo, p_dados)) end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values ('mensagem_enviar','humano','{socia}');
select basalto.fechar_tudo();
