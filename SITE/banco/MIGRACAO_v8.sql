-- =====================================================================
--  MIGRAÇÃO v8 — execute UMA vez no SQL Editor do Supabase (segura de repetir).
--  Efeito: cria a função auxiliar CHAT (aba "Auxiliares"):
--   - coluna campanhas.chat_modo (null = desligado | 'personagens' | 'cris');
--   - tabela chat_mensagens (leitura por todos os integrantes; escrita só por função);
--   - funções definir_chat / enviar_mensagem_chat (validam a identidade no banco);
--   - imagem de NPC passa a ser visível aos integrantes só depois de o NPC falar no chat.
-- =====================================================================
begin;

alter table public.campanhas add column if not exists chat_modo text check (chat_modo in ('personagens', 'cris'));
grant select (chat_modo) on public.campanhas to authenticated;

create table if not exists public.chat_mensagens (
  id               uuid primary key default gen_random_uuid(),
  campanha_id      uuid not null references public.campanhas (id) on delete cascade,
  autor_id         uuid references public.perfis (id) on delete set null,   -- quem digitou de verdade
  modo             text not null check (modo in ('personagens', 'cris')),  -- modo do chat quando foi enviada
  tipo_remetente   text not null check (tipo_remetente in ('personagem', 'npc', 'mestre', 'cris')),
  personagem_id    uuid references public.personagens (id) on delete set null,
  npc_id           uuid references public.npcs (id) on delete set null,
  -- identidade "congelada" no momento do envio (continua certa mesmo se o NPC/personagem mudar)
  remetente_nome   text not null check (char_length(btrim(remetente_nome)) between 1 and 120),
  remetente_imagem text,
  remetente_bucket text check (remetente_bucket in ('imagens-personagens', 'imagens-npcs')),
  -- rótulo de RP escolhido pelo jogador. NÃO esconde a mensagem de ninguém.
  confidencial     boolean not null default false,
  texto            text not null check (char_length(btrim(texto)) between 1 and 2000),
  criada_em        timestamptz not null default now()
);
create index if not exists chat_mensagens_campanha_idx on public.chat_mensagens (campanha_id, criada_em);

-- ---------------------------------------------------------------------
-- Funções auxiliares: chat (um único por campanha; o mestre escolhe o modo)
-- ---------------------------------------------------------------------
create or replace function public.chat_ativo(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.campanhas c where c.id = p_campanha and c.chat_modo is not null);
$$;

-- A imagem de um NPC só é visível aos integrantes depois de o NPC "falar" no chat.
create or replace function public.pode_ver_imagem_npc(p_caminho text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.chat_mensagens m
    where m.remetente_bucket = 'imagens-npcs' and m.remetente_imagem = p_caminho
      and public.pertence_campanha(m.campanha_id) and public.chat_ativo(m.campanha_id));
$$;

