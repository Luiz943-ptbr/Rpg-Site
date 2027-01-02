-- =====================================================================
--  MIGRACAO_v18.sql — apagar avisos/arco, conversas privadas e Teste de Tecnologia
--  Segura de repetir; requer até a v17.
-- =====================================================================
grant delete on public.avisos, public.arcos to authenticated;
drop policy if exists avisos_delete_mestre on public.avisos;
create policy avisos_delete_mestre on public.avisos for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists arcos_delete on public.arcos;
create policy arcos_delete on public.arcos for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

-- Monstros não falam no chat
create or replace function public.tg_chat_sem_monstro()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.npcs where id = new.npc_id and tipo = 'monstro') then
    raise exception 'Monstros não participam do bate-papo.';
  end if;
  return new;
end $$;
drop trigger if exists chat_sem_monstro on public.chat_mensagens;
create trigger chat_sem_monstro before insert on public.chat_mensagens for each row execute function public.tg_chat_sem_monstro();

-- Informações confidenciais online
create table if not exists public.personagem_confidencial (
  personagem_id uuid primary key references public.personagens (id) on delete cascade,
  texto text not null default '' check (char_length(texto) <= 4000)
);
create table if not exists public.npc_confidencial (
  npc_id uuid primary key references public.npcs (id) on delete cascade,
  texto text not null default '' check (char_length(texto) <= 4000)
);
alter table public.personagem_confidencial enable row level security;
alter table public.npc_confidencial enable row level security;
drop policy if exists persconf on public.personagem_confidencial;
create policy persconf on public.personagem_confidencial for all to authenticated
  using (public.eh_mestre_do_personagem(personagem_id, false)
         or exists (select 1 from public.personagens p where p.id = personagem_id and p.proprietario_id = auth.uid()))
  with check (public.eh_mestre_do_personagem(personagem_id, true)
         or exists (select 1 from public.personagens p where p.id = personagem_id and p.proprietario_id = auth.uid()));
drop policy if exists npcconf on public.npc_confidencial;
create policy npcconf on public.npc_confidencial for all to authenticated
  using (exists (select 1 from public.npcs n where n.id = npc_id and public.eh_mestre(n.campanha_id)))
  with check (exists (select 1 from public.npcs n where n.id = npc_id and public.eh_mestre(n.campanha_id)));
revoke all on public.personagem_confidencial, public.npc_confidencial from anon, authenticated;
grant select, insert, update on public.personagem_confidencial, public.npc_confidencial to authenticated;

-- Conversas privadas: nenhuma leitura direta; tudo passa pelas funções, que escondem quem é "desconhecido".
create table if not exists public.conversas (
  id uuid primary key default gen_random_uuid(),
  campanha_id uuid not null references public.campanhas (id) on delete cascade,
  a_usuario uuid not null references public.perfis (id) on delete cascade,
  b_usuario uuid not null references public.perfis (id) on delete cascade,
  a_personagem uuid references public.personagens (id) on delete cascade,
  a_npc uuid references public.npcs (id) on delete cascade,
  b_personagem uuid references public.personagens (id) on delete cascade,
  b_npc uuid references public.npcs (id) on delete cascade,
  conhecido boolean not null default false,
  criada_em timestamptz not null default now()
);
create table if not exists public.conversa_mensagens (
  id uuid primary key default gen_random_uuid(),
  conversa_id uuid not null references public.conversas (id) on delete cascade,
  lado text not null check (lado in ('a','b')),
  texto text not null check (char_length(btrim(texto)) between 1 and 2000),
  criada_em timestamptz not null default clock_timestamp()
);
create table if not exists public.chat_testes (
  id uuid primary key default gen_random_uuid(),
  campanha_id uuid not null references public.campanhas (id) on delete cascade,
  conversa_id uuid references public.conversas (id) on delete set null,
  solicitante_id uuid not null references public.perfis (id) on delete cascade,
  solicitante_nome text not null,
  alvo_personagem uuid references public.personagens (id) on delete cascade,
  alvo_npc uuid references public.npcs (id) on delete cascade,
  alvo_nome text not null,
  alvo_rotulo text not null,
  status text not null default 'pendente' check (status in ('pendente','aceito','recusado')),
  info text,
  criado_em timestamptz not null default now()
);
alter table public.conversas enable row level security;
alter table public.conversa_mensagens enable row level security;
alter table public.chat_testes enable row level security;
revoke all on public.conversas, public.conversa_mensagens, public.chat_testes from anon, authenticated;

