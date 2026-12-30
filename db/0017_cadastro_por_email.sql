-- ============================================================================
-- 0017 · CADASTRO POR E-MAIL
-- Quem administra informa o e-mail. A pessoa recebe um link, cria a conta,
-- preenche os dados pessoais, confirma o e-mail e escolhe o endereço da casa,
-- que passa a ser o de entrar.
-- O que vem de fora (a conta, o Cloudflare) é gravado só pela função
-- basalto-acesso, por uma porta que o navegador não alcança.
-- ============================================================================
alter table basalto.convites add column email text, add column enviado_em timestamptz, add column envios integer not null default 0,
  add constraint convite_email_ck check (email is null or (email = lower(email) and email ~ '^[^@\s<>"]+@[^@\s<>"]+\.[a-z]{2,}$' and length(email) <= 254));
create index convites_email_ix on basalto.convites (email) where email is not null and usado_em is null;
alter table basalto.membros add column pede_cadastro boolean not null default false;   -- entrou por e-mail e é da casa: completa a ficha

-- a ficha que a própria pessoa preenche. Quem vê: ela, a sociedade e o financeiro
create table basalto.fichas (
  registro    integer primary key references basalto.membros(registro),
  documento   text not null check (documento ~ '^[0-9]{11}$'),
  nascimento  date not null, telefone text not null, endereco text not null,
  conselho    text, pix text, emergencia_nome text, emergencia_telefone text,
  criado_em   timestamptz not null default now(), atualizado_em timestamptz not null default now(),
  constraint fichas_documento_uk unique (documento)
);

-- de quem é cada domínio e quem cria o endereço nele
create table basalto.dominios_email (
  dominio text primary key check (dominio ~ '^[a-z0-9.-]+\.[a-z]{2,}$'),
  empresa text not null references basalto.empresas(chave),
  meio    text not null check (meio in ('cloudflare','manual'))   -- cloudflare: o Panorama cria o redirecionamento; manual: alguém cria no provedor
);
insert into basalto.dominios_email values ('basaltolabs.com','basalto','cloudflare'), ('vitalisarquitetura.com','vitalis','manual');

create table basalto.emails_casa (
  id          uuid primary key default gen_random_uuid(),
  registro    integer not null references basalto.membros(registro),
  pessoal     text not null,                                       -- para onde a mensagem segue
  apelido     text check (apelido ~ '^[a-z0-9]([a-z0-9._-]{0,38}[a-z0-9])$' and apelido !~ '[._-]{2}'),
  dominio     text references basalto.dominios_email(dominio),
  endereco    text generated always as (apelido || '@' || dominio) stored,
  estado      text not null default 'verificando' check (estado in ('verificando','confirmado','escolhido','pedido','ativo','desligado')),
  destino_id  text, regra_id text,                                 -- como o Cloudflare chama os dois
  criado_em   timestamptz not null default now(), confirmado_em timestamptz, ativo_em timestamptz, desligado_em timestamptz,
  constraint email_casa_ck check (estado not in ('escolhido','pedido','ativo') or (apelido is not null and dominio is not null))
);
create unique index emails_casa_pessoa_uk on basalto.emails_casa (registro) where estado <> 'desligado';
create unique index emails_casa_endereco_uk on basalto.emails_casa (endereco) where estado in ('escolhido','pedido','ativo');

