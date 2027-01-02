-- =====================================================================
--  MIGRACAO_v13.sql — criaturas, estatísticas e Escudo do Mestre
--  Segura de repetir; requer até a v12.
-- =====================================================================
alter table public.npcs add column if not exists tipo text not null default 'npc' check (tipo in ('npc','monstro','ser'));
grant insert (tipo), update (tipo) on public.npcs to authenticated;
alter table public.personagens add column if not exists estatisticas jsonb not null default '{}' check (jsonb_typeof(estatisticas) = 'object');
grant insert (estatisticas), update (estatisticas) on public.personagens to authenticated;

create table if not exists public.combates (
  campanha_id uuid primary key references public.campanhas (id) on delete cascade,
  ativo       boolean not null default false
);
create table if not exists public.combate_participantes (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  personagem_id uuid references public.personagens (id) on delete cascade,
  npc_id        uuid references public.npcs (id) on delete cascade,
  iniciativa    int not null default 0,
  check ((personagem_id is null) <> (npc_id is null)),
  unique (campanha_id, personagem_id)
);
create table if not exists public.combate_aliados (
  id             uuid primary key default gen_random_uuid(),
  campanha_id    uuid not null references public.campanhas (id) on delete cascade,
  npc_id         uuid references public.npcs (id) on delete set null,
  nome           text not null check (char_length(btrim(nome)) between 1 and 80),
  efeito_ativo   text check (char_length(efeito_ativo) <= 2000),
  efeito_passivo text check (char_length(efeito_passivo) <= 2000),
  publicado      boolean not null default false
);
alter table public.combates enable row level security;
alter table public.combate_participantes enable row level security;
alter table public.combate_aliados enable row level security;

-- Só o mestre lê e grava direto; os jogadores recebem os dados por combate_estado().
drop policy if exists combates_mestre on public.combates;
create policy combates_mestre on public.combates for all to authenticated
  using (public.eh_mestre(campanha_id)) with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists combpart_mestre on public.combate_participantes;
create policy combpart_mestre on public.combate_participantes for all to authenticated
  using (public.eh_mestre(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id)
    and (npc_id is null or exists (select 1 from public.npcs n where n.id = npc_id and n.campanha_id = combate_participantes.campanha_id))
    and (personagem_id is null or exists (select 1 from public.personagens_campanhas pc
         where pc.personagem_id = combate_participantes.personagem_id and pc.campanha_id = combate_participantes.campanha_id)));
drop policy if exists combali_mestre on public.combate_aliados;
create policy combali_mestre on public.combate_aliados for all to authenticated
  using (public.eh_mestre(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id)
    and (npc_id is null or exists (select 1 from public.npcs n where n.id = npc_id and n.campanha_id = combate_aliados.campanha_id)));
revoke all on public.combates, public.combate_participantes, public.combate_aliados from anon, authenticated;
grant select, insert, update, delete on public.combates, public.combate_participantes, public.combate_aliados to authenticated;

create or replace function public.agentes_do_escudo(p_campanha uuid)
returns table (personagem_id uuid, proprietario_id uuid, nome text, jogador text, imagem_url text, estatisticas jsonb)
language sql stable security definer set search_path = '' as $$
  select p.id, p.proprietario_id, p.nome, u.nome_exibicao, p.imagem_url, p.estatisticas
  from public.personagens_campanhas pc
  join public.personagens p on p.id = pc.personagem_id
  join public.perfis u on u.id = p.proprietario_id
  where pc.campanha_id = p_campanha and public.pertence_campanha(p_campanha)
  order by pc.associado_em;
$$;

create or replace function public.ajustar_estatistica(p_personagem uuid, p_chave text, p_delta int)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_chave not in ('vida','san','pe') then raise exception 'Estatística inválida.'; end if;
  update public.personagens set estatisticas = jsonb_set(estatisticas, array[p_chave], to_jsonb(
      greatest(0, least(coalesce(nullif((estatisticas->>(p_chave || '_max'))::int, 0), 9999),
                        coalesce((estatisticas->>p_chave)::int, 0) + p_delta))))
  where id = p_personagem and (proprietario_id = auth.uid() or public.eh_mestre_do_personagem(p_personagem, true));
  if not found then raise exception 'Você não pode alterar este personagem.'; end if;
end $$;

-- Iniciativa e aliados. Jogadores só recebem com o combate ativo, e aliados só se postados.
create or replace function public.combate_estado(p_campanha uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_mestre boolean := public.eh_mestre(p_campanha); v_ativo boolean;
begin
  if not public.pertence_campanha(p_campanha) then raise exception 'Você não participa desta campanha.'; end if;
  select coalesce((select ativo from public.combates where campanha_id = p_campanha), false) into v_ativo;
  if not v_ativo and not v_mestre then return jsonb_build_object('ativo', false); end if;
  return jsonb_build_object('ativo', v_ativo,
    'participantes', coalesce((select jsonb_agg(x order by x.iniciativa desc, x.nome) from (
        select c.id, c.iniciativa, c.personagem_id, coalesce(p.nome, n.nome) as nome,
               coalesce(p.imagem_url, n.imagem_url) as imagem
        from public.combate_participantes c
        left join public.personagens p on p.id = c.personagem_id
        left join public.npcs n on n.id = c.npc_id
        where c.campanha_id = p_campanha and (c.personagem_id is null or exists (select 1 from public.personagens_campanhas pc
              where pc.personagem_id = c.personagem_id and pc.campanha_id = p_campanha))) x), '[]'),
    'aliados', coalesce((select jsonb_agg(y order by y.nome) from (
        select a.id, a.nome, a.efeito_ativo, a.efeito_passivo, a.publicado, n.nome as vinculo
        from public.combate_aliados a left join public.npcs n on n.id = a.npc_id
        where a.campanha_id = p_campanha and (v_mestre or a.publicado)) y), '[]'));
end $$;

-- Jogadores veem a imagem de um inimigo enquanto ele está num combate ativo (sem ver a ficha).
create or replace function public.pode_ver_imagem_combate(p_caminho text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.npcs n
    join public.combate_participantes p on p.npc_id = n.id
    join public.combates c on c.campanha_id = n.campanha_id and c.ativo
    where n.imagem_url = p_caminho and public.eh_jogador(n.campanha_id));
$$;
drop policy if exists npcimg_select_combate on storage.objects;
create policy npcimg_select_combate on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs' and public.pode_ver_imagem_combate(name));

revoke all on function public.agentes_do_escudo(uuid), public.ajustar_estatistica(uuid,text,int),
  public.combate_estado(uuid), public.pode_ver_imagem_combate(text) from public, anon;
grant execute on function public.agentes_do_escudo(uuid), public.ajustar_estatistica(uuid,text,int),
  public.combate_estado(uuid), public.pode_ver_imagem_combate(text) to authenticated;
