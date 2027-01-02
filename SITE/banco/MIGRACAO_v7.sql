-- =====================================================================
--  MIGRAÇÃO v7 — execute UMA vez no SQL Editor do Supabase (segura de repetir).
--
--  PARTE A — Corrige "a conta não pode ser encontrada no banco de dados":
--    contas criadas ANTES do gatilho de cadastro existem no login, mas não tinham
--    registro em public.perfis; qualquer gravação que dependesse dele falhava.
--    Esta parte NÃO depende da migração v5: ela já inclui tudo.
--      * cria o perfil de todas as contas existentes;
--      * instala o reparo no banco: gravar algo que dependa do perfil cria o perfil sozinho.
--
--  PARTE B — NPCs na Área privada (tabela npcs + bucket de imagens de até 1 MB).
-- =====================================================================

-- ------------------------------ PARTE A ------------------------------
begin;

-- Cria o perfil de TODAS as contas que já existem e ainda não têm.
insert into public.perfis (id, nome_exibicao)
select u.id,
       left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                     nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
from auth.users u
on conflict (id) do nothing;

-- Garante que existe perfil para o usuário informado (dados vêm de auth.users).
create or replace function public.garantir_perfil_de(p_usuario uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_usuario is null then return; end if;
  insert into public.perfis (id, nome_exibicao)
  select u.id,
         left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                       nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
  from auth.users u where u.id = p_usuario
  on conflict (id) do nothing;
end $$;

-- Chamada pelo site no login (reparo explícito da conta atual).
create or replace function public.garantir_perfil()
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.garantir_perfil_de(auth.uid());
end $$;

-- Rede de segurança no banco: antes de gravar qualquer linha que aponte para um usuário,
-- o perfil dele é criado se faltar. Assim contas antigas (criadas antes do gatilho de
-- cadastro) nunca mais esbarram em "conta não encontrada", mesmo sem passar pelo site.
create or replace function public.garantir_perfil_antes_de_gravar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.garantir_perfil_de((to_jsonb(new) ->> tg_argv[0])::uuid);
  return new;
end $$;

drop trigger if exists a0_garantir_perfil on public.campanhas;
create trigger a0_garantir_perfil before insert on public.campanhas
  for each row execute function public.garantir_perfil_antes_de_gravar('mestre_id');
drop trigger if exists a0_garantir_perfil on public.participacoes;
create trigger a0_garantir_perfil before insert on public.participacoes
  for each row execute function public.garantir_perfil_antes_de_gravar('usuario_id');
drop trigger if exists a0_garantir_perfil on public.personagens;
create trigger a0_garantir_perfil before insert on public.personagens
  for each row execute function public.garantir_perfil_antes_de_gravar('proprietario_id');
drop trigger if exists a0_garantir_perfil on public.avisos;
create trigger a0_garantir_perfil before insert on public.avisos
  for each row execute function public.garantir_perfil_antes_de_gravar('autor_id');
drop trigger if exists a0_garantir_perfil on public.informacoes_privadas;
create trigger a0_garantir_perfil before insert on public.informacoes_privadas
  for each row execute function public.garantir_perfil_antes_de_gravar('criado_por');
drop trigger if exists a0_garantir_perfil on public.historico_codigos_convite;
create trigger a0_garantir_perfil before insert on public.historico_codigos_convite
  for each row execute function public.garantir_perfil_antes_de_gravar('alterado_por');
drop trigger if exists a0_garantir_perfil on public.atividades;
create trigger a0_garantir_perfil before insert on public.atividades
  for each row execute function public.garantir_perfil_antes_de_gravar('usuario_alvo_id');

revoke all on function public.garantir_perfil_de(uuid) from public, anon, authenticated;
revoke all on function public.garantir_perfil_antes_de_gravar() from public, anon, authenticated;
revoke all on function public.garantir_perfil() from public, anon, authenticated;
grant execute on function public.garantir_perfil() to authenticated;

commit;

-- ------------------------------ PARTE B ------------------------------
begin;

create table if not exists public.npcs (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  nome          text not null check (char_length(btrim(nome)) between 1 and 120),
  historico     text,
  imagem_url    text,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index if not exists npcs_campanha_idx on public.npcs (campanha_id, criado_em);
drop trigger if exists npcs_atualizado on public.npcs;
create trigger npcs_atualizado before update on public.npcs
  for each row execute function public.definir_atualizado_em('atualizado_em');

alter table public.npcs enable row level security;
-- NPCs existem só dentro da campanha e só o mestre atual os vê e manipula.
drop policy if exists npcs_select on public.npcs;
create policy npcs_select on public.npcs for select to authenticated
  using (public.eh_mestre(campanha_id));
drop policy if exists npcs_insert on public.npcs;
create policy npcs_insert on public.npcs for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists npcs_update on public.npcs;
create policy npcs_update on public.npcs for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists npcs_delete on public.npcs;
create policy npcs_delete on public.npcs for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

revoke all on table public.npcs from anon, authenticated;
grant select, delete on public.npcs to authenticated;
grant insert (campanha_id, nome, historico, imagem_url) on public.npcs to authenticated;
grant update (nome, historico, imagem_url)              on public.npcs to authenticated;

-- Imagens de NPC: bucket PRIVADO, só o mestre; limite de 1 MB (bem menor que o de personagens).
--   imagens-npcs: {campanha_id}/{npc_id}/foto.ext
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('imagens-npcs', 'imagens-npcs', false, 1048576, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists npcimg_select on storage.objects;
create policy npcimg_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));
drop policy if exists npcimg_insert on storage.objects;
create policy npcimg_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'imagens-npcs'
              and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1]))
              and public.campanha_ativa(public.uuid_seguro((storage.foldername(name))[1])));
drop policy if exists npcimg_update on storage.objects;
create policy npcimg_update on storage.objects for update to authenticated
  using (bucket_id = 'imagens-npcs' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));
drop policy if exists npcimg_delete on storage.objects;
create policy npcimg_delete on storage.objects for delete to authenticated
  using (bucket_id = 'imagens-npcs' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));

commit;

-- ------------------------------ CONFERÊNCIA ------------------------------
-- Deve mostrar contas_sem_perfil = 0.
select count(*) filter (where p.id is null) as contas_sem_perfil,
       count(*)                              as total_de_contas
from auth.users u left join public.perfis p on p.id = u.id;