create or replace function public.nome_identidade(p_personagem uuid, p_npc uuid)
returns text language sql stable security definer set search_path = '' as $$
  select coalesce((select nome from public.personagens where id = p_personagem), (select nome from public.npcs where id = p_npc), '—');
$$;

-- p_meu / p_alvo: 'p:<id do personagem>' ou 'n:<id do NPC>'
create or replace function public.criar_conversa(p_campanha uuid, p_meu text, p_alvo text, p_conhecido boolean)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_mestre boolean := public.eh_mestre(p_campanha); v_dono uuid; a_p uuid; a_n uuid; b_p uuid; b_n uuid; b_u uuid; v_id uuid;
begin
  if not public.pertence_campanha(p_campanha) or not public.campanha_ativa(p_campanha) then
    raise exception 'Só integrantes de uma campanha ativa podem conversar.';
  end if;
  select mestre_id into v_dono from public.campanhas where id = p_campanha;
  if p_meu like 'p:%' then
    select p.id into a_p from public.personagens p join public.personagens_campanhas pc on pc.personagem_id = p.id
     where p.id = substr(p_meu, 3)::uuid and pc.campanha_id = p_campanha and p.proprietario_id = auth.uid();
  elsif v_mestre then
    select id into a_n from public.npcs where id = substr(p_meu, 3)::uuid and campanha_id = p_campanha and tipo <> 'monstro';
  end if;
  if a_p is null and a_n is null then raise exception 'Escolha uma identidade sua.'; end if;
  if p_alvo like 'p:%' then
    select p.id, p.proprietario_id into b_p, b_u from public.personagens p join public.personagens_campanhas pc on pc.personagem_id = p.id
     where p.id = substr(p_alvo, 3)::uuid and pc.campanha_id = p_campanha;
  else
    select id, v_dono into b_n, b_u from public.npcs where id = substr(p_alvo, 3)::uuid and campanha_id = p_campanha
      and tipo <> 'monstro' and (v_mestre or conhecido);
  end if;
  if b_u is null or b_u = auth.uid() then raise exception 'Escolha outra pessoa para chamar.'; end if;
  insert into public.conversas (campanha_id, a_usuario, b_usuario, a_personagem, a_npc, b_personagem, b_npc, conhecido)
  values (p_campanha, auth.uid(), b_u, a_p, a_n, b_p, b_n, coalesce(p_conhecido, false)) returning id into v_id;
  return v_id;
end $$;

create or replace function public.listar_conversas(p_campanha uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'participo', auth.uid() in (c.a_usuario, c.b_usuario),
    'titulo', case
      when public.eh_mestre(c.campanha_id) or c.conhecido then
        public.nome_identidade(c.a_personagem, c.a_npc) || ' e ' || public.nome_identidade(c.b_personagem, c.b_npc)
      else 'Número desconhecido' end) order by c.criada_em desc), '[]')
  from public.conversas c
  where c.campanha_id = p_campanha and public.pertence_campanha(p_campanha)
    and (public.eh_mestre(p_campanha) or auth.uid() in (c.a_usuario, c.b_usuario));
$$;

