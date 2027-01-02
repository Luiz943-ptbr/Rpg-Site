-- =====================================================================
--  MIGRACAO_v12.sql — comentários em anotações e correção pelo mestre
--  Segura de repetir; requer até a v11.
-- =====================================================================
alter table public.anotacoes add column if not exists corrigida_em timestamptz;

create table if not exists public.anotacao_comentarios (
  id          uuid primary key default gen_random_uuid(),
  anotacao_id uuid not null references public.anotacoes (id) on delete cascade,
  autor_id    uuid not null default auth.uid() references public.perfis (id) on delete cascade,
  texto       text not null check (char_length(btrim(texto)) between 1 and 2000),
  criado_em   timestamptz not null default now()
);
create index if not exists anotacao_coment_idx on public.anotacao_comentarios (anotacao_id, criado_em);
alter table public.anotacao_comentarios enable row level security;
-- A consulta a anotacoes respeita o RLS dela: só comenta/lê quem enxerga a anotação.
drop policy if exists anotcom_select on public.anotacao_comentarios;
create policy anotcom_select on public.anotacao_comentarios for select to authenticated
  using (exists (select 1 from public.anotacoes a where a.id = anotacao_id));
drop policy if exists anotcom_insert on public.anotacao_comentarios;
create policy anotcom_insert on public.anotacao_comentarios for insert to authenticated
  with check (autor_id = auth.uid() and exists (select 1 from public.anotacoes a
    where a.id = anotacao_id and a.visibilidade <> 'privado'
      and public.pertence_campanha(a.campanha_id) and public.campanha_ativa(a.campanha_id)));
drop policy if exists anotcom_delete on public.anotacao_comentarios;
create policy anotcom_delete on public.anotacao_comentarios for delete to authenticated
  using (autor_id = auth.uid() or exists (select 1 from public.anotacoes a where a.id = anotacao_id and a.autor_id = auth.uid()));
revoke all on public.anotacao_comentarios from anon, authenticated;
grant select, delete on public.anotacao_comentarios to authenticated;
grant insert (anotacao_id, texto) on public.anotacao_comentarios to authenticated;

create or replace function public.corrigir_anotacao(p_id uuid, p_titulo text, p_texto text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.anotacoes set titulo = btrim(p_titulo), texto = btrim(p_texto), corrigida_em = now()
  where id = p_id and visibilidade = 'todos' and autor_id <> auth.uid()
    and public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id);
  if not found then raise exception 'Só o mestre pode corrigir anotações visíveis a ele, em campanha ativa.'; end if;
end $$;
revoke all on function public.corrigir_anotacao(uuid,text,text) from public, anon;
grant execute on function public.corrigir_anotacao(uuid,text,text) to authenticated;