-- ---------- convite ----------
create or replace function basalto.f_convite_criar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_papel text := basalto.t(p, 'papel'); v_fim date := basalto.d(p, 'vence_em'); v text; v_onde text[] := basalto.lista(p, 'ambientes'); x text; v_aqui text := basalto.emp(); v_pode boolean; v_email text := lower(basalto.t(p, 'email')); v_id uuid; v_acessos jsonb;
begin
  if basalto.t(p, 'nome') is null then perform basalto.recusa('Para quem é o convite?', 'nome'); end if;
  if v_email is not null and v_email !~ '^[^@\s<>"]+@[^@\s<>"]+\.[a-z]{2,}$' then perform basalto.recusa('Este e-mail não parece completo.', 'email'); end if;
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
  v_acessos := (select jsonb_agg(jsonb_build_object('empresa', o, 'papel', v_papel, 'vence_em', v_fim, 'parceiro_id', case when v_papel = 'parceiro' then basalto.u(p, 'parceiro_id') end)) from unnest(v_onde) o);
  if v_email is null then
    v := basalto.convite_criar(basalto.t(p, 'nome'), v_acessos, basalto.t(p, 'motivo'));
  else
    if exists (select 1 from basalto.convites c where c.email = v_email and c.usado_em is null and c.revogado_em is null and c.expira_em > now()) then perform basalto.recusa('Já há um convite em aberto para este e-mail. Mande de novo pela lista.', 'email'); end if;
    if exists (select 1 from auth.users u join basalto.membros m on m.usuario_id = u.id join basalto.papeis q using (registro) where lower(u.email) = v_email and m.ativo and q.revogado_em is null and q.empresa = v_aqui and (q.vence_em is null or q.vence_em >= basalto.hoje())) then perform basalto.recusa('Esta pessoa já entra aqui. Mude o papel na lista.', 'email'); end if;
    -- o link nasce em convite_link, na hora de mandar: aqui fica só um resumo que não abre nada
    insert into basalto.convites (token_hash, nome, email, acessos, motivo, expira_em, criado_por) values (basalto.resumo_de(basalto.segredo()), basalto.t(p, 'nome'), v_email, v_acessos, basalto.t(p, 'motivo'), now() + interval '7 days', basalto.eu()) returning id into v_id;
  end if;
  perform basalto.registrar('acesso.convidar', 'acesso', basalto.t(p, 'nome'), 'Convite de ' || v_papel || ' para ' || basalto.t(p, 'nome')); return jsonb_strip_nulls(jsonb_build_object('codigo', v, 'id', v_id, 'email', v_email));
end $$;

