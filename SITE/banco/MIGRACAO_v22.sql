-- =====================================================================
--  MIGRACAO_v22.sql — rolagens de dados (sorteadas no servidor) e histórico
--  Segura de repetir; requer até a v20. Não apaga dados do site.
-- =====================================================================
create table if not exists public.rolagens (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid references public.campanhas (id) on delete cascade,
  autor_id      uuid not null,
  personagem_id uuid references public.personagens (id) on delete cascade,
  npc_id        uuid references public.npcs (id) on delete cascade,
  nome          text not null,
  titulo        text not null,
  resultado     int not null,
  detalhe       jsonb not null,
  criada_em     timestamptz not null default now()
);
create index if not exists rolagens_campanha_idx on public.rolagens (campanha_id, criada_em desc);
alter table public.rolagens enable row level security;
-- Rolagens de criaturas revelariam a ficha: só o mestre as vê.
drop policy if exists rolagens_select on public.rolagens;
create policy rolagens_select on public.rolagens for select to authenticated using (
  autor_id = auth.uid()
  or (criada_em > now() - interval '24 hours' and public.pertence_campanha(campanha_id)
      and (npc_id is null or public.eh_mestre(campanha_id))));
revoke all on public.rolagens from anon, authenticated;
grant select on public.rolagens to authenticated;

-- Um dado de f faces: bytes criptográficos, descartando a sobra para não favorecer nenhum lado.
create or replace function public.sortear_dado(f int)
returns int language plpgsql volatile set search_path = '' as $$
declare x bigint; limite bigint := (4294967296 / f) * f;
begin
  loop
    x := ('x' || left(replace(gen_random_uuid()::text, '-', ''), 8))::bit(32)::bigint;
    if x < limite then return (x % f)::int + 1; end if;
  end loop;
end $$;
revoke all on function public.sortear_dado(int) from public, anon, authenticated;

-- modo 'manter': p_dados d20, fica o maior (p_dados < 1: rola 2 - p_dados e fica o menor), mais p_expr
-- modo 'soma': soma p_expr; no crítico, p_mult multiplica os dados do primeiro termo
create or replace function public.rolar(p_personagem uuid, p_npc uuid, p_titulo text, p_modo text,
  p_dados int, p_expr text, p_mult int)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_camp uuid; v_nome text; v_total int := 0; v_dados jsonb := '[]'; v_fixo int := 0; v_valores int[] := '{}';
  t text[]; q int; faces int; s int; v int; i int; n int; termo int := 0; total_dados int := 0; v_manter int; v_idx int; v_res jsonb;
begin
  if p_personagem is not null then
    select nome into v_nome from public.personagens
      where id = p_personagem and (proprietario_id = auth.uid() or public.eh_mestre_do_personagem(id, false));
    select campanha_id into v_camp from public.personagens_campanhas where personagem_id = p_personagem order by associado_em limit 1;
  else
    select nome, campanha_id into v_nome, v_camp from public.npcs where id = p_npc and public.eh_mestre(campanha_id);
  end if;
  if v_nome is null then raise exception 'Você não pode rolar por este personagem.'; end if;
  if p_modo not in ('manter', 'soma') then raise exception 'Tipo de rolagem inválido.'; end if;
  if length(coalesce(p_expr, '')) > 200 then raise exception 'Fórmula longa demais.'; end if;

  if p_modo = 'manter' then
    n := case when coalesce(p_dados, 1) >= 1 then p_dados else 2 - p_dados end;
    if n > 30 then raise exception 'Dados demais.'; end if;
    for i in 1..n loop v_valores := v_valores || public.sortear_dado(20); end loop;
    select case when p_dados >= 1 then max(x) else min(x) end into v_manter from unnest(v_valores) x;
    v_idx := array_position(v_valores, v_manter);
    for i in 1..n loop v_dados := v_dados || jsonb_build_object('f', 20, 'v', v_valores[i], 'u', i = v_idx); end loop;
    v_total := v_manter;
  end if;

  for t in select regexp_matches(coalesce(p_expr, ''), '([+-])?\s*(\d{1,4})(?:d(\d{1,4}))?', 'g') loop
    termo := termo + 1;
    s := case when t[1] = '-' then -1 else 1 end;
    q := t[2]::int;
    if t[3] is null then
      v_fixo := v_fixo + s * q;
    else
      faces := t[3]::int;
      if p_modo = 'soma' and termo = 1 then q := q * greatest(1, least(coalesce(p_mult, 1), 10)); end if;
      total_dados := total_dados + q;
      if faces < 2 or faces > 1000 or total_dados > 100 then raise exception 'Fórmula fora dos limites.'; end if;
      for i in 1..q loop
        v := public.sortear_dado(faces);
        v_total := v_total + s * v;
        v_dados := v_dados || jsonb_build_object('f', faces, 'v', v, 'u', true);
      end loop;
    end if;
  end loop;
  v_total := v_total + v_fixo;

  v_res := jsonb_build_object('modo', p_modo, 'n', p_dados, 'expr', coalesce(p_expr, ''), 'mult', coalesce(p_mult, 1),
    'dados', v_dados, 'natural', v_manter);
  delete from public.rolagens where criada_em < now() - interval '24 hours' and (campanha_id = v_camp or autor_id = auth.uid());
  insert into public.rolagens (campanha_id, autor_id, personagem_id, npc_id, nome, titulo, resultado, detalhe)
  values (v_camp, auth.uid(), p_personagem, p_npc, v_nome, left(coalesce(p_titulo, 'Rolagem'), 120), v_total, v_res);
  return v_res || jsonb_build_object('nome', v_nome, 'titulo', p_titulo, 'resultado', v_total);
end $$;
revoke all on function public.rolar(uuid,uuid,text,text,int,text,int) from public, anon;
grant execute on function public.rolar(uuid,uuid,text,text,int,text,int) to authenticated;