create or replace function public.mensagens_conversa(p_conversa uuid)
returns table (id uuid, minha boolean, nome text, imagem text, balde text, texto text, criada_em timestamptz)
language plpgsql stable security definer set search_path = '' as $$
declare c public.conversas; v_mestre boolean; v_lado text;
begin
  select * into c from public.conversas where conversas.id = p_conversa;
  v_mestre := public.eh_mestre(c.campanha_id);
  if c.id is null or not public.pertence_campanha(c.campanha_id) or not (v_mestre or auth.uid() in (c.a_usuario, c.b_usuario)) then
    return;
  end if;
  v_lado := case when auth.uid() = c.a_usuario then 'a' when auth.uid() = c.b_usuario then 'b' end;
  return query
    select m.id, m.lado is not distinct from v_lado,
      case when x.ver then public.nome_identidade(x.p, x.n) else 'Número desconhecido' end,
      case when x.ver then coalesce((select pe.imagem_url from public.personagens pe where pe.id = x.p), (select np.imagem_url from public.npcs np where np.id = x.n)) end,
      case when x.p is not null then 'imagens-personagens' else 'imagens-npcs' end,
      m.texto, m.criada_em
    from public.conversa_mensagens m
    cross join lateral (select case m.lado when 'a' then c.a_personagem else c.b_personagem end as p,
      case m.lado when 'a' then c.a_npc else c.b_npc end as n,
      v_mestre or c.conhecido or m.lado is not distinct from v_lado as ver) x
    where m.conversa_id = p_conversa order by m.criada_em;
end $$;

create or replace function public.enviar_mensagem_conversa(p_conversa uuid, p_texto text)
returns void language plpgsql security definer set search_path = '' as $$
declare c public.conversas;
begin
  select * into c from public.conversas where id = p_conversa;
  if c.id is null or auth.uid() not in (c.a_usuario, c.b_usuario) or not public.pertence_campanha(c.campanha_id)
     or not public.campanha_ativa(c.campanha_id) then
    raise exception 'Você não participa desta conversa.';
  end if;
  insert into public.conversa_mensagens (conversa_id, lado, texto)
  values (p_conversa, case when auth.uid() = c.a_usuario then 'a' else 'b' end, btrim(p_texto));
end $$;

create or replace function public.finalizar_conversa(p_conversa uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.conversas c where c.id = p_conversa and public.pertence_campanha(c.campanha_id)
    and (auth.uid() in (c.a_usuario, c.b_usuario) or public.eh_mestre(c.campanha_id));
  if not found then raise exception 'Conversa não encontrada.'; end if;
end $$;

create or replace function public.solicitar_teste(p_conversa uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare c public.conversas; v_a boolean; a_p uuid; a_n uuid; v_meu text; v_alvo text;
begin
  select * into c from public.conversas where id = p_conversa;
  if c.id is null or auth.uid() not in (c.a_usuario, c.b_usuario) or not public.pertence_campanha(c.campanha_id) then
    raise exception 'Você não participa desta conversa.';
  end if;
  if exists (select 1 from public.chat_testes where conversa_id = p_conversa and solicitante_id = auth.uid() and status <> 'recusado') then
    raise exception 'Você já solicitou este teste nesta conversa.';
  end if;
  v_a := auth.uid() = c.a_usuario;
  a_p := case when v_a then c.b_personagem else c.a_personagem end;
  a_n := case when v_a then c.b_npc else c.a_npc end;
  v_meu := public.nome_identidade(case when v_a then c.a_personagem else c.b_personagem end, case when v_a then c.a_npc else c.b_npc end);
  v_alvo := public.nome_identidade(a_p, a_n);
  insert into public.chat_testes (campanha_id, conversa_id, solicitante_id, solicitante_nome, alvo_personagem, alvo_npc, alvo_nome, alvo_rotulo)
  values (c.campanha_id, c.id, auth.uid(), v_meu, a_p, a_n, v_alvo, case when c.conhecido then v_alvo else 'Número desconhecido' end);
end $$;

create or replace function public.listar_testes()
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'conversa', t.conversa_id, 'campanha', k.nome, 'status', t.status,
    'mestre', k.mestre_id = auth.uid(),
    'de', case when k.mestre_id = auth.uid() then t.solicitante_nome end,
    'alvo', case when k.mestre_id = auth.uid() then t.alvo_nome else t.alvo_rotulo end,
    'info', case when t.solicitante_id = auth.uid() and t.status = 'aceito' then t.info end) order by t.criado_em desc), '[]')
  from public.chat_testes t join public.campanhas k on k.id = t.campanha_id
  where public.pertence_campanha(t.campanha_id)
    and (t.solicitante_id = auth.uid() or (k.mestre_id = auth.uid() and t.status = 'pendente'));
$$;