-- o código do link. Cada chamada troca o código: o link anterior deixa de valer
create or replace function basalto.f_convite_link(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.convites; v text := basalto.segredo();
begin
  select * into c from basalto.convites where id = basalto.u(p, 'id') and acessos @> jsonb_build_array(jsonb_build_object('empresa', basalto.emp())) for update;
  if c.id is null or c.email is null or c.usado_em is not null or c.revogado_em is not null then perform basalto.recusa('Convite não encontrado ou já usado.'); end if;
  update basalto.convites set token_hash = basalto.resumo_de(v), expira_em = now() + interval '7 days' where id = c.id;
  return jsonb_build_object('codigo', v, 'id', c.id, 'email', c.email, 'nome', c.nome, 'expira_em', now() + interval '7 days', 'por', basalto.nome_de(basalto.eu()),
    'empresas', (select jsonb_agg(jsonb_build_object('chave', e.chave, 'nome', e.nome, 'contato', e.dados ->> 'email') order by e.ordem desc) from basalto.empresas e where c.acessos @> jsonb_build_array(jsonb_build_object('empresa', e.chave))));
end $$;

create or replace function basalto.convite_do_codigo(p_codigo text) returns basalto.convites language sql stable security definer set search_path = '' as $$
  select * from basalto.convites where token_hash = basalto.resumo_de(case when p_codigo ~ '^[0-9a-f]{48}$' then p_codigo else coalesce(regexp_replace(upper(p_codigo), '[^A-Z0-9]', '', 'g'), '') end) $$;

-- o que a página do convite mostra, para quem tem o link e ainda não entrou
create or replace function basalto.convite_publico(p_codigo text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.convites; v_ip text := coalesce(btrim(split_part(nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-forwarded-for', ',', 1)), 'local');
begin
  if length(coalesce(p_codigo, '')) <> 48 then return jsonb_build_object('status', 'invalido'); end if;
  if (select count(*) from basalto.link_tentativas where origem = v_ip and em > now() - interval '10 minutes') > 30 then return jsonb_build_object('status', 'muitas_tentativas'); end if;
  c := basalto.convite_do_codigo(p_codigo);
  if c.id is null or c.email is null then insert into basalto.link_tentativas (origem) values (v_ip); return jsonb_build_object('status', 'invalido'); end if;
  if c.usado_em is not null then return jsonb_build_object('status', 'usado'); end if;
  if c.revogado_em is not null or c.expira_em < now() then return jsonb_build_object('status', 'vencido'); end if;
  return jsonb_build_object('status', 'ok', 'nome', c.nome, 'email', c.email, 'tem_conta', exists (select 1 from auth.users u where lower(u.email) = c.email),
    'empresas', (select jsonb_agg(jsonb_build_object('chave', e.chave, 'nome', e.nome) order by e.ordem desc) from basalto.empresas e where c.acessos @> jsonb_build_array(jsonb_build_object('empresa', e.chave))));
end $$;

-- a porta do cliente continua a mesma; o convite entra por ela com o nome dele
alter function public.basalto_publico(text, text, jsonb) rename to publico_link;
alter function public.publico_link(text, text, jsonb) set schema basalto;
create function public.basalto_publico(p_acao text, p_codigo text, p_dados jsonb default '{}'::jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select case when p_acao = 'convite' then basalto.convite_publico(p_codigo) else basalto.publico_link(p_acao, p_codigo, p_dados) end $$;
comment on function public.basalto_publico(text, text, jsonb) is 'Porta de quem não entrou: o cliente com um link e a pessoa com um convite.';
revoke all on function public.basalto_publico(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.basalto_publico(text, text, jsonb) to anon, authenticated;

create or replace function basalto.f_convite_aceitar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.convites; m basalto.membros; x jsonb; v_casa boolean; v_meu text := (select lower(email) from auth.users where id = auth.uid());
begin
  if not basalto.ato_humano() then perform basalto.recusa('Use o convite entrando pelo site.'); end if;
  insert into basalto.link_tentativas (origem) values ('convite:' || auth.uid());
  if (select count(*) from basalto.link_tentativas where origem = 'convite:' || auth.uid() and em > now() - interval '15 minutes') > 8 then perform basalto.recusa('Muitas tentativas. Espere quinze minutos.'); end if;
  c := basalto.convite_do_codigo(basalto.t(p, 'codigo')); select * into c from basalto.convites where id = c.id for update;
  -- a recusa abaixo não pode desfazer o registro da tentativa: por isso devolve situação em vez de levantar erro
  if c.id is null or c.usado_em is not null or c.revogado_em is not null or c.expira_em < now() then return jsonb_build_object('aceito', false, 'mensagem', 'Este convite não vale mais. Peça outro a quem convidou.'); end if;
  if c.email is not null and c.email is distinct from v_meu then return jsonb_build_object('aceito', false, 'mensagem', 'Este convite é de outro e-mail. Saia e entre com o e-mail que recebeu o convite.'); end if;
  v_casa := exists (select 1 from jsonb_array_elements(c.acessos) z where z ->> 'papel' in ('socia','admin_tecnico','operacao','financeiro'));
  select * into m from basalto.membros where usuario_id = auth.uid();
  if m.registro is null then
    if coalesce(basalto.t(p, 'nome'), c.nome) is null then return jsonb_build_object('aceito', false, 'mensagem', 'Informe o seu nome.'); end if;
    insert into basalto.membros (usuario_id, nome, externo, pede_cadastro) values (auth.uid(), coalesce(basalto.t(p, 'nome'), c.nome), not v_casa, v_casa and c.email is not null) returning * into m;
  elsif v_casa and m.externo then update basalto.membros set externo = false, pede_cadastro = pede_cadastro or c.email is not null where registro = m.registro;
  end if;
  for x in select * from jsonb_array_elements(c.acessos) loop
    insert into basalto.papeis (registro, empresa, papel, parceiro_id, concedido_por, motivo, vence_em) values (m.registro, x ->> 'empresa', x ->> 'papel', basalto.u(x, 'parceiro_id'), c.criado_por, coalesce(c.motivo, 'Convite'), basalto.d(x, 'vence_em'))
      on conflict (registro, empresa, papel) do update set revogado_em = null, vence_em = excluded.vence_em, concedido_por = excluded.concedido_por, concedido_em = now(), motivo = excluded.motivo, parceiro_id = excluded.parceiro_id;
  end loop;
  update basalto.convites set usado_em = now(), usado_por = m.registro where id = c.id;
  perform set_config('basalto.registro', m.registro::text, true);
  -- uma linha na trilha de cada empresa em que a pessoa entrou
  for x in select distinct jsonb_build_object('empresa', z -> 'empresa') from jsonb_array_elements(c.acessos) z loop
    perform set_config('basalto.empresa', x ->> 'empresa', true); perform basalto.registrar('acesso.convite', 'acesso', m.registro::text, m.nome || ' entrou por convite', null, c.acessos);
  end loop;
  perform set_config('basalto.empresa', '', true);
  return jsonb_build_object('aceito', true);
end $$;

-- ---------- o cadastro da pessoa ----------
-- os domínios das empresas em que ela entra como gente da casa
create or replace function basalto.dominios_de(p_registro integer) returns setof basalto.dominios_email language sql stable security definer set search_path = '' as $$
  select distinct d.* from basalto.dominios_email d join basalto.papeis q on q.empresa = d.empresa and q.registro = p_registro and q.revogado_em is null and (q.vence_em is null or q.vence_em >= basalto.hoje()) and q.papel in ('socia','admin_tecnico','operacao','financeiro') $$;
create or replace function basalto.cadastro_falta(p_registro integer) returns text language sql stable security definer set search_path = '' as $$
  select case when not m.pede_cadastro then null when not exists (select 1 from basalto.fichas f where f.registro = m.registro) then 'dados'
    when exists (select 1 from basalto.dominios_de(m.registro)) and not exists (select 1 from basalto.emails_casa e where e.registro = m.registro and e.estado in ('pedido','ativo')) then 'email' end
  from basalto.membros m where m.registro = p_registro $$;
alter function basalto.f_sessao(jsonb) rename to sessao_emissora;
create or replace function basalto.f_sessao(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select s || case when jsonb_typeof(s -> 'eu') = 'object' then jsonb_build_object('eu', (s -> 'eu') || jsonb_build_object('falta', basalto.cadastro_falta(basalto.eu()))) else '{}' end from basalto.sessao_emissora(p) s $$;

create or replace function basalto.f_cadastro(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.membros;
begin
  perform basalto.so_pessoa(); select * into m from basalto.membros where registro = basalto.eu();
  return jsonb_build_object('registro', m.registro, 'nome', m.nome, 'externo', m.externo, 'falta', basalto.cadastro_falta(m.registro), 'login', (select lower(email) from auth.users where id = m.usuario_id),
    'ficha', (select to_jsonb(f) from basalto.fichas f where f.registro = m.registro),
    'email', (select jsonb_build_object('pessoal', e.pessoal, 'apelido', e.apelido, 'dominio', e.dominio, 'endereco', e.endereco, 'estado', e.estado) from basalto.emails_casa e where e.registro = m.registro and e.estado <> 'desligado'),
    'dominios', coalesce((select jsonb_agg(jsonb_build_object('dominio', d.dominio, 'empresa', d.empresa, 'meio', d.meio) order by d.dominio) from basalto.dominios_de(m.registro) d), '[]'));
end $$;
create or replace function basalto.f_cadastro_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.membros; v_doc text := basalto.digitos(basalto.t(p, 'documento')); v_nome text := regexp_replace(basalto.t(p, 'nome'), '\s+', ' ', 'g'); v_novo boolean; v_colab uuid; v_login text;
begin
  select * into m from basalto.membros where registro = basalto.eu() for update;
  if m.externo then perform basalto.recusa('A ficha é de quem é da casa. O cadastro de parceiro fica em Parceiros.'); end if;
  if coalesce(v_nome, '') !~ '^\S{2,} .*\S$' then perform basalto.recusa('Escreva o nome completo.', 'nome'); end if;
  if v_doc is null or not basalto.cpf_ok(v_doc) then perform basalto.recusa('Este CPF não confere.', 'documento'); end if;
  if exists (select 1 from basalto.fichas where documento = v_doc and registro <> m.registro) then perform basalto.recusa('Este CPF já está em outro cadastro. Fale com quem convidou.', 'documento'); end if;
  if basalto.d(p, 'nascimento') is null or basalto.d(p, 'nascimento') not between basalto.hoje() - interval '100 years' and basalto.hoje() - interval '14 years' then perform basalto.recusa('Confira a data de nascimento.', 'nascimento'); end if;
  if length(regexp_replace(coalesce(basalto.t(p, 'telefone'), ''), '[^0-9]', '', 'g')) not between 10 and 13 then perform basalto.recusa('Escreva o telefone com o DDD.', 'telefone'); end if;
  if length(coalesce(basalto.t(p, 'endereco'), '')) < 10 then perform basalto.recusa('Escreva rua, número, bairro, cidade e CEP.', 'endereco'); end if;
  v_novo := not exists (select 1 from basalto.fichas where registro = m.registro);
  insert into basalto.fichas (registro, documento, nascimento, telefone, endereco, conselho, pix, emergencia_nome, emergencia_telefone)
    values (m.registro, v_doc, basalto.d(p, 'nascimento'), basalto.t(p, 'telefone'), basalto.t(p, 'endereco'), basalto.t(p, 'conselho'), basalto.t(p, 'pix'), basalto.t(p, 'emergencia_nome'), basalto.t(p, 'emergencia_telefone'))
    on conflict (registro) do update set documento = excluded.documento, nascimento = excluded.nascimento, telefone = excluded.telefone, endereco = excluded.endereco, conselho = excluded.conselho, pix = excluded.pix, emergencia_nome = excluded.emergencia_nome, emergencia_telefone = excluded.emergencia_telefone, atualizado_em = now();
  update basalto.membros set nome = v_nome where registro = m.registro;
  -- a ficha da contratação recebe os dados. A ligação automática é só pelo e-mail que a sociedade escreveu lá: CPF digitado não prova quem é
  select id into v_colab from basalto.colaboradores where registro = m.registro and situacao <> 'desligado' limit 1;
  if v_colab is null then
    select lower(email) into v_login from auth.users where id = m.usuario_id;
    select min(id::text)::uuid into v_colab from basalto.colaboradores where registro is null and situacao <> 'desligado' and lower(email) = v_login having count(*) = 1;
  end if;
  if v_colab is not null then
    update basalto.colaboradores set registro = m.registro, nome = v_nome, documento = v_doc, nascimento = basalto.d(p, 'nascimento'), telefone = basalto.t(p, 'telefone'), endereco = basalto.t(p, 'endereco'), conselho = coalesce(basalto.t(p, 'conselho'), conselho), pix = coalesce(basalto.t(p, 'pix'), pix) where id = v_colab;
  end if;
  perform basalto.registrar('cadastro.salvar', 'acesso', m.registro::text, case when v_novo then v_nome || ' preencheu o cadastro' else v_nome || ' atualizou o cadastro' end); return jsonb_build_object('falta', basalto.cadastro_falta(m.registro));
end $$;

-- ---------- o endereço da casa ----------
create or replace function basalto.f_email_escolher(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.emails_casa; d basalto.dominios_email; m basalto.membros; v text := lower(basalto.t(p, 'apelido')); a basalto.atividades; v_antes text;
begin
  select * into m from basalto.membros where registro = basalto.eu() for update;
  if not exists (select 1 from basalto.fichas where registro = m.registro) then perform basalto.recusa('Preencha os dados pessoais antes.'); end if;
  select * into d from basalto.dominios_de(m.registro) x where x.dominio = basalto.t(p, 'dominio'); if not found then perform basalto.recusa('Escolha um domínio da empresa em que você entra.', 'dominio'); end if;
  if v is null or v !~ '^[a-z0-9]([a-z0-9._-]{0,38}[a-z0-9])$' or v ~ '[._-]{2}' then perform basalto.recusa('Use letras sem acento, números, ponto ou hífen. De 2 a 40.', 'apelido'); end if;
  if v = any (array['abuse','admin','administrador','adm','atendimento','billing','cobranca','comercial','compras','contabilidade','contato','convite','dmarc','dpo','financeiro','fiscal','ftp','hostmaster','imprensa','info','juridico','mail','mailer-daemon','nfe','no-reply','noreply','nota','notas','panorama','postmaster','privacidade','projetos','rh','root','security','seguranca','sistema','socia','socios','sociedade','ssl-admin','suporte','support','vendas','webmaster','www','basalto','vitalis']) then perform basalto.recusa('Este nome é da empresa. Use o seu, como nome.sobrenome.', 'apelido'); end if;
  select * into e from basalto.emails_casa where registro = m.registro and estado <> 'desligado' for update;
  if e.estado in ('ativo','pedido') then perform basalto.recusa('Você já escolheu ' || e.endereco || '. Para trocar, fale com quem administra.', 'apelido'); end if;
  -- endereço que já foi de alguém não passa para outra pessoa: a mensagem antiga dele chegaria a ela
  if exists (select 1 from basalto.emails_casa where apelido = v and dominio = d.dominio and registro <> m.registro) then perform basalto.recusa('Este endereço já é de outra pessoa. Tente com o sobrenome.', 'apelido'); end if;
  if d.meio = 'cloudflare' then
    if e.id is null or e.estado = 'verificando' then perform basalto.recusa('Confirme o e-mail antes de escolher o endereço.'); end if;
    update basalto.emails_casa set apelido = v, dominio = d.dominio, estado = 'escolhido' where id = e.id returning * into e;
  else
    if e.id is null then insert into basalto.emails_casa (registro, pessoal, apelido, dominio, estado) values (m.registro, (select lower(email) from auth.users where id = m.usuario_id), v, d.dominio, 'pedido') returning * into e;
    else update basalto.emails_casa set apelido = v, dominio = d.dominio, estado = 'pedido' where id = e.id returning * into e; end if;
    v_antes := basalto.emp(); perform set_config('basalto.empresa', d.empresa, true);
    a := basalto.atividade_criar('Criar o e-mail ' || e.endereco, jsonb_build_object('responsavel', (select q.registro from basalto.papeis q where q.empresa = d.empresa and q.papel = 'socia' and q.revogado_em is null order by q.registro limit 1), 'prazo', basalto.soma_dias(basalto.hoje(), 1), 'origem_tipo', 'automacao', 'origem_id', e.id,
      'descricao', 'Crie o endereço no provedor de e-mail de ' || d.dominio || '. Depois, em Administração, Acessos, marque como criado: ele passa a ser o e-mail de entrar de ' || m.nome || '.'));
    perform basalto.registrar('email.pedir', 'acesso', m.registro::text, m.nome || ' pediu o endereço ' || e.endereco); perform set_config('basalto.empresa', v_antes, true);
  end if;
  return jsonb_build_object('registro', m.registro, 'meio', d.meio, 'endereco', e.endereco, 'dominio', d.dominio, 'estado', e.estado);
end $$;
-- quem administra confere o que a função vai fazer: a troca do e-mail de entrar acontece nela
create or replace function basalto.email_da_minha_empresa(p jsonb) returns basalto.emails_casa language plpgsql stable security definer set search_path = '' as $$
declare e basalto.emails_casa;
begin
  select e1.* into e from basalto.emails_casa e1 join basalto.dominios_email d using (dominio) where e1.registro = basalto.i(p, 'registro') and e1.estado <> 'desligado' and exists (select 1 from basalto.papeis q where q.registro = basalto.eu() and q.papel = 'socia' and q.empresa = d.empresa and q.revogado_em is null);
  if e.id is null then perform basalto.recusa('Endereço não encontrado.'); end if; return e;
end $$;
create or replace function basalto.f_email_criado(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.emails_casa := basalto.email_da_minha_empresa(p);
begin if e.estado <> 'pedido' then perform basalto.recusa('Este endereço não espera criação.'); end if; return jsonb_build_object('registro', e.registro, 'endereco', e.endereco, 'por', basalto.eu()); end $$;
create or replace function basalto.f_email_desligar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare e basalto.emails_casa := basalto.email_da_minha_empresa(p);
begin return jsonb_build_object('registro', e.registro, 'endereco', e.endereco, 'por', basalto.eu()); end $$;
create or replace function basalto.f_dominio_email_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update basalto.dominios_email set meio = basalto.t(p, 'meio') where dominio = basalto.t(p, 'dominio') and empresa = basalto.emp(); if not found then perform basalto.recusa('Domínio não encontrado nesta empresa.', 'dominio'); end if;
  perform basalto.registrar('email.dominio', 'empresa', basalto.emp(), 'E-mail de ' || basalto.t(p, 'dominio') || case when basalto.t(p, 'meio') = 'cloudflare' then ': o Panorama cria pelo Cloudflare' else ': criado à mão no provedor' end); return '{}';
end $$;

-- ---------- a porta da função basalto-acesso ----------
-- só a chave de serviço chama. Grava o que ela fez fora do banco, e nada mais
create or replace function public.basalto_servico(p_acao text, p_dados jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare c basalto.convites; e basalto.emails_casa; m basalto.membros; v_emp text; v_reg integer := basalto.i(p_dados, 'registro');
begin
  perform set_config('basalto.empresa', '', true), set_config('basalto.registro', coalesce(basalto.t(p_dados, 'por'), v_reg::text, ''), true), set_config('basalto.via', 'cadastro', true);
  if p_acao = 'convite_ler' then
    c := basalto.convite_do_codigo(basalto.t(p_dados, 'codigo'));
    if c.id is null or c.email is null or c.usado_em is not null or c.revogado_em is not null or c.expira_em < now() then return jsonb_build_object('status', 'vencido'); end if;
    return jsonb_build_object('status', 'ok', 'email', c.email, 'nome', c.nome, 'tem_conta', exists (select 1 from auth.users u where lower(u.email) = c.email));
  elsif p_acao = 'convite_enviado' then
    update basalto.convites set enviado_em = now(), envios = envios + 1 where id = basalto.u(p_dados, 'id'); return '{"status":"ok"}';
  end if;
  select * into m from basalto.membros where registro = v_reg; if m.registro is null then return '{"status":"desconhecido"}'; end if;
  select * into e from basalto.emails_casa where registro = v_reg and estado <> 'desligado' for update;
  if p_acao = 'pessoa' then null;
  elsif p_acao = 'email_destino' then
    if e.id is null then insert into basalto.emails_casa (registro, pessoal) values (v_reg, lower(basalto.t(p_dados, 'pessoal'))) returning * into e; end if;
    if e.estado in ('verificando','confirmado') then update basalto.emails_casa set destino_id = basalto.t(p_dados, 'destino_id'), estado = case when basalto.b(p_dados, 'confirmado') then 'confirmado' else 'verificando' end, confirmado_em = case when basalto.b(p_dados, 'confirmado') then coalesce(confirmado_em, now()) end where id = e.id returning * into e; end if;
  elsif p_acao = 'email_regra' then update basalto.emails_casa set regra_id = basalto.t(p_dados, 'regra_id') where id = e.id returning * into e;
  elsif p_acao = 'email_soltar' then update basalto.emails_casa set estado = 'confirmado', apelido = null, dominio = null, regra_id = null where id = e.id and estado = 'escolhido' returning * into e;
  elsif p_acao in ('email_ativo','email_desligado') then
    if e.id is null then return '{"status":"desconhecido"}'; end if; select empresa into v_emp from basalto.dominios_email where dominio = e.dominio; perform set_config('basalto.empresa', coalesce(v_emp, ''), true);
    if p_acao = 'email_ativo' then
      update basalto.emails_casa set estado = 'ativo', ativo_em = now() where id = e.id returning * into e; update basalto.colaboradores set email = e.endereco where registro = v_reg and situacao <> 'desligado';
      perform basalto.atividades_resolver('automacao', e.id); perform basalto.registrar('email.ligar', 'acesso', v_reg::text, m.nome || ' passa a entrar com ' || e.endereco);
    else
      update basalto.emails_casa set estado = 'desligado', desligado_em = now() where id = e.id returning * into e; update basalto.colaboradores set email = e.pessoal where registro = v_reg and email = e.endereco;
      perform basalto.atividades_resolver('automacao', e.id); perform basalto.registrar('email.desligar', 'acesso', v_reg::text, 'Endereço ' || coalesce(e.endereco, 'em confirmação') || ' desligado');
    end if;
  else return '{"status":"desconhecida"}';
  end if;
  return jsonb_build_object('status', 'ok', 'usuario_id', m.usuario_id, 'nome', m.nome, 'login', (select lower(email) from auth.users where id = m.usuario_id), 'email', case when e.id is not null then to_jsonb(e) end);
end $$;
comment on function public.basalto_servico(text, jsonb) is 'Porta da função basalto-acesso. Só a chave de serviço executa; navegador e conector, nunca.';
revoke all on function public.basalto_servico(text, jsonb) from public, anon, authenticated;
grant execute on function public.basalto_servico(text, jsonb) to service_role;

-- ---------- o que as telas leem ----------
alter function basalto.f_admin(jsonb) rename to admin_base;
create or replace function basalto.f_admin(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select basalto.admin_base(p) || jsonb_build_object(
    'convites', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'nome', c.nome, 'email', c.email, 'enviado_em', c.enviado_em, 'acessos', c.acessos, 'expira_em', c.expira_em, 'criado_em', c.criado_em, 'usado_em', c.usado_em, 'revogado_em', c.revogado_em) order by c.criado_em desc) from basalto.convites c where c.acessos @> jsonb_build_array(jsonb_build_object('empresa', basalto.emp()))), '[]'),
    'dominios_email', coalesce((select jsonb_agg(to_jsonb(d) order by d.dominio) from basalto.dominios_email d where d.empresa = basalto.emp()), '[]'),
    'emails', case when basalto.tem('socia') and basalto.ato_humano() then coalesce((select jsonb_agg(jsonb_build_object('registro', e.registro, 'nome', m.nome, 'endereco', e.endereco, 'pessoal', e.pessoal, 'estado', e.estado, 'meio', d.meio,
        'sem_acesso', not m.ativo or not exists (select 1 from basalto.papeis q where q.registro = e.registro and q.revogado_em is null and (q.vence_em is null or q.vence_em >= basalto.hoje()))) order by e.estado = 'pedido' desc, m.nome)
      from basalto.emails_casa e join basalto.dominios_email d using (dominio) join basalto.membros m using (registro) where d.empresa = basalto.emp() and e.estado <> 'desligado'), '[]') else '[]' end) $$;
alter function basalto.f_equipe(jsonb) rename to equipe_base;
create or replace function basalto.f_equipe(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  -- quem já preencheu o cadastro e ainda não tem a ficha da contratação
  select basalto.equipe_base(p) || case when basalto.ve_dinheiro() and basalto.ato_humano() then jsonb_build_object('a_contratar', coalesce((select jsonb_agg(to_jsonb(f) - 'criado_em' - 'atualizado_em' || jsonb_build_object('nome', m.nome, 'email', (select lower(email) from auth.users where id = m.usuario_id), 'atua_em', (select jsonb_agg(distinct q.empresa) from basalto.papeis q where q.registro = m.registro and q.revogado_em is null)) order by m.nome)
    from basalto.fichas f join basalto.membros m using (registro) where m.ativo and exists (select 1 from basalto.papeis q where q.registro = m.registro and q.empresa = basalto.emp() and q.revogado_em is null) and not exists (select 1 from basalto.colaboradores c where c.registro = m.registro)), '[]')) else '{}' end $$;

alter function basalto.traduz_erro(text, text) rename to traduz_erro_nota;
create or replace function basalto.traduz_erro(p_regra text, p_msg text) returns text language sql immutable set search_path = '' as $$
  select case p_regra when 'fichas_documento_uk' then 'Este CPF já está em outro cadastro. Fale com quem convidou.' when 'emails_casa_endereco_uk' then 'Este endereço já é de outra pessoa. Tente com o sobrenome.' else basalto.traduz_erro_nota(p_regra, p_msg) end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values
  ('convite_link','humano','{socia}'), ('cadastro','leitura','{socia,admin_tecnico,operacao,financeiro,contador,parceiro}'), ('cadastro_salvar','humano','{socia,admin_tecnico,operacao,financeiro}'),
  ('email_escolher','humano','{socia,admin_tecnico,operacao,financeiro}'), ('email_criado','humano','{socia}'), ('email_desligar','humano','{socia}'), ('dominio_email_salvar','humano','{socia}');
select basalto.fechar_tudo();
