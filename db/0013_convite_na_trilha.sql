-- ============================================================================
-- 0013 · CONVITE NA TRILHA
-- A entrada por convite acontece antes de haver ambiente aberto, e a linha da
-- trilha ficava sem empresa: ninguém a via. Agora sai uma linha em cada empresa.
-- ============================================================================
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
  perform set_config('basalto.registro', m.registro::text, true);
  -- uma linha na trilha de cada empresa em que a pessoa entrou
  for x in select distinct jsonb_build_object('empresa', z -> 'empresa') from jsonb_array_elements(c.acessos) z loop
    perform set_config('basalto.empresa', x ->> 'empresa', true); perform basalto.registrar('acesso.convite', 'acesso', m.registro::text, m.nome || ' entrou por convite', null, c.acessos);
  end loop;
  perform set_config('basalto.empresa', '', true);
  return jsonb_build_object('aceito', true);
end $$;