create or replace function public.responder_teste(p_id uuid, p_aceitar boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.chat_testes t set status = case when p_aceitar then 'aceito' else 'recusado' end,
    info = case when p_aceitar then coalesce(nullif(coalesce(
      (select texto from public.personagem_confidencial where personagem_id = t.alvo_personagem),
      (select texto from public.npc_confidencial where npc_id = t.alvo_npc)), ''), 'Nada foi encontrado.') end
  where t.id = p_id and t.status = 'pendente' and public.eh_mestre(t.campanha_id);
  if not found then raise exception 'Solicitação não encontrada ou já respondida.'; end if;
end $$;

create or replace function public.pode_ver_imagem_conversa(p_caminho text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.npcs n join public.conversas c
      on (c.a_npc = n.id and c.b_usuario = auth.uid()) or (c.b_npc = n.id and c.a_usuario = auth.uid())
    where n.imagem_url = p_caminho and c.conhecido);
$$;
drop policy if exists npcimg_select_conversa on storage.objects;
create policy npcimg_select_conversa on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs' and public.pode_ver_imagem_conversa(name));

revoke all on function public.nome_identidade(uuid,uuid), public.tg_chat_sem_monstro() from public, anon, authenticated;
revoke all on function public.criar_conversa(uuid,text,text,boolean), public.listar_conversas(uuid), public.mensagens_conversa(uuid),
  public.enviar_mensagem_conversa(uuid,text), public.finalizar_conversa(uuid), public.solicitar_teste(uuid),
  public.listar_testes(), public.responder_teste(uuid,boolean), public.pode_ver_imagem_conversa(text) from public, anon;
grant execute on function public.criar_conversa(uuid,text,text,boolean), public.listar_conversas(uuid), public.mensagens_conversa(uuid),
  public.enviar_mensagem_conversa(uuid,text), public.finalizar_conversa(uuid), public.solicitar_teste(uuid),
  public.listar_testes(), public.responder_teste(uuid,boolean), public.pode_ver_imagem_conversa(text) to authenticated;

-- Cartinhas: novo tipo "Ideias de sessão"
alter table public.cartinhas drop constraint if exists cartinhas_tipo_check;
alter table public.cartinhas add constraint cartinhas_tipo_check check (tipo in ('homebrew', 'habilidade_nova', 'uso_habilidade', 'item_equipamento',
                                      'acao_entre_sessoes', 'alteracao_personagem', 'sugestao', 'duvida_regra', 'outro', 'ideia_sessao'));
create or replace function public.enviar_cartinha(p_campanha_id uuid, p_tipo text, p_assunto text, p_texto text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_c public.campanhas; v_id uuid;
        v_assunto text := btrim(coalesce(p_assunto, '')); v_texto text := btrim(coalesce(p_texto, ''));
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_c from public.campanhas where id = p_campanha_id;
  if not found or not public.pertence_campanha(p_campanha_id) then
    raise exception 'Campanha não encontrada.' using errcode = '42501';
  end if;
  if v_c.mestre_id = v_uid then
    raise exception 'O mestre não envia cartinhas para a própria campanha: ele as recebe e responde.';
  end if;
  if v_c.status <> 'ativa' then raise exception 'Campanha arquivada.'; end if;
  if p_tipo is null or p_tipo not in ('homebrew', 'habilidade_nova', 'uso_habilidade', 'item_equipamento',
                                      'acao_entre_sessoes', 'alteracao_personagem', 'sugestao', 'duvida_regra', 'outro', 'ideia_sessao') then
    raise exception 'Escolha o tipo da cartinha.';
  end if;
  if v_assunto = '' then raise exception 'Informe o assunto da cartinha.'; end if;
  if char_length(v_assunto) > 120 then raise exception 'O assunto pode ter no máximo 120 caracteres.'; end if;
  if v_texto = '' then raise exception 'Escreva o conteúdo da cartinha.'; end if;
  if char_length(v_texto) > 4000 then raise exception 'A cartinha pode ter no máximo 4000 caracteres.'; end if;
  insert into public.cartinhas (campanha_id, remetente_id, tipo, assunto, texto)
  values (p_campanha_id, v_uid, p_tipo, v_assunto, v_texto) returning id into v_id;
  return v_id;
end $$;
