-- =====================================================================
--  MIGRAÇÃO v5 — execute UMA vez (no SQL Editor do Supabase).
--  Corrige: "Algo deu errado" ao criar campanha / personagem, causado por
--  contas sem registro em public.perfis.
--  Pode ser executada com segurança mesmo que a v4 já tenha sido aplicada.
-- =====================================================================

-- 4.2b Auto-reparo de perfis: contas criadas ANTES do gatilho (ex.: pelo painel do
-- Supabase) não têm perfil e todas as criações falhariam (chave estrangeira).
create or replace function public.garantir_perfil()
returns void language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then return; end if;
  insert into public.perfis (id, nome_exibicao)
  select u.id,
         left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                       nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
  from auth.users u where u.id = v_uid
  on conflict (id) do nothing;
end $$;

-- Cria o perfil de todas as contas que já existiam antes deste script.
insert into public.perfis (id, nome_exibicao)
select u.id,
       left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                     nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
from auth.users u
on conflict (id) do nothing;


-- criar_campanha e entrar_em_campanha passam a reparar o perfil sozinhas
create or replace function public.criar_campanha(
  p_nome text, p_sistema_rpg text, p_descricao text, p_capa_url text default null)
returns public.campanhas
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_c public.campanhas;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  perform public.garantir_perfil();
  insert into public.campanhas (mestre_id, nome, sistema_rpg, descricao, capa_url)
  values (v_uid, btrim(p_nome), btrim(p_sistema_rpg), btrim(p_descricao), p_capa_url)
  returning * into v_c;
  return v_c;
end $$;

create or replace function public.entrar_em_campanha(p_codigo text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_uid  uuid := auth.uid();
  v_c    public.campanhas;
  v_nome text;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  perform public.garantir_perfil();

  -- Validação no servidor: formato, existência e vigência do código.
  if p_codigo is null or upper(btrim(p_codigo)) !~ '^[A-Z0-9]{1,12}$' then
    raise exception 'Código inválido ou revogado.';
  end if;
  select * into v_c from public.campanhas where codigo_convite = upper(btrim(p_codigo));
  if not found then raise exception 'Código inválido ou revogado.'; end if;
  if v_c.status <> 'ativa' then raise exception 'Esta campanha está arquivada e não aceita novos participantes.'; end if;
  if v_c.mestre_id = v_uid then raise exception 'Você já é o mestre desta campanha.'; end if;
  if exists (select 1 from public.participacoes where campanha_id = v_c.id and usuario_id = v_uid) then
    raise exception 'Você já participa desta campanha.';
  end if;

  insert into public.participacoes (campanha_id, usuario_id) values (v_c.id, v_uid);

  -- presença "pendente" nas sessões ainda agendadas
  insert into public.presencas (sessao_id, campanha_id, usuario_id)
  select s.id, s.campanha_id, v_uid from public.sessoes s
  where s.campanha_id = v_c.id and s.status = 'agendada';

  select nome_exibicao into v_nome from public.perfis where id = v_uid;
  insert into public.avisos (campanha_id, autor_id, tipo, mensagem)
  values (v_c.id, v_uid, 'entrada_jogador', v_nome || ' entrou na campanha.');
  insert into public.atividades (campanha_id, usuario_alvo_id, tipo, descricao)
  values (v_c.id, v_uid, 'entrada_jogador', v_nome || ' entrou na campanha.');

  return v_c.id;
end $$;

revoke all on function public.garantir_perfil() from public, anon, authenticated;
grant execute on function public.garantir_perfil() to authenticated;

-- Conferência: deve retornar 0 (nenhuma conta sem perfil)
select count(*) as contas_sem_perfil
from auth.users u left join public.perfis p on p.id = u.id
where p.id is null;
