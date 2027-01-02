-- =====================================================================
--  MIGRAÇÃO v9 — execute UMA vez no SQL Editor do Supabase (segura de repetir).
--  Efeito:
--   - perfil: colunas descricao (até 40) e pronomes (até 30);
--   - histórico de sessões: pode ser apagado pelo mestre e ser público/privado (padrão: público);
--   - mestre apaga mensagens do chat;
--   - CARTINHAS: envios do jogador ao mestre, com 4 respostas; encerrada = apagada.
-- =====================================================================
begin;

alter table public.perfis add column if not exists descricao text check (descricao is null or char_length(descricao) <= 40);
alter table public.perfis add column if not exists pronomes text check (pronomes is null or char_length(pronomes) <= 30);
grant update (descricao, pronomes) on public.perfis to authenticated;

alter table public.campanhas add column if not exists historico_publico boolean not null default true;
grant select (historico_publico) on public.campanhas to authenticated;
grant update (historico_publico) on public.campanhas to authenticated;

-- cartinhas (tabelas)
create table if not exists public.cartinhas (
  id             uuid primary key default gen_random_uuid(),
  campanha_id    uuid not null references public.campanhas (id) on delete cascade,
  remetente_id   uuid not null references public.perfis (id) on delete cascade,   -- o jogador que enviou
  tipo           text not null check (tipo in ('homebrew', 'habilidade_nova', 'uso_habilidade', 'item_equipamento',
                                               'acao_entre_sessoes', 'alteracao_personagem', 'sugestao', 'duvida_regra', 'outro')),
  assunto        text not null check (char_length(btrim(assunto)) between 1 and 120),
  texto          text not null check (char_length(btrim(texto)) between 1 and 4000),
  status         text not null default 'enviada' check (status in ('enviada', 'em_discussao', 'respondida')),
  decisao        text check (decisao in ('aceita', 'aceita_com_ressalvas', 'nao_aceita')),
  resposta       text check (resposta is null or char_length(btrim(resposta)) between 1 and 4000),
  respondida_em  timestamptz,
  criada_em      timestamptz not null default now(),
  atualizada_em  timestamptz not null default now(),
  constraint cartinhas_decisao_coerente check ((status = 'respondida') = (decisao is not null))
);
create index if not exists cartinhas_campanha_idx on public.cartinhas (campanha_id, atualizada_em desc);
create index if not exists cartinhas_remetente_idx on public.cartinhas (remetente_id);
drop trigger if exists cartinhas_atualizada on public.cartinhas;
create trigger cartinhas_atualizada before update on public.cartinhas
  for each row execute function public.definir_atualizado_em('atualizada_em');

-- mensagens da DISCUSSÃO (opção 4 do mestre): mestre e jogador respondem até um deles encerrar
create table if not exists public.cartinha_mensagens (
  id           uuid primary key default gen_random_uuid(),
  cartinha_id  uuid not null references public.cartinhas (id) on delete cascade,
  autor_id     uuid references public.perfis (id) on delete set null,
  papel        text not null check (papel in ('mestre', 'jogador')),
  texto        text not null check (char_length(btrim(texto)) between 1 and 2000),
  criada_em    timestamptz not null default now()
);
create index if not exists cartinha_mensagens_idx on public.cartinha_mensagens (cartinha_id, criada_em);

-- O histórico de sessões está visível para quem está lendo? (mestre sempre; jogadores só se for público)
create or replace function public.historico_visivel(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.campanhas c
                 where c.id = p_campanha and (c.historico_publico or c.mestre_id = auth.uid()));
$$;

