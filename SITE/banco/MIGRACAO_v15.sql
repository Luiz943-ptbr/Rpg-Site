-- =====================================================================
--  MIGRACAO_v15.sql — elementos e edição das fichas pelo mestre
--  Segura de repetir; requer até a v14. Não sobrescreve fichas editadas.
-- =====================================================================
alter table public.npcs add column if not exists elemento text
  check (elemento in ('Sangue','Morte','Energia','Conhecimento'));
grant insert (elemento), update (elemento) on public.npcs to authenticated;
update public.npcs n set elemento = b.ficha->>'elemento'
  from public.bestiario b where b.slug = n.bestiario_slug and n.elemento is null;

grant insert (npc_id, ficha, notas), update (ficha) on public.npc_fichas to authenticated;
drop policy if exists npcfichas_insert on public.npc_fichas;
create policy npcfichas_insert on public.npc_fichas for insert to authenticated
  with check (jsonb_typeof(ficha) = 'object' and exists (select 1 from public.npcs n
    where n.id = npc_id and public.eh_mestre(n.campanha_id) and public.campanha_ativa(n.campanha_id)));

create or replace function public.semear_bestiario(p_campanha uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.campanhas where id = p_campanha and sistema_rpg ~* 'ordem\s*paranormal') then return; end if;
  insert into public.npcs (campanha_id, nome, tipo, bestiario_slug, elemento)
    select p_campanha, b.nome, 'monstro', b.slug, b.ficha->>'elemento' from public.bestiario b
    on conflict (campanha_id, bestiario_slug) do nothing;
  insert into public.npc_fichas (npc_id, ficha)
    select n.id, b.ficha from public.npcs n join public.bestiario b on b.slug = n.bestiario_slug
    where n.campanha_id = p_campanha
    on conflict (npc_id) do nothing;
end $$;
revoke all on function public.semear_bestiario(uuid) from public, anon, authenticated;
