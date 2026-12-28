-- =====================================================================
--  MIGRAÇÃO v4 — execute UMA vez no banco que você já criou.
--  Efeito: jogadores deixam de poder ler o código de convite da campanha.
--  Só o mestre o obtém, pela função obter_codigo_convite().
-- =====================================================================
revoke select on public.campanhas from authenticated;
grant select (id, mestre_id, nome, sistema_rpg, descricao, capa_url, status,
              criada_em, atualizada_em, arquivada_em) on public.campanhas to authenticated;

create or replace function public.obter_codigo_convite(p_campanha_id uuid)
returns text
language plpgsql stable security definer set search_path = '' as $$
declare v_codigo text;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode ver o código de convite.' using errcode = '42501';
  end if;
  select codigo_convite into v_codigo from public.campanhas where id = p_campanha_id;
  return v_codigo;
end $$;

revoke all on function public.obter_codigo_convite(uuid) from public, anon, authenticated;
grant execute on function public.obter_codigo_convite(uuid) to authenticated;