-- Apaga uma sessão do HISTÓRICO (concluída ou cancelada). Missões ligadas só a ela
-- voltam a ser "não correlacionadas"; as presenças da sessão também são apagadas.
create or replace function public.excluir_sessao(p_sessao_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_s public.sessoes;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_s from public.sessoes where id = p_sessao_id for update;
  if not found then raise exception 'Sessão não encontrada.'; end if;
  if not public.eh_mestre(v_s.campanha_id) then
    raise exception 'Somente o mestre pode apagar sessões do histórico.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_s.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if v_s.status = 'agendada' then
    raise exception 'Só é possível apagar sessões que já estão no histórico (concluídas ou canceladas).';
  end if;
  delete from public.sessoes where id = p_sessao_id;
end $$;

-- O mestre apaga qualquer mensagem do chat (de jogadores ou dele), em qualquer modo.
create or replace function public.excluir_mensagem_chat(p_mensagem_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_cid uuid;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select campanha_id into v_cid from public.chat_mensagens where id = p_mensagem_id;
  if not found then raise exception 'Mensagem não encontrada.'; end if;
  if not public.eh_mestre(v_cid) then
    raise exception 'Somente o mestre pode apagar mensagens do chat.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_cid) then raise exception 'Campanha arquivada: o chat é somente para consulta.'; end if;
  delete from public.chat_mensagens where id = p_mensagem_id;
end $$;

-- ---------------------------------------------------------------------
-- Cartinhas: o jogador envia ao mestre; o mestre responde de 4 formas; encerrar = apagar
-- ---------------------------------------------------------------------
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
                                      'acao_entre_sessoes', 'alteracao_personagem', 'sugestao', 'duvida_regra', 'outro') then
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

-- p_decisao: 'aceita' | 'aceita_com_ressalvas' (texto obrigatório: a versão do mestre) |
--            'nao_aceita' (sem retorno) | 'discussao' (texto obrigatório: abre a conversa)
create or replace function public.responder_cartinha(p_cartinha_id uuid, p_decisao text, p_texto text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_k public.cartinhas; v_texto text := nullif(btrim(coalesce(p_texto, '')), '');
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_k from public.cartinhas where id = p_cartinha_id for update;
  if not found or not public.eh_mestre(v_k.campanha_id) then
    raise exception 'Cartinha não encontrada.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_k.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if v_k.status <> 'enviada' then raise exception 'Esta cartinha já foi respondida.'; end if;
  if v_texto is not null and char_length(v_texto) > 4000 then raise exception 'A resposta pode ter no máximo 4000 caracteres.'; end if;

  if p_decisao = 'discussao' then
    if v_texto is null then raise exception 'Escreva a primeira mensagem da discussão.'; end if;
    if char_length(v_texto) > 2000 then raise exception 'A mensagem pode ter no máximo 2000 caracteres.'; end if;
    update public.cartinhas set status = 'em_discussao' where id = p_cartinha_id;
    insert into public.cartinha_mensagens (cartinha_id, autor_id, papel, texto) values (p_cartinha_id, v_uid, 'mestre', v_texto);
  elsif p_decisao in ('aceita', 'aceita_com_ressalvas', 'nao_aceita') then
    if p_decisao = 'aceita_com_ressalvas' and v_texto is null then
      raise exception 'Descreva a sua versão (as ressalvas) para o jogador.';
    end if;
    update public.cartinhas set status = 'respondida', decisao = p_decisao, resposta = v_texto, respondida_em = now()
    where id = p_cartinha_id;
  else
    raise exception 'Resposta inválida.';
  end if;
end $$;

-- Mensagem dentro da discussão (mestre ou o jogador que enviou).
create or replace function public.comentar_cartinha(p_cartinha_id uuid, p_texto text)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_k public.cartinhas; v_texto text := btrim(coalesce(p_texto, '')); v_mestre boolean;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_k from public.cartinhas where id = p_cartinha_id for update;
  if not found then raise exception 'Cartinha não encontrada.' using errcode = '42501'; end if;
  v_mestre := public.eh_mestre(v_k.campanha_id);
  if not (v_mestre or (v_k.remetente_id = v_uid and public.pertence_campanha(v_k.campanha_id))) then
    raise exception 'Cartinha não encontrada.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_k.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if v_k.status <> 'em_discussao' then raise exception 'A discussão não está aberta nesta cartinha.'; end if;
  if v_texto = '' then raise exception 'Escreva uma mensagem.'; end if;
  if char_length(v_texto) > 2000 then raise exception 'A mensagem pode ter no máximo 2000 caracteres.'; end if;
  insert into public.cartinha_mensagens (cartinha_id, autor_id, papel, texto)
  values (p_cartinha_id, v_uid, case when v_mestre then 'mestre' else 'jogador' end, v_texto);
  update public.cartinhas set atualizada_em = now() where id = p_cartinha_id;
end $$;

-- QUALQUER um dos dois (mestre ou jogador que enviou) encerra; cartinha encerrada é APAGADA.
create or replace function public.encerrar_cartinha(p_cartinha_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_k public.cartinhas;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_k from public.cartinhas where id = p_cartinha_id for update;
  if not found or not (public.eh_mestre(v_k.campanha_id)
                       or (v_k.remetente_id = v_uid and public.pertence_campanha(v_k.campanha_id))) then
    raise exception 'Cartinha não encontrada.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_k.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  delete from public.cartinhas where id = p_cartinha_id;  -- as mensagens da discussão saem em cascata
end $$;

create or replace function public.listar_missoes(p_campanha_id uuid)
returns table (id uuid, campanha_id uuid, titulo text, descricao text, estado text,
               visibilidade text, sessao_ids uuid[], bloqueada boolean, criada_em timestamptz)
language sql stable security definer set search_path = '' as $$
  with ctx as (
    select (public.eh_mestre(p_campanha_id) or c.historico_publico) as ve_historico
    from public.campanhas c where c.id = p_campanha_id
  )
  select m.id, m.campanha_id,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.titulo end,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.descricao end,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel' then m.estado end,
         m.visibilidade,
         case when public.eh_mestre(m.campanha_id) or m.visibilidade = 'disponivel'
              then array (select ms.sessao_id from public.missoes_sessoes ms
                          join public.sessoes s on s.id = ms.sessao_id
                          where ms.missao_id = m.id and (ctx.ve_historico or s.status = 'agendada')
                          order by ms.vinculada_em)
              else '{}'::uuid[] end,
         (m.visibilidade = 'bloqueada' and not public.eh_mestre(m.campanha_id)),
         m.criada_em
  from public.missoes m, ctx
  where m.campanha_id = p_campanha_id
    and public.pertence_campanha(p_campanha_id)
    and (public.eh_mestre(p_campanha_id) or m.visibilidade in ('disponivel', 'bloqueada'))
    -- histórico privado: missões ligadas só a sessões do histórico ficam escondidas dos jogadores
    and (ctx.ve_historico
         or not exists (select 1 from public.missoes_sessoes ms where ms.missao_id = m.id)
         or exists (select 1 from public.missoes_sessoes ms join public.sessoes s on s.id = ms.sessao_id
                    where ms.missao_id = m.id and s.status = 'agendada'))
  order by m.criada_em;
$$;

-- funções existentes que agora também apagam cartinhas de quem sai / é removido / vira mestre
create or replace function public.sair_da_campanha(p_campanha_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_c public.campanhas; v_nome text;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_c from public.campanhas where id = p_campanha_id;
  if not found then raise exception 'Campanha não encontrada.'; end if;
  if v_c.mestre_id = v_uid then
    raise exception 'O mestre precisa transferir a função de mestre antes de sair da campanha.';
  end if;
  if not exists (select 1 from public.participacoes where campanha_id = p_campanha_id and usuario_id = v_uid) then
    raise exception 'Você não participa desta campanha.';
  end if;

  -- personagens voltam à biblioteca (continuam existindo, só perdem o vínculo)
  delete from public.personagens_campanhas where campanha_id = p_campanha_id and proprietario_id = v_uid;
  delete from public.cartinhas where campanha_id = p_campanha_id and remetente_id = v_uid;
  delete from public.participacoes where campanha_id = p_campanha_id and usuario_id = v_uid;  -- presenças saem em cascata

  select nome_exibicao into v_nome from public.perfis where id = v_uid;
  insert into public.avisos (campanha_id, autor_id, tipo, mensagem)
  values (p_campanha_id, v_uid, 'saida_jogador', v_nome || ' saiu da campanha.');
  insert into public.atividades (campanha_id, usuario_alvo_id, tipo, descricao)
  values (p_campanha_id, v_uid, 'saida_jogador', v_nome || ' saiu da campanha.');
end $$;

create or replace function public.remover_jogador(p_campanha_id uuid, p_usuario_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_nome text;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode remover jogadores.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(p_campanha_id) then
    raise exception 'Campanha arquivada: restaure-a para alterar participantes.';
  end if;
  if not exists (select 1 from public.participacoes where campanha_id = p_campanha_id and usuario_id = p_usuario_id) then
    raise exception 'Este usuário não é jogador desta campanha.';
  end if;

  delete from public.personagens_campanhas where campanha_id = p_campanha_id and proprietario_id = p_usuario_id;
  delete from public.cartinhas where campanha_id = p_campanha_id and remetente_id = p_usuario_id;
  delete from public.participacoes where campanha_id = p_campanha_id and usuario_id = p_usuario_id;

  select nome_exibicao into v_nome from public.perfis where id = p_usuario_id;
  insert into public.avisos (campanha_id, autor_id, tipo, mensagem)
  values (p_campanha_id, v_uid, 'remocao_jogador', v_nome || ' foi removido(a) da campanha pelo mestre.');
  insert into public.atividades (campanha_id, usuario_alvo_id, tipo, descricao)
  values (p_campanha_id, p_usuario_id, 'remocao_jogador', v_nome || ' foi removido(a) da campanha.');
end $$;

create or replace function public.transferir_mestre(p_campanha_id uuid, p_novo_mestre_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_c public.campanhas;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_c from public.campanhas where id = p_campanha_id for update;
  if not found then raise exception 'Campanha não encontrada.'; end if;
  if v_c.mestre_id <> v_uid then
    raise exception 'Somente o mestre atual pode transferir a função.' using errcode = '42501';
  end if;
  if v_c.status <> 'ativa' then raise exception 'Campanha arquivada: restaure-a antes de transferir o mestre.'; end if;
  if not exists (select 1 from public.participacoes where campanha_id = p_campanha_id and usuario_id = p_novo_mestre_id) then
    raise exception 'O novo mestre precisa ser jogador desta campanha.';
  end if;

  delete from public.cartinhas where campanha_id = p_campanha_id and remetente_id = p_novo_mestre_id;  -- cartinhas dele como jogador
  -- 1) novo mestre deixa de ser "jogador" (as presenças dele saem em cascata)
  delete from public.participacoes where campanha_id = p_campanha_id and usuario_id = p_novo_mestre_id;
  -- 2) troca o mestre (informações privadas ficam na campanha — decisão 5)
  update public.campanhas set mestre_id = p_novo_mestre_id where id = p_campanha_id;
  -- 3) antigo mestre vira jogador, com presença pendente nas sessões agendadas
  insert into public.participacoes (campanha_id, usuario_id) values (p_campanha_id, v_uid);
  insert into public.presencas (sessao_id, campanha_id, usuario_id)
  select s.id, s.campanha_id, v_uid from public.sessoes s
  where s.campanha_id = p_campanha_id and s.status = 'agendada';
  -- os vínculos de personagens de ambos continuam válidos (mestre ou jogador)
end $$;

-- políticas
drop policy if exists sessoes_select on public.sessoes;
create policy sessoes_select on public.sessoes for select to authenticated
  using (public.pertence_campanha(campanha_id)
         and (status = 'agendada' or public.historico_visivel(campanha_id)));  -- histórico pode ser privado
drop policy if exists ms_select on public.missoes_sessoes;
create policy ms_select on public.missoes_sessoes for select to authenticated
  using (public.pertence_campanha(campanha_id)
         and exists (select 1 from public.missoes m where m.id = missoes_sessoes.missao_id)
         and exists (select 1 from public.sessoes s where s.id = missoes_sessoes.sessao_id));
alter table public.cartinhas enable row level security;
alter table public.cartinha_mensagens enable row level security;
-- Só o mestre da campanha e o jogador que enviou veem a cartinha (os outros jogadores, nunca).
-- Escrita só pelas funções.
drop policy if exists cartinhas_select on public.cartinhas;
create policy cartinhas_select on public.cartinhas for select to authenticated
  using (public.eh_mestre(campanha_id)
         or (remetente_id = (select auth.uid()) and public.pertence_campanha(campanha_id)));
drop policy if exists cartinha_mensagens_select on public.cartinha_mensagens;
create policy cartinha_mensagens_select on public.cartinha_mensagens for select to authenticated
  using (exists (select 1 from public.cartinhas c where c.id = cartinha_mensagens.cartinha_id));

revoke all on table public.cartinhas, public.cartinha_mensagens from anon, authenticated;
grant select on public.cartinhas, public.cartinha_mensagens to authenticated;

revoke all on function public.historico_visivel(uuid), public.excluir_sessao(uuid), public.excluir_mensagem_chat(uuid),
  public.enviar_cartinha(uuid, text, text, text), public.responder_cartinha(uuid, text, text),
  public.comentar_cartinha(uuid, text), public.encerrar_cartinha(uuid) from public, anon, authenticated;
grant execute on function public.historico_visivel(uuid), public.excluir_sessao(uuid), public.excluir_mensagem_chat(uuid),
  public.enviar_cartinha(uuid, text, text, text), public.responder_cartinha(uuid, text, text),
  public.comentar_cartinha(uuid, text), public.encerrar_cartinha(uuid) to authenticated;

commit;
