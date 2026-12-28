-- =====================================================================
--  MIGRACAO_v10.sql — Homebrews (segura de repetir; requer até a v9)
--  Cada homebrew é pessoal: só o dono vê, edita e exclui.
-- =====================================================================
create table if not exists public.homebrews (
  id            uuid primary key default gen_random_uuid(),
  dono_id       uuid not null references public.perfis (id) on delete cascade,
  titulo        text not null check (char_length(btrim(titulo)) between 1 and 120),
  texto         text not null check (char_length(btrim(texto)) between 1 and 20000),
  em_uso        boolean not null default false,
  aprovada      boolean not null default false,
  criada_em     timestamptz not null default now(),
  atualizada_em timestamptz not null default now()
);
create index if not exists homebrews_dono_idx on public.homebrews (dono_id);

create table if not exists public.homebrews_personagens (
  homebrew_id   uuid not null references public.homebrews (id) on delete cascade,
  personagem_id uuid not null references public.personagens (id) on delete cascade,
  primary key (homebrew_id, personagem_id)
);
create table if not exists public.homebrews_campanhas (
  homebrew_id uuid not null references public.homebrews (id) on delete cascade,
  campanha_id uuid not null references public.campanhas (id) on delete cascade,
  primary key (homebrew_id, campanha_id)
);

alter table public.homebrews enable row level security;
alter table public.homebrews_personagens enable row level security;
alter table public.homebrews_campanhas enable row level security;

drop policy if exists homebrews_select on public.homebrews;
create policy homebrews_select on public.homebrews for select to authenticated using (dono_id = auth.uid());
drop policy if exists homebrews_delete on public.homebrews;
create policy homebrews_delete on public.homebrews for delete to authenticated using (dono_id = auth.uid());
drop policy if exists hb_pers_select on public.homebrews_personagens;
create policy hb_pers_select on public.homebrews_personagens for select to authenticated
  using (exists (select 1 from public.homebrews h where h.id = homebrew_id and h.dono_id = auth.uid()));
drop policy if exists hb_camp_select on public.homebrews_campanhas;
create policy hb_camp_select on public.homebrews_campanhas for select to authenticated
  using (exists (select 1 from public.homebrews h where h.id = homebrew_id and h.dono_id = auth.uid()));

revoke all on public.homebrews, public.homebrews_personagens, public.homebrews_campanhas from anon, authenticated;
grant select, delete on public.homebrews to authenticated;
grant select on public.homebrews_personagens, public.homebrews_campanhas to authenticated;

-- Cria (p_id nulo) ou edita a homebrew e troca os vínculos numa só transação.
create or replace function public.salvar_homebrew(
  p_id uuid, p_titulo text, p_texto text, p_em_uso boolean, p_aprovada boolean,
  p_personagens uuid[], p_campanhas uuid[])
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid := p_id;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.'; end if;
  if exists (select 1 from unnest(p_personagens) x where not exists
       (select 1 from public.personagens p where p.id = x and p.proprietario_id = auth.uid())) then
    raise exception 'Você só pode vincular os seus próprios personagens.';
  end if;
  if exists (select 1 from unnest(p_campanhas) x where not public.pertence_campanha(x)) then
    raise exception 'Você só pode vincular campanhas das quais participa.';
  end if;

  if v_id is null then
    perform public.garantir_perfil_de(auth.uid());
    insert into public.homebrews (dono_id, titulo, texto, em_uso, aprovada)
    values (auth.uid(), btrim(p_titulo), btrim(p_texto), p_em_uso, p_aprovada) returning id into v_id;
  else
    update public.homebrews set titulo = btrim(p_titulo), texto = btrim(p_texto),
      em_uso = p_em_uso, aprovada = p_aprovada, atualizada_em = now()
    where id = v_id and dono_id = auth.uid();
    if not found then raise exception 'Homebrew não encontrada.'; end if;
  end if;

  delete from public.homebrews_personagens where homebrew_id = v_id;
  insert into public.homebrews_personagens select distinct v_id, x from unnest(p_personagens) x;
  delete from public.homebrews_campanhas where homebrew_id = v_id;
  insert into public.homebrews_campanhas select distinct v_id, x from unnest(p_campanhas) x;
  return v_id;
end $$;
revoke all on function public.salvar_homebrew(uuid,text,text,boolean,boolean,uuid[],uuid[]) from public, anon;
grant execute on function public.salvar_homebrew(uuid,text,text,boolean,boolean,uuid[],uuid[]) to authenticated;
