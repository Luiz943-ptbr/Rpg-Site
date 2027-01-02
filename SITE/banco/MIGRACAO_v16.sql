-- =====================================================================
--  MIGRACAO_v16.sql — edição direta das barras e rodadas morrendo/enlouquecendo
--  Segura de repetir; requer até a v15.
-- =====================================================================
create or replace function public.definir_estatistica(p_personagem uuid, p_chave text, p_valor int)
returns void language plpgsql security definer set search_path = '' as $$
declare v int := greatest(0, least(coalesce(p_valor, 0), 9999)); e jsonb; m int; base text;
begin
  if p_chave not in ('vida','vida_max','vida_rod','san','san_max','san_rod','pe','pe_max') then
    raise exception 'Estatística inválida.';
  end if;
  select estatisticas into e from public.personagens
   where id = p_personagem and (proprietario_id = auth.uid() or public.eh_mestre_do_personagem(p_personagem, true))
   for update;
  if not found then raise exception 'Você não pode alterar este personagem.'; end if;
  base := split_part(p_chave, '_', 1);
  if p_chave like '%\_rod' then v := least(v, 3);
  elsif p_chave like '%\_max' then
    if v > 0 and coalesce((e->>base)::int, 0) > v then e := jsonb_set(e, array[base], to_jsonb(v)); end if;
  else
    m := coalesce((e->>(base || '_max'))::int, 0);
    if m > 0 then v := least(v, m); end if;
  end if;
  update public.personagens set estatisticas = jsonb_set(e, array[p_chave], to_jsonb(v)) where id = p_personagem;
end $$;
revoke all on function public.definir_estatistica(uuid,text,int) from public, anon;
grant execute on function public.definir_estatistica(uuid,text,int) to authenticated;

-- Voltou acima de zero: as rodadas são apagadas, venha a mudança de onde vier.
create or replace function public.tg_normalizar_estatisticas()
returns trigger language plpgsql set search_path = '' as $$
declare k text;
begin
  foreach k in array array['vida','san'] loop
    if jsonb_typeof(new.estatisticas->k) = 'number' and (new.estatisticas->>k)::numeric > 0 then
      new.estatisticas := new.estatisticas - (k || '_rod');
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists personagens_estatisticas on public.personagens;
create trigger personagens_estatisticas before insert or update of estatisticas on public.personagens
  for each row execute function public.tg_normalizar_estatisticas();
