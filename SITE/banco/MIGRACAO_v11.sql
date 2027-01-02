-- =====================================================================
--  MIGRACAO_v11.sql — NPCs conhecidos, Organizações e Anotações
--  Segura de repetir; requer até a v10.
-- =====================================================================
alter table public.npcs add column if not exists conhecido boolean not null default false;
grant insert (conhecido), update (conhecido) on public.npcs to authenticated;
drop policy if exists npcs_select_conhecidos on public.npcs;
create policy npcs_select_conhecidos on public.npcs for select to authenticated
  using (conhecido and public.eh_jogador(campanha_id));
drop policy if exists npcimg_select_conhecidos on storage.objects;
create policy npcimg_select_conhecidos on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs' and exists (select 1 from public.npcs n
         where n.imagem_url = storage.objects.name and n.conhecido and public.eh_jogador(n.campanha_id)
           and n.campanha_id = public.uuid_seguro((storage.foldername(storage.objects.name))[1])));

-- Organizações (só o mestre)
create table if not exists public.npc_organizacoes (
  id          uuid primary key default gen_random_uuid(),
  campanha_id uuid not null references public.campanhas (id) on delete cascade,
  nome        text not null check (char_length(btrim(nome)) between 1 and 80),
  unique (campanha_id, nome)
);
create table if not exists public.npc_organizacoes_membros (
  organizacao_id uuid not null references public.npc_organizacoes (id) on delete cascade,
  npc_id         uuid not null references public.npcs (id) on delete cascade,
  primary key (organizacao_id, npc_id)
);
alter table public.npc_organizacoes enable row level security;
alter table public.npc_organizacoes_membros enable row level security;
drop policy if exists orgs_mestre on public.npc_organizacoes;
create policy orgs_mestre on public.npc_organizacoes for all to authenticated
  using (public.eh_mestre(campanha_id)) with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists orgm_select on public.npc_organizacoes_membros;
create policy orgm_select on public.npc_organizacoes_membros for select to authenticated
  using (exists (select 1 from public.npc_organizacoes o where o.id = organizacao_id and public.eh_mestre(o.campanha_id)));
revoke all on public.npc_organizacoes, public.npc_organizacoes_membros from anon, authenticated;
grant select, insert, update, delete on public.npc_organizacoes to authenticated;
grant select on public.npc_organizacoes_membros to authenticated;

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
    select p_org, n.id from public.npcs n where n.campanha_id = v_camp and n.id = any (p_npcs);
end $$;

create or replace function public.definir_organizacoes_do_npc(p_npc uuid, p_orgs uuid[])
returns void language plpgsql security definer set search_path = '' as $$
declare v_camp uuid;
begin
  select campanha_id into v_camp from public.npcs where id = p_npc;
  if v_camp is null or not public.eh_mestre(v_camp) or not public.campanha_ativa(v_camp) then
    raise exception 'Só o mestre de uma campanha ativa pode organizar NPCs.';
  end if;
  delete from public.npc_organizacoes_membros where npc_id = p_npc;
  insert into public.npc_organizacoes_membros
    select o.id, p_npc from public.npc_organizacoes o where o.campanha_id = v_camp and o.id = any (p_orgs);
end $$;

-- Anotações
create table if not exists public.anotacoes (
  id            uuid primary key default gen_random_uuid(),
  autor_id      uuid not null references public.perfis (id) on delete cascade,
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  sessao_id     uuid references public.sessoes (id) on delete set null,
  missao_id     uuid references public.missoes (id) on delete set null,
  npc_id        uuid references public.npcs (id) on delete set null,
  titulo        text not null check (char_length(btrim(titulo)) between 1 and 120),
  texto         text not null check (char_length(btrim(texto)) between 1 and 20000),
  visibilidade  text not null default 'privado' check (visibilidade in ('privado', 'jogadores', 'todos')),
  atualizada_em timestamptz not null default now()
);
create index if not exists anotacoes_campanha_idx on public.anotacoes (campanha_id);
alter table public.anotacoes enable row level security;
drop policy if exists anotacoes_select on public.anotacoes;
create policy anotacoes_select on public.anotacoes for select to authenticated using (
  autor_id = auth.uid()
  or (visibilidade = 'todos' and public.pertence_campanha(campanha_id))
  or (visibilidade = 'jogadores' and public.eh_jogador(campanha_id)));
drop policy if exists anotacoes_delete on public.anotacoes;
create policy anotacoes_delete on public.anotacoes for delete to authenticated using (autor_id = auth.uid());
revoke all on public.anotacoes from anon, authenticated;
grant select, delete on public.anotacoes to authenticated;

create or replace function public.salvar_anotacao(
  p_id uuid, p_campanha uuid, p_sessao uuid, p_missao uuid, p_npc uuid,
  p_titulo text, p_texto text, p_visibilidade text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid := p_id; v_mestre boolean := public.eh_mestre(p_campanha);
begin
  if auth.uid() is null or not public.pertence_campanha(p_campanha) then
    raise exception 'Você não participa desta campanha.';
  end if;
  if (p_sessao is not null and not exists (select 1 from public.sessoes s join public.campanhas c on c.id = s.campanha_id
        where s.id = p_sessao and c.id = p_campanha and (v_mestre or c.historico_publico or s.status = 'agendada')))
     or (p_missao is not null and not exists (select 1 from public.missoes m
        where m.id = p_missao and m.campanha_id = p_campanha and (v_mestre or m.visibilidade = 'disponivel')))
     or (p_npc is not null and not exists (select 1 from public.npcs n
        where n.id = p_npc and n.campanha_id = p_campanha and (v_mestre or n.conhecido))) then
    raise exception 'Sessão, missão ou NPC indisponível nesta campanha.';
  end if;
  if v_id is null then
    perform public.garantir_perfil_de(auth.uid());
    insert into public.anotacoes (autor_id, campanha_id, sessao_id, missao_id, npc_id, titulo, texto, visibilidade)
    values (auth.uid(), p_campanha, p_sessao, p_missao, p_npc, btrim(p_titulo), btrim(p_texto), p_visibilidade) returning id into v_id;
  else
    update public.anotacoes set campanha_id = p_campanha, sessao_id = p_sessao, missao_id = p_missao, npc_id = p_npc,
      titulo = btrim(p_titulo), texto = btrim(p_texto), visibilidade = p_visibilidade, atualizada_em = now()
    where id = v_id and autor_id = auth.uid();
    if not found then raise exception 'Anotação não encontrada.'; end if;
  end if;
  return v_id;
end $$;

revoke all on function public.definir_membros_organizacao(uuid,uuid[]), public.definir_organizacoes_do_npc(uuid,uuid[]),
  public.salvar_anotacao(uuid,uuid,uuid,uuid,uuid,text,text,text) from public, anon;
grant execute on function public.definir_membros_organizacao(uuid,uuid[]), public.definir_organizacoes_do_npc(uuid,uuid[]),
  public.salvar_anotacao(uuid,uuid,uuid,uuid,uuid,text,text,text) to authenticated;
