-- =====================================================================
--  MIGRAÇÃO v6 — execute UMA vez no banco que você já criou.
--  Efeito: uma missão passa a poder ser ligada a VÁRIAS sessões.
--   - cria a tabela missoes_sessoes e copia as ligações que já existiam;
--   - remove a coluna missoes.sessao_id;
--   - sessão cancelada não aceita ligação; ao cancelar, as ligações caem;
--   - listar_missoes passa a devolver sessao_ids (lista) no lugar de sessao_id.
-- =====================================================================
begin;

alter table public.missoes add constraint missoes_id_campanha_unico unique (id, campanha_id);

create table public.missoes_sessoes (
  missao_id    uuid not null,
  sessao_id    uuid not null,
  campanha_id  uuid not null,
  vinculada_em timestamptz not null default now(),
  primary key (missao_id, sessao_id),
  -- missão e sessão precisam ser da MESMA campanha
  constraint ms_missao_fk foreign key (missao_id, campanha_id)
    references public.missoes (id, campanha_id) on delete cascade,
  constraint ms_sessao_fk foreign key (sessao_id, campanha_id)
    references public.sessoes (id, campanha_id) on delete cascade
);
create index ms_sessao_idx   on public.missoes_sessoes (sessao_id);
create index ms_campanha_idx on public.missoes_sessoes (campanha_id);

-- copia as ligações atuais (ignorando as que apontam para sessão cancelada)
insert into public.missoes_sessoes (missao_id, sessao_id, campanha_id)
select m.id, m.sessao_id, m.campanha_id
from public.missoes m
join public.sessoes s on s.id = m.sessao_id and s.campanha_id = m.campanha_id
where m.sessao_id is not null and s.status <> 'cancelada';

alter table public.missoes drop constraint missoes_sessao_fk;
alter table public.missoes drop column sessao_id;

-- Missão nunca é ligada a sessão cancelada.
create or replace function public.validar_vinculo_missao_sessao()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.sessoes s where s.id = new.sessao_id and s.status = 'cancelada') then
    raise exception 'Uma missão não pode ser ligada a uma sessão cancelada.';
  end if;
  return new;
end $$;
create trigger ms_validar before insert on public.missoes_sessoes
  for each row execute function public.validar_vinculo_missao_sessao();

-- Define, de uma vez, TODAS as sessões ligadas a uma missão (uma missão pode ter várias).
-- Quem sai da lista é desligado; quem entra é ligado. Sessão cancelada é recusada.
create or replace function public.definir_sessoes_da_missao(p_missao_id uuid, p_sessao_ids uuid[])
returns void
language plpgsql security definer set search_path = '' as $$
declare v_m public.missoes; v_ids uuid[] := coalesce(p_sessao_ids, '{}');
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_m from public.missoes where id = p_missao_id for update;
  if not found then raise exception 'Missão não encontrada.'; end if;
  if not public.eh_mestre(v_m.campanha_id) then
    raise exception 'Somente o mestre pode ligar missões a sessões.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_m.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if exists (select 1 from unnest(v_ids) as u(id)
             where not exists (select 1 from public.sessoes s where s.id = u.id and s.campanha_id = v_m.campanha_id)) then
    raise exception 'Sessão inválida para esta campanha.';
  end if;
  if exists (select 1 from public.sessoes s where s.id = any (v_ids) and s.status = 'cancelada') then
    raise exception 'Uma missão não pode ser ligada a uma sessão cancelada.';
  end if;
  delete from public.missoes_sessoes where missao_id = p_missao_id and not (sessao_id = any (v_ids));
  insert into public.missoes_sessoes (missao_id, sessao_id, campanha_id)
  select p_missao_id, u.id, v_m.campanha_id from unnest(v_ids) as u(id)
  on conflict do nothing;
end $$;

-- cancelar sessão: também desfaz as ligações com missões
create or replace function public.cancelar_sessao(p_sessao_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_s public.sessoes;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_s from public.sessoes where id = p_sessao_id for update;
  if not found then raise exception 'Sessão não encontrada.'; end if;
  if not public.eh_mestre(v_s.campanha_id) then
    raise exception 'Somente o mestre pode cancelar sessões.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_s.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if v_s.status <> 'agendada' then raise exception 'Somente sessões agendadas podem ser canceladas.'; end if;

  delete from public.missoes_sessoes where sessao_id = p_sessao_id;  -- missões deixam de ligar-se à sessão cancelada
  update public.sessoes set status = 'cancelada', cancelada_em = now() where id = p_sessao_id;  -- presenças preservadas (decisão 6)
  insert into public.avisos (campanha_id, autor_id, tipo, titulo, mensagem)
  values (v_s.campanha_id, v_uid, 'sessao_cancelada', 'Sessão cancelada',
          'A sessão "' || v_s.titulo || '" de ' || to_char(v_s.data_sessao, 'DD/MM/YYYY') ||
          ' às ' || to_char(v_s.horario, 'HH24:MI') || ' foi cancelada.');
  insert into public.atividades (campanha_id, tipo, descricao)
  values (v_s.campanha_id, 'sessao_cancelada', 'Sessão cancelada: ' || v_s.titulo || '.');
end $$;

drop function public.listar_missoes(uuid);
-- Missões: oculta some para jogador; bloqueada mostra só que existe (sem título,
-- descrição, estado nem sessões). sessao_ids = sessões às quais a missão está ligada.
create or replace function public.listar_missoes(p_campanha_id uuid)
returns table (id uuid, campanha_id uuid, titulo text, descricao text, estado text,
               visibilidade text, sessao_ids uuid[], bloqueada boolean, criada_em timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.id, m.campanha_id,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.titulo end,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.descricao end,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.estado end,
         m.visibilidade,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel'
              then array (select ms.sessao_id from public.missoes_sessoes ms
                          where ms.missao_id = m.id order by ms.vinculada_em)
              else '{}'::uuid[] end,
         (m.visibilidade = 'bloqueada' and not public.eh_mestre(m.campanha_id)),
         m.criada_em
  from public.missoes m
  where m.campanha_id = p_campanha_id
    and public.pertence_campanha(p_campanha_id)
    and (public.eh_mestre(p_campanha_id) or m.visibilidade in ('disponivel', 'bloqueada'))
  order by m.criada_em;
$$;

alter table public.missoes_sessoes enable row level security;
-- vê as ligações quem vê a missão (jogador: só as disponíveis; mestre: todas)
create policy ms_select on public.missoes_sessoes for select to authenticated
  using (public.pertence_campanha(campanha_id)
         and exists (select 1 from public.missoes m where m.id = missoes_sessoes.missao_id));
grant select on public.missoes_sessoes to authenticated;  -- escrita só pela função definir_sessoes_da_missao

revoke all on function public.validar_vinculo_missao_sessao() from public, anon, authenticated;
revoke all on function public.definir_sessoes_da_missao(uuid, uuid[]) from public, anon, authenticated;
revoke all on function public.listar_missoes(uuid) from public, anon, authenticated;
revoke all on function public.cancelar_sessao(uuid) from public, anon, authenticated;
grant execute on function public.definir_sessoes_da_missao(uuid, uuid[]) to authenticated;
grant execute on function public.listar_missoes(uuid) to authenticated;
grant execute on function public.cancelar_sessao(uuid) to authenticated;
revoke all on table public.missoes_sessoes from anon, authenticated;
grant select on public.missoes_sessoes to authenticated;

commit;