-- Mestre liga/desliga o chat e escolhe o modo ('personagens' ou 'cris'; null = desligado).
-- As mensagens ficam guardadas quando desligado.
create or replace function public.definir_chat(p_campanha_id uuid, p_modo text)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode ativar ou desativar o chat.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(p_campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if p_modo is not null and p_modo not in ('personagens', 'cris') then raise exception 'Modo de chat inválido.'; end if;
  update public.campanhas set chat_modo = p_modo where id = p_campanha_id;
end $$;

-- ÚNICA porta de entrada de mensagens. A identidade é validada aqui (nunca confiada ao navegador):
--   jogador  -> só como um personagem SEU que está nesta campanha; pode marcar confidencial/pública;
--   mestre   -> como "Mestre" (ou "CRIS", no modo CRIS) ou como um NPC cadastrado desta campanha.
create or replace function public.enviar_mensagem_chat(
  p_campanha_id uuid, p_texto text, p_personagem_id uuid default null,
  p_npc_id uuid default null, p_confidencial boolean default false)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid(); v_c public.campanhas; v_texto text := btrim(coalesce(p_texto, ''));
  v_tipo text; v_nome text; v_img text; v_bucket text; v_conf boolean := coalesce(p_confidencial, false); v_id uuid;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_c from public.campanhas where id = p_campanha_id;
  if not found or not public.pertence_campanha(p_campanha_id) then
    raise exception 'Campanha não encontrada.' using errcode = '42501';
  end if;
  if v_c.status <> 'ativa' then raise exception 'Campanha arquivada: o chat é somente para consulta.'; end if;
  if v_c.chat_modo is null then raise exception 'O chat não está ativado nesta campanha.'; end if;
  if char_length(v_texto) = 0 then raise exception 'Escreva uma mensagem.'; end if;
  if char_length(v_texto) > 2000 then raise exception 'A mensagem pode ter no máximo 2000 caracteres.'; end if;

  if v_c.mestre_id = v_uid then
    if p_personagem_id is not null then raise exception 'O mestre não fala como personagem de jogador.'; end if;
    v_conf := false;  -- a marca confidencial/pública é dos jogadores
    if p_npc_id is not null then
      select n.nome, n.imagem_url into v_nome, v_img from public.npcs n
      where n.id = p_npc_id and n.campanha_id = p_campanha_id;
      if not found then raise exception 'NPC não encontrado nesta campanha.'; end if;
      v_tipo := 'npc'; v_bucket := case when v_img is null then null else 'imagens-npcs' end;
    elsif v_c.chat_modo = 'cris' then
      v_tipo := 'cris'; v_nome := 'CRIS';
    else
      v_tipo := 'mestre'; v_nome := 'Mestre';
    end if;
  else
    if p_npc_id is not null then raise exception 'Somente o mestre fala como NPC.' using errcode = '42501'; end if;
    if p_personagem_id is null then raise exception 'Escolha um dos seus personagens para falar.'; end if;
    select p.nome, p.imagem_url into v_nome, v_img
    from public.personagens p
    join public.personagens_campanhas pc on pc.personagem_id = p.id
    where p.id = p_personagem_id and p.proprietario_id = v_uid and pc.campanha_id = p_campanha_id;
    if not found then
      raise exception 'Este personagem não é seu ou não está nesta campanha.' using errcode = '42501';
    end if;
    v_tipo := 'personagem'; v_bucket := case when v_img is null then null else 'imagens-personagens' end;
  end if;

  insert into public.chat_mensagens (campanha_id, autor_id, modo, tipo_remetente, personagem_id, npc_id,
                                     remetente_nome, remetente_imagem, remetente_bucket, confidencial, texto)
  values (p_campanha_id, v_uid, v_c.chat_modo, v_tipo,
          case when v_tipo = 'personagem' then p_personagem_id end,
          case when v_tipo = 'npc' then p_npc_id end,
          v_nome, v_img, v_bucket, v_conf, v_texto)
  returning id into v_id;
  return v_id;
end $$;

alter table public.chat_mensagens enable row level security;
-- Todos os integrantes leem todas as mensagens (o rótulo confidencial/pública não restringe leitura).
-- Com o chat desligado, só o mestre enxerga o histórico. Ninguém escreve direto: só pela função.
drop policy if exists chat_select on public.chat_mensagens;
create policy chat_select on public.chat_mensagens for select to authenticated
  using (public.eh_mestre(campanha_id)
         or (public.pertence_campanha(campanha_id) and public.chat_ativo(campanha_id)));
grant select on public.chat_mensagens to authenticated;

revoke all on table public.chat_mensagens from anon, authenticated;
grant select on public.chat_mensagens to authenticated;

revoke all on function public.chat_ativo(uuid), public.pode_ver_imagem_npc(text),
  public.definir_chat(uuid, text), public.enviar_mensagem_chat(uuid, text, uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.chat_ativo(uuid), public.pode_ver_imagem_npc(text),
  public.definir_chat(uuid, text), public.enviar_mensagem_chat(uuid, text, uuid, uuid, boolean) to authenticated;

drop policy if exists npcimg_select on storage.objects;
create policy npcimg_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs'
         and (public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1]))
              or public.pode_ver_imagem_npc(name)));  -- integrantes só veem a imagem de NPC que já falou no chat

-- Atualização instantânea do chat (Realtime respeita o RLS). Se o projeto não tiver a publicação, o site usa consulta periódica.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'chat_mensagens') then
    alter publication supabase_realtime add table public.chat_mensagens;
  end if;
end $$;

commit;
