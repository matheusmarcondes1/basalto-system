-- 0018: cargo e papel, mudados pela página da equipe.
--
-- Cargo é o que a pessoa é na empresa, escrito por extenso (membros.funcao e, quando há
-- ficha, colaboradores.cargo). Papel é o que ela pode fazer aqui. O nome do papel deixa de
-- supor o gênero de quem o tem. Quem entra no sistema aparece na equipe, com ou sem ficha.

update basalto.dominios set nome = 'Sociedade' where empresa = 'vitalis' and tipo = 'papel' and chave = 'socia';
update basalto.checklist_itens set texto = 'Item reincidente revisado pela sociedade' where empresa = 'vitalis' and texto = 'Item reincidente revisado pela sócia';

-- os papéis de quem é da casa, por empresa
create or replace function basalto.papeis_da_casa(p_registro integer) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_object_agg(e, l), '{}') from (select q.empresa e, jsonb_agg(q.papel order by q.papel) l from basalto.papeis q where q.registro = p_registro and q.revogado_em is null and (q.vence_em is null or q.vence_em >= basalto.hoje()) group by q.empresa) z $$;

alter function basalto.f_equipe(jsonb) rename to equipe_cadastro;
create or replace function basalto.f_equipe(p jsonb) returns jsonb language sql security definer set search_path = '' as $$
  select basalto.equipe_cadastro(p) || jsonb_build_object('sem_ficha', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'r' || m.registro, 'registro', m.registro, 'nome', m.nome, 'cargo', m.funcao, 'situacao', 'ativo', 'eu', m.registro = basalto.eu(), 'atua_em', (select jsonb_agg(k) from jsonb_object_keys(basalto.papeis_da_casa(m.registro)) k),
      'email', coalesce((select e.endereco from basalto.emails_casa e where e.registro = m.registro and e.estado = 'ativo'), case when basalto.tem('socia') and basalto.ato_humano() then (select lower(u.email) from auth.users u where u.id = m.usuario_id) end),
      'papeis', case when basalto.tem('socia') and basalto.ato_humano() then basalto.papeis_da_casa(m.registro) end)) order by m.nome)
    from basalto.membros m where m.ativo and not m.externo and basalto.papeis_da_casa(m.registro) <> '{}' and not exists (select 1 from basalto.colaboradores c where c.registro = m.registro)), '[]')) $$;

alter function basalto.f_colaborador(jsonb) rename to colaborador_base;
create or replace function basalto.f_colaborador(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r jsonb := basalto.colaborador_base(p);
begin
  if r #>> '{pessoa,registro}' is not null and basalto.tem('socia') then r := r || jsonb_build_object('papeis', basalto.papeis_da_casa((r #>> '{pessoa,registro}')::integer)); end if; return r;
end $$;

-- o cargo da ficha é o mesmo que aparece na conta da pessoa
alter function basalto.f_colaborador_salvar(jsonb) rename to colaborador_salvar_base;
create or replace function basalto.f_colaborador_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r jsonb;
begin
  if basalto.u(p, 'id') is null and basalto.n(p, 'remuneracao') is not null and not basalto.tem('socia') then perform basalto.recusa('Só a sociedade define a remuneração. Salve sem o valor.', 'remuneracao'); end if;
  r := basalto.colaborador_salvar_base(p); update basalto.membros set funcao = basalto.t(p, 'cargo') where registro = basalto.i(p, 'registro') and not externo; return r;
end $$;

-- nome, cargo e papel de quem entra no sistema. Papel só muda na empresa em que quem muda é da sociedade
create or replace function basalto.f_pessoa_salvar(p jsonb) returns jsonb language plpgsql security definer set search_path = '' as $$
declare m basalto.membros; v_nome text := regexp_replace(basalto.t(p, 'nome'), '\s+', ' ', 'g'); v_cargo text := basalto.t(p, 'cargo'); v_aqui text := basalto.emp(); e text; v_quer text[]; v_tem text[]; x text; v_depois jsonb;
begin
  select * into m from basalto.membros where registro = basalto.i(p, 'registro') and ativo and not externo for update;
  if not found or not exists (select 1 from basalto.papeis a join basalto.papeis b using (empresa) where a.registro = m.registro and b.registro = basalto.eu() and b.papel = 'socia' and a.revogado_em is null and b.revogado_em is null) then perform basalto.recusa('Pessoa não encontrada.'); end if;
  if coalesce(length(v_nome), 0) < 2 then perform basalto.recusa('Escreva o nome.', 'nome'); end if;
  if length(v_cargo) > 80 then perform basalto.recusa('Escreva o cargo em até 80 letras.', 'cargo'); end if;
  if v_cargo is null and exists (select 1 from basalto.colaboradores where registro = m.registro) then perform basalto.recusa('Informe o cargo ou a função.', 'cargo'); end if;
  if v_nome is distinct from m.nome or v_cargo is distinct from m.funcao then
    update basalto.membros set nome = v_nome, funcao = v_cargo where registro = m.registro;
    update basalto.colaboradores set nome = v_nome, cargo = v_cargo where registro = m.registro;
    perform basalto.registrar('pessoa.salvar', 'acesso', m.registro::text, v_nome || case when v_cargo is distinct from m.funcao then ': ' || coalesce(v_cargo, 'sem cargo') else '' end);
  end if;
  if jsonb_typeof(p -> 'papeis') = 'object' then
    for e in select jsonb_object_keys(p -> 'papeis') loop
      v_quer := basalto.lista(p -> 'papeis', e); select coalesce(array_agg(value), '{}') into v_tem from jsonb_array_elements_text(coalesce(basalto.papeis_da_casa(m.registro) -> e, '[]'));
      if v_quer @> v_tem and v_tem @> v_quer then continue; end if;
      if not exists (select 1 from basalto.papeis where registro = basalto.eu() and empresa = e and papel = 'socia' and revogado_em is null) then perform basalto.recusa('O papel em cada empresa só muda por quem é da sociedade dela.', 'papel_' || e); end if;
      if m.registro = basalto.eu() and 'socia' = any(v_tem) and not 'socia' = any(v_quer) then perform basalto.recusa('Você não tira de si o papel de sociedade. Peça a outra pessoa da sociedade.', 'papel_' || e); end if;
      if not v_quer <@ array['socia','admin_tecnico','operacao','financeiro'] then perform basalto.recusa('Contabilidade e parceiro entram por convite, com data de fim.', 'papel_' || e); end if;
      perform set_config('basalto.empresa', e, true);
      foreach x in array v_quer loop if not x = any(v_tem) then perform basalto.f_acesso_mudar(jsonb_build_object('registro', m.registro, 'papel', x, 'ato', 'conceder')); update basalto.papeis set vence_em = null where registro = m.registro and empresa = e and papel = x; end if; end loop;
      foreach x in array v_tem loop if not x = any(v_quer) then perform basalto.f_acesso_mudar(jsonb_build_object('registro', m.registro, 'papel', x, 'ato', 'revogar')); end if; end loop;
      perform set_config('basalto.empresa', v_aqui, true);
    end loop;
    v_depois := basalto.papeis_da_casa(m.registro); if v_depois = '{}' then perform basalto.recusa('Deixe ao menos um papel. Para tirar o acesso, use Administração, Acessos.'); end if;
  end if;
  return '{}';
end $$;

insert into basalto.api_acoes (acao, tipo, papeis) values ('pessoa_salvar','humano','{socia}');
select basalto.fechar_tudo();
