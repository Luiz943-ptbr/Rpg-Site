-- =====================================================================
--  MIGRACAO_v17.sql — Esquiva, foto de perfil, avisos épicos e Divisor de Arco
--  Segura de repetir; requer até a v16.
-- =====================================================================
update public.bestiario set ficha = replace(ficha::text, 'Reflexos', 'Esquiva')::jsonb where ficha::text like '%Reflexos%';
update public.npc_fichas set ficha = replace(ficha::text, 'Reflexos', 'Esquiva')::jsonb where ficha::text like '%Reflexos%';

-- Monstros não entram em organizações
delete from public.npc_organizacoes_membros m using public.npcs n where n.id = m.npc_id and n.tipo = 'monstro';
create or replace function public.definir_membros_organizacao(p_org uuid, p_npcs uuid[])
returns void language plpgsql security definer set search_path = '' as $$
declare v_camp uuid;
begin
  select campanha_id into v_camp from public.npc_organizacoes where id = p_org;
  if v_camp is null or not public.eh_mestre(v_camp) or not public.campanha_ativa(v_camp) then
    raise exception 'Só o mestre de uma campanha ativa pode organizar NPCs.';
  end if;
  delete from public.npc_organizacoes_membros where organizacao_id = p_org;
  insert into public.npc_organizacoes_membros
    select p_org, n.id from public.npcs n where n.campanha_id = v_camp and n.tipo <> 'monstro' and n.id = any (p_npcs);
end $$;

-- Foto de perfil
alter table public.perfis add column if not exists foto_url text check (foto_url like id::text || '/%');
grant update (foto_url) on public.perfis to authenticated;

-- Aparência dos avisos e Divisor de Arco (um por campanha)
alter table public.avisos add column if not exists cor text check (cor ~ '^#[0-9a-fA-F]{6}$');
alter table public.avisos add column if not exists capa_url text;
grant insert (cor, capa_url), update (cor, capa_url) on public.avisos to authenticated;
drop policy if exists avisos_update_aparencia on public.avisos;
create policy avisos_update_aparencia on public.avisos for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id));

create table if not exists public.arcos (
  campanha_id  uuid primary key references public.campanhas (id) on delete cascade,
  titulo       text not null check (char_length(btrim(titulo)) between 1 and 120),
  texto        text check (char_length(texto) <= 2000),
  cor          text not null default '#ffffff' check (cor ~ '^#[0-9a-fA-F]{6}$'),
  capa_url     text,
  publicado_em timestamptz not null default now()
);
alter table public.arcos enable row level security;
drop policy if exists arcos_select on public.arcos;
create policy arcos_select on public.arcos for select to authenticated using (public.pertence_campanha(campanha_id));
drop policy if exists arcos_insert on public.arcos;
create policy arcos_insert on public.arcos for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists arcos_update on public.arcos;
create policy arcos_update on public.arcos for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id)) with check (public.eh_mestre(campanha_id));
revoke all on public.arcos from anon, authenticated;
grant select, insert, update on public.arcos to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('imagens-perfis', 'imagens-perfis', false, 5242880, array['image/jpeg','image/png','image/webp']),
       ('imagens-avisos', 'imagens-avisos', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- Foto: cada um grava na própria pasta; vê quem já pode ver o perfil (RLS de perfis).
drop policy if exists perfimg_select on storage.objects;
create policy perfimg_select on storage.objects for select to authenticated using (bucket_id = 'imagens-perfis'
  and exists (select 1 from public.perfis p where p.id = public.uuid_seguro((storage.foldername(storage.objects.name))[1])));
drop policy if exists perfimg_dono on storage.objects;
create policy perfimg_dono on storage.objects for all to authenticated
  using (bucket_id = 'imagens-perfis' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'imagens-perfis' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists avisoimg_select on storage.objects;
create policy avisoimg_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-avisos' and public.pertence_campanha(public.uuid_seguro((storage.foldername(name))[1])));
drop policy if exists avisoimg_mestre on storage.objects;
create policy avisoimg_mestre on storage.objects for all to authenticated
  using (bucket_id = 'imagens-avisos' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])))
  with check (bucket_id = 'imagens-avisos' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));
