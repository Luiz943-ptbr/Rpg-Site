-- =====================================================================
--  ⚠️  ATENÇÃO — ESTE SCRIPT APAGA TODOS OS DADOS DO SITE  ⚠️
--  Apaga: campanhas, integrantes, personagens, sessões, missões, avisos, NPCs, chat,
--         informações privadas, atividades e perfis.
--  NÃO apaga: as contas de login (Authentication → Users) nem os arquivos de imagem
--             já enviados (ficam órfãos; apague-os em Storage se quiser).
--  Este arquivo limpa E recria tudo de uma vez (limpeza + SCHEMA_SUPABASE_SITE_RPG.sql).
--  As tabelas são recriadas pelo SCHEMA, e os perfis das contas
--  existentes são refeitos automaticamente.
--
--  PARA EXECUTAR: troque 'NAO' por 'SIM' na linha marcada abaixo.
--  Tudo roda em UMA transação: se algo falhar, NADA é alterado.
-- =====================================================================
begin;

do $$
declare
  confirmacao constant text := 'NAO';   -- <<<<<< troque para 'SIM' para confirmar
begin
  if confirmacao <> 'SIM' then
    raise exception 'NADA FOI APAGADO. Para confirmar, troque ''NAO'' por ''SIM'' na linha "confirmacao" e execute de novo.';
  end if;
end $$;

-- 1) gatilho de cadastro (fica na tabela de contas do Supabase)
drop trigger if exists ao_cadastrar_usuario on auth.users;

-- 2) políticas do Storage criadas por este projeto
drop policy if exists capas_delete on storage.objects;
drop policy if exists capas_insert on storage.objects;
drop policy if exists capas_select on storage.objects;
drop policy if exists capas_update on storage.objects;
drop policy if exists imgpers_delete on storage.objects;
drop policy if exists imgpers_insert on storage.objects;
drop policy if exists imgpers_select on storage.objects;
drop policy if exists imgpers_update on storage.objects;
drop policy if exists npcimg_delete on storage.objects;
drop policy if exists npcimg_insert on storage.objects;
drop policy if exists npcimg_select on storage.objects;
drop policy if exists npcimg_update on storage.objects;

-- 3) tabelas (levam junto índices, gatilhos, políticas de linha e a publicação do chat)
drop table if exists public.homebrews_personagens cascade;
drop table if exists public.homebrews_campanhas cascade;
drop table if exists public.homebrews cascade;
drop table if exists public.cartinha_mensagens cascade;
drop table if exists public.cartinhas cascade;
drop table if exists public.chat_mensagens cascade;
drop table if exists public.npcs cascade;
drop table if exists public.missoes_sessoes cascade;
drop table if exists public.informacoes_privadas cascade;
drop table if exists public.atividades cascade;
drop table if exists public.avisos cascade;
drop table if exists public.missoes cascade;
drop table if exists public.presencas cascade;
drop table if exists public.sessoes cascade;
drop table if exists public.personagens_campanhas cascade;
drop table if exists public.personagens cascade;
drop table if exists public.historico_codigos_convite cascade;
drop table if exists public.participacoes cascade;
drop table if exists public.campanhas cascade;
drop table if exists public.perfis cascade;

-- 4) funções do projeto (só as nossas, pelo nome; outras funções suas não são tocadas)
do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as assinatura
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any (array['arquivar_campanha', 'associar_personagem', 'aviso_apos_inserir', 'campanha_ativa', 'cancelar_sessao', 'chat_ativo', 'comentar_cartinha', 'compartilham_campanha', 'concluir_sessao', 'criar_campanha', 'criar_perfil_ao_cadastrar', 'definir_atualizado_em', 'definir_chat', 'definir_sessoes_da_missao', 'desvincular_personagem', 'eh_jogador', 'eh_mestre', 'eh_mestre_do_personagem', 'encerrar_cartinha', 'entrar_em_campanha', 'enviar_cartinha', 'enviar_mensagem_chat', 'excluir_campanha', 'excluir_mensagem_chat', 'excluir_sessao', 'garantir_perfil', 'garantir_perfil_antes_de_gravar', 'garantir_perfil_de', 'gerar_codigo_convite', 'gerar_novo_codigo', 'historico_visivel', 'listar_missoes', 'missao_apos_disponibilizar', 'obter_codigo_convite', 'participantes_da_campanha', 'personagens_da_campanha', 'pertence_campanha', 'pode_ver_imagem_npc', 'pode_ver_imagem_personagem', 'remover_jogador', 'responder_cartinha', 'restaurar_campanha', 'salvar_homebrew', 'sair_da_campanha', 'sessao_apos_alterar', 'sessao_apos_inserir', 'transferir_mestre', 'uuid_seguro', 'validar_participacao', 'validar_troca_mestre', 'validar_vinculo_missao_sessao', 'validar_vinculo_personagem'])
  loop
    execute format('drop function if exists %s cascade', r.assinatura);
  end loop;
end $$;

-- 5) recria tudo (SCHEMA_SUPABASE_SITE_RPG.sql)
-- =====================================================================
--  SITE RPG — Schema para Supabase (PostgreSQL 15+)
--  Baseado em: MODELAGEM_BANCO_DE_DADOS_SITE_RPG.md
--              ARQUITETURA_FUNCIONAL_E_REGRAS_DE_NEGOCIO.md
--
--  COMO EXECUTAR: Supabase > SQL Editor > cole o script inteiro > Run.
--  Pensado para um projeto NOVO (sem estas tabelas). Não é idempotente.
--
--  DECISÕES JÁ DEFINIDAS PELO RESPONSÁVEL (seção 8 da modelagem):
--   1. Ficha: História, Atributos, Habilidades e Inventário são campos de TEXTO.
--   2. Se o mestre edita uma ficha vinculada, altera a ficha da biblioteca do dono.
--   3. "Excluir" personagem pelo mestre = apenas DESVINCULAR da campanha.
--   4. Campanha arquivada: somente consulta (ninguém grava conteúdo nela).
--   5. Na transferência de mestre, as informações privadas permanecem na
--      campanha e passam a ser do novo mestre.
--   6. Cancelar sessão preserva as presenças já registradas.
--   7. Somente o mestre publica avisos manuais.
--   8. Sessão NÃO tem campo de local/plataforma.
--   9. Histórico de participação: só participantes ativos + avisos/atividades.
--  15. Histórico de sessões: o mestre pode apagar sessões do histórico e escolher se ele é público
--      (padrão) ou privado para os jogadores. Mestre apaga qualquer mensagem do chat.
--  16. Perfil: descrição (até 40) e pronomes (até 30), visíveis a quem divide campanha.
--  17. Cartinhas: jogador -> mestre; 4 respostas (aceita / com ressalvas / não aceita / discussão);
--      encerrada = apagada, por qualquer um dos dois.
--  14. Auxiliares: o mestre liga UM chat por campanha (modo 'personagens' ou 'cris'); todos os
--      integrantes leem tudo; confidencial/pública é só um rótulo de RP; identidade validada no banco.
--  12. NPCs: fichas simples (nome + histórico + imagem pequena), só dentro da campanha,
--      só o mestre as vê/edita/exclui (campanha arquivada = só consulta).
--  13. Contas antigas sem perfil são reparadas pelo próprio banco (garantir_perfil_de).
--  11. Uma missão pode ser ligada a várias sessões; sessão cancelada não aceita
--      ligação (e ao cancelar, as ligações dela são desfeitas); missão ligada a
--      sessão concluída fica no histórico junto da sessão.
--  10. Conta do mestre encerrada => suas campanhas são EXCLUÍDAS (cascata).
--
--  ESCOLHAS TÉCNICAS (não vieram do documento, estão aqui para revisão):
--   a) O vínculo personagem↔campanha valida o dono por TRIGGER (e não por FK
--      composta para participacoes), porque o mestre também pode vincular
--      personagens próprios e ele não existe em participacoes.
--   b) Missão "bloqueada" não revela título nem descrição a jogadores
--      (só a existência). Use a função listar_missoes().
--   c) O dono pode desvincular o próprio personagem sem sair da campanha
--      (função desvincular_personagem), para poder trocar de personagem.
--   d) Sair da campanha é permitido mesmo se ela estiver arquivada.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- =====================================================================
-- 1. FUNÇÕES UTILITÁRIAS
-- =====================================================================

-- Converte texto em uuid sem lançar erro (usado nas políticas do Storage).
create or replace function public.uuid_seguro(p_texto text)
returns uuid language plpgsql immutable set search_path = '' as $$
begin
  return p_texto::uuid;
exception when others then
  return null;
end $$;

-- Atualiza a coluna de "atualizado em" (o nome da coluna vem como argumento).
create or replace function public.definir_atualizado_em()
returns trigger language plpgsql set search_path = '' as $$
begin
  new := jsonb_populate_record(new, jsonb_build_object(tg_argv[0], now()));
  return new;
end $$;

-- Código de convite: 10 caracteres alfanuméricos maiúsculos (limite é 12),
-- sem letras/números ambíguos (0, O, 1, I). Único entre as campanhas.
create or replace function public.gerar_codigo_convite()
returns text language plpgsql volatile set search_path = '' as $$
declare
  alfabeto constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- 32 símbolos
  bytes  bytea;
  codigo text;
  i      int;
begin
  loop
    bytes  := extensions.gen_random_bytes(10);
    codigo := '';
    for i in 0..9 loop
      codigo := codigo || substr(alfabeto, (get_byte(bytes, i) & 31) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.campanhas where codigo_convite = codigo);
  end loop;
  return codigo;
end $$;

-- =====================================================================
-- 2. TABELAS
-- =====================================================================

-- 2.1 perfis -----------------------------------------------------------
create table public.perfis (
  id             uuid primary key references auth.users (id) on delete cascade,
  nome_exibicao  text not null check (char_length(btrim(nome_exibicao)) between 1 and 80),
  avatar_url     text,
  descricao      text check (descricao is null or char_length(descricao) <= 40),   -- perfil: até 40 caracteres
  pronomes       text check (pronomes is null or char_length(pronomes) <= 30),
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);

-- 2.2 campanhas --------------------------------------------------------
-- Decisão 10: mestre_id com ON DELETE CASCADE => encerrar a conta do mestre
-- exclui as campanhas dele (e tudo que depende delas). Personagens dos
-- outros usuários NÃO são apagados.
create table public.campanhas (
  id              uuid primary key default gen_random_uuid(),
  mestre_id       uuid not null references public.perfis (id) on delete cascade,
  nome            text not null check (char_length(btrim(nome)) between 1 and 120),
  sistema_rpg     text not null check (char_length(btrim(sistema_rpg)) between 1 and 100),
  descricao       text not null check (char_length(btrim(descricao)) >= 1),
  capa_url        text,
  codigo_convite  text not null unique default public.gerar_codigo_convite()
                  check (codigo_convite ~ '^[A-Z0-9]{1,12}$'),
  status          text not null default 'ativa' check (status in ('ativa', 'arquivada')),
  chat_modo       text check (chat_modo in ('personagens', 'cris')),   -- null = chat desligado
  historico_publico boolean not null default true,   -- os jogadores veem o histórico de sessões?
  criada_em       timestamptz not null default now(),
  atualizada_em   timestamptz not null default now(),
  arquivada_em    timestamptz,
  constraint campanhas_arquivamento_coerente check (
    (status = 'ativa' and arquivada_em is null) or
    (status = 'arquivada' and arquivada_em is not null)
  )
);
create index campanhas_mestre_idx on public.campanhas (mestre_id);

-- 2.3 participacoes (somente jogadores; o mestre fica em campanhas.mestre_id)
create table public.participacoes (
  id           uuid primary key default gen_random_uuid(),
  campanha_id  uuid not null references public.campanhas (id) on delete cascade,
  usuario_id   uuid not null references public.perfis (id) on delete cascade,
  entrou_em    timestamptz not null default now(),
  constraint participacoes_unica unique (campanha_id, usuario_id)
);
create index participacoes_usuario_idx on public.participacoes (usuario_id);

-- 2.4 historico_codigos_convite (apenas registra a renovação)
create table public.historico_codigos_convite (
  id           uuid primary key default gen_random_uuid(),
  campanha_id  uuid not null references public.campanhas (id) on delete cascade,
  alterado_por uuid references public.perfis (id) on delete set null,
  alterado_em  timestamptz not null default now()
);
create index historico_codigos_campanha_idx on public.historico_codigos_convite (campanha_id);

-- 2.5 personagens (biblioteca pessoal) ---------------------------------
-- Decisão 1: campos de texto simples.
create table public.personagens (
  id              uuid primary key default gen_random_uuid(),
  proprietario_id uuid not null default auth.uid() references public.perfis (id) on delete cascade,
  nome            text not null check (char_length(btrim(nome)) between 1 and 120),
  imagem_url      text,
  historia        text,
  atributos       text,
  habilidades     text,
  inventario      text,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now(),
  constraint personagens_id_dono_unico unique (id, proprietario_id)
);
create index personagens_dono_idx on public.personagens (proprietario_id);

-- 2.6 personagens_campanhas (vínculo atual) ----------------------------
-- personagem_id é PK => um personagem em no máximo UMA campanha por vez.
create table public.personagens_campanhas (
  personagem_id   uuid primary key,
  proprietario_id uuid not null,
  campanha_id     uuid not null references public.campanhas (id) on delete cascade,
  associado_em    timestamptz not null default now(),
  constraint pc_personagem_fk foreign key (personagem_id, proprietario_id)
    references public.personagens (id, proprietario_id) on delete cascade
);
create index pc_campanha_idx on public.personagens_campanhas (campanha_id);

-- 2.7 sessoes ----------------------------------------------------------
-- Decisão 8: sem campo de local/plataforma.
create table public.sessoes (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  titulo        text not null check (char_length(btrim(titulo)) between 1 and 150),
  data_sessao   date not null,
  horario       time not null,
  descricao     text,
  status        text not null default 'agendada' check (status in ('agendada', 'concluida', 'cancelada')),
  criada_em     timestamptz not null default now(),
  atualizada_em timestamptz not null default now(),
  cancelada_em  timestamptz,
  constraint sessoes_id_campanha_unico unique (id, campanha_id),
  constraint sessoes_cancelamento_coerente check ((status = 'cancelada') = (cancelada_em is not null))
);
create index sessoes_campanha_data_idx on public.sessoes (campanha_id, data_sessao);

-- 2.8 presencas --------------------------------------------------------
create table public.presencas (
  id            uuid primary key default gen_random_uuid(),
  sessao_id     uuid not null,
  campanha_id   uuid not null,
  usuario_id    uuid not null,
  estado        text not null default 'pendente' check (estado in ('confirmado', 'ausente', 'pendente')),
  atualizado_em timestamptz not null default now(),
  constraint presencas_unica unique (sessao_id, usuario_id),
  constraint presencas_sessao_fk foreign key (sessao_id, campanha_id)
    references public.sessoes (id, campanha_id) on delete cascade,
  constraint presencas_jogador_fk foreign key (campanha_id, usuario_id)
    references public.participacoes (campanha_id, usuario_id) on delete cascade
);
create index presencas_usuario_idx on public.presencas (usuario_id);

-- 2.9 missoes ----------------------------------------------------------
create table public.missoes (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  titulo        text not null check (char_length(btrim(titulo)) between 1 and 150),
  descricao     text,
  estado        text not null default 'nao_iniciada'
                check (estado in ('nao_iniciada', 'em_andamento', 'concluida', 'cancelada')),
  visibilidade  text not null default 'oculta'
                check (visibilidade in ('disponivel', 'bloqueada', 'oculta')),
  criada_em     timestamptz not null default now(),
  atualizada_em timestamptz not null default now(),
  constraint missoes_id_campanha_unico unique (id, campanha_id)
);
create index missoes_campanha_idx on public.missoes (campanha_id);

-- 2.9b missoes_sessoes — uma missão pode ser ligada a VÁRIAS sessões ------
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

-- 2.10 avisos ----------------------------------------------------------
create table public.avisos (
  id          uuid primary key default gen_random_uuid(),
  campanha_id uuid not null references public.campanhas (id) on delete cascade,
  autor_id    uuid default auth.uid() references public.perfis (id) on delete set null,
  tipo        text not null default 'manual'
              check (tipo in ('manual', 'entrada_jogador', 'saida_jogador', 'remocao_jogador', 'sessao_cancelada')),
  titulo      text,
  mensagem    text not null check (char_length(btrim(mensagem)) >= 1),
  criado_em   timestamptz not null default now()
);
create index avisos_campanha_idx on public.avisos (campanha_id, criado_em desc);

-- 2.11 informacoes_privadas (exclusivo do mestre atual) ----------------
-- Decisão 5: pertencem à CAMPANHA; ao transferir o mestre, o novo mestre as vê.
-- criado_por é só informativo (quem escreveu).
create table public.informacoes_privadas (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  criado_por    uuid default auth.uid() references public.perfis (id) on delete set null,
  tipo          text not null check (tipo in ('anotacao', 'segredo_missao', 'npc_oculto', 'planejamento_futuro')),
  titulo        text not null check (char_length(btrim(titulo)) >= 1),
  conteudo      text not null check (char_length(btrim(conteudo)) >= 1),
  criada_em     timestamptz not null default now(),
  atualizada_em timestamptz not null default now()
);
create index info_privadas_campanha_idx on public.informacoes_privadas (campanha_id);

-- 2.11b npcs (fichas simples de NPC, exclusivas do mestre da campanha) ----
create table public.npcs (
  id            uuid primary key default gen_random_uuid(),
  campanha_id   uuid not null references public.campanhas (id) on delete cascade,
  nome          text not null check (char_length(btrim(nome)) between 1 and 120),
  historico     text,
  imagem_url    text,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index npcs_campanha_idx on public.npcs (campanha_id, criado_em);
create trigger npcs_atualizado before update on public.npcs
  for each row execute function public.definir_atualizado_em('atualizado_em');

-- 2.11c chat_mensagens (função auxiliar: um chat por campanha) ----------
create table public.chat_mensagens (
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
create index chat_mensagens_campanha_idx on public.chat_mensagens (campanha_id, criada_em);

-- 2.11d cartinhas (envios do jogador ao mestre) -------------------------
create table public.cartinhas (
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
create index cartinhas_campanha_idx on public.cartinhas (campanha_id, atualizada_em desc);
create index cartinhas_remetente_idx on public.cartinhas (remetente_id);
create trigger cartinhas_atualizada before update on public.cartinhas
  for each row execute function public.definir_atualizado_em('atualizada_em');

-- mensagens da DISCUSSÃO (opção 4 do mestre): mestre e jogador respondem até um deles encerrar
create table public.cartinha_mensagens (
  id           uuid primary key default gen_random_uuid(),
  cartinha_id  uuid not null references public.cartinhas (id) on delete cascade,
  autor_id     uuid references public.perfis (id) on delete set null,
  papel        text not null check (papel in ('mestre', 'jogador')),
  texto        text not null check (char_length(btrim(texto)) between 1 and 2000),
  criada_em    timestamptz not null default now()
);
create index cartinha_mensagens_idx on public.cartinha_mensagens (cartinha_id, criada_em);

-- 2.12 atividades ------------------------------------------------------
create table public.atividades (
  id               uuid primary key default gen_random_uuid(),
  campanha_id      uuid not null references public.campanhas (id) on delete cascade,
  usuario_alvo_id  uuid references public.perfis (id) on delete set null,
  tipo             text not null check (tipo in (
                     'entrada_jogador', 'saida_jogador', 'remocao_jogador',
                     'missao_disponibilizada', 'sessao_agendada', 'sessao_alterada',
                     'sessao_cancelada', 'aviso_publicado')),
  descricao        text not null,
  criado_em        timestamptz not null default now()
);
create index atividades_campanha_idx on public.atividades (campanha_id, criado_em desc);

-- =====================================================================
-- 3. FUNÇÕES AUXILIARES DE PERMISSÃO (usadas pelas políticas RLS)
--    SECURITY DEFINER para consultar sem recursão de RLS.
-- =====================================================================
create or replace function public.eh_mestre(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.campanhas c where c.id = p_campanha and c.mestre_id = auth.uid());
$$;

create or replace function public.eh_jogador(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.participacoes p where p.campanha_id = p_campanha and p.usuario_id = auth.uid());
$$;

create or replace function public.pertence_campanha(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select public.eh_mestre(p_campanha) or public.eh_jogador(p_campanha);
$$;

create or replace function public.campanha_ativa(p_campanha uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.campanhas c where c.id = p_campanha and c.status = 'ativa');
$$;

-- Duas pessoas compartilham ao menos uma campanha? (para ver nome/avatar)
create or replace function public.compartilham_campanha(p_a uuid, p_b uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.campanhas c
    where (c.mestre_id = p_a and exists (select 1 from public.participacoes p where p.campanha_id = c.id and p.usuario_id = p_b))
       or (c.mestre_id = p_b and exists (select 1 from public.participacoes p where p.campanha_id = c.id and p.usuario_id = p_a))
  ) or exists (
    select 1 from public.participacoes p1
    join public.participacoes p2 on p2.campanha_id = p1.campanha_id
    where p1.usuario_id = p_a and p2.usuario_id = p_b
  );
$$;

-- O usuário logado é mestre da campanha à qual o personagem está vinculado?
-- p_exigir_ativa = true => só conta se a campanha estiver ativa (edição).
create or replace function public.eh_mestre_do_personagem(p_personagem uuid, p_exigir_ativa boolean default false)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.personagens_campanhas pc
    join public.campanhas c on c.id = pc.campanha_id
    where pc.personagem_id = p_personagem
      and c.mestre_id = auth.uid()
      and (not p_exigir_ativa or c.status = 'ativa')
  );
$$;

-- Quem convive na campanha do personagem pode ver a imagem (perfil simples).
create or replace function public.pode_ver_imagem_personagem(p_personagem uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.personagens_campanhas pc
    where pc.personagem_id = p_personagem and public.pertence_campanha(pc.campanha_id)
  );
$$;

-- =====================================================================
-- 4. TRIGGERS DE INTEGRIDADE E AUTOMAÇÃO
-- =====================================================================

-- 4.1 "atualizado em"
create trigger perfis_atualizado before update on public.perfis
  for each row execute function public.definir_atualizado_em('atualizado_em');
create trigger campanhas_atualizada before update on public.campanhas
  for each row execute function public.definir_atualizado_em('atualizada_em');
create trigger personagens_atualizado before update on public.personagens
  for each row execute function public.definir_atualizado_em('atualizado_em');
create trigger sessoes_atualizada before update on public.sessoes
  for each row execute function public.definir_atualizado_em('atualizada_em');
create trigger presencas_atualizado before update on public.presencas
  for each row execute function public.definir_atualizado_em('atualizado_em');
create trigger missoes_atualizada before update on public.missoes
  for each row execute function public.definir_atualizado_em('atualizada_em');
create trigger info_privadas_atualizada before update on public.informacoes_privadas
  for each row execute function public.definir_atualizado_em('atualizada_em');

-- 4.2 Cria o perfil automaticamente quando alguém se cadastra no Supabase Auth.
-- No cadastro, envie options.data.nome_exibicao para definir o nome.
create or replace function public.criar_perfil_ao_cadastrar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.perfis (id, nome_exibicao)
  values (
    new.id,
    left(coalesce(
      nullif(btrim(new.raw_user_meta_data ->> 'nome_exibicao'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Jogador'), 80)
  );
  return new;
end $$;

create trigger ao_cadastrar_usuario after insert on auth.users
  for each row execute function public.criar_perfil_ao_cadastrar();

-- 4.2b Auto-reparo de perfis (contas criadas antes do gatilho de cadastro)
-- Cria o perfil de TODAS as contas que já existem e ainda não têm.
insert into public.perfis (id, nome_exibicao)
select u.id,
       left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                     nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
from auth.users u
on conflict (id) do nothing;

-- Garante que existe perfil para o usuário informado (dados vêm de auth.users).
create or replace function public.garantir_perfil_de(p_usuario uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_usuario is null then return; end if;
  insert into public.perfis (id, nome_exibicao)
  select u.id,
         left(coalesce(nullif(btrim(u.raw_user_meta_data ->> 'nome_exibicao'), ''),
                       nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'Jogador'), 80)
  from auth.users u where u.id = p_usuario
  on conflict (id) do nothing;
end $$;

-- Chamada pelo site no login (reparo explícito da conta atual).
create or replace function public.garantir_perfil()
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.garantir_perfil_de(auth.uid());
end $$;

-- Rede de segurança no banco: antes de gravar qualquer linha que aponte para um usuário,
-- o perfil dele é criado se faltar. Assim contas antigas (criadas antes do gatilho de
-- cadastro) nunca mais esbarram em "conta não encontrada", mesmo sem passar pelo site.
create or replace function public.garantir_perfil_antes_de_gravar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.garantir_perfil_de((to_jsonb(new) ->> tg_argv[0])::uuid);
  return new;
end $$;

create trigger a0_garantir_perfil before insert on public.campanhas
  for each row execute function public.garantir_perfil_antes_de_gravar('mestre_id');
create trigger a0_garantir_perfil before insert on public.participacoes
  for each row execute function public.garantir_perfil_antes_de_gravar('usuario_id');
create trigger a0_garantir_perfil before insert on public.personagens
  for each row execute function public.garantir_perfil_antes_de_gravar('proprietario_id');
create trigger a0_garantir_perfil before insert on public.avisos
  for each row execute function public.garantir_perfil_antes_de_gravar('autor_id');
create trigger a0_garantir_perfil before insert on public.informacoes_privadas
  for each row execute function public.garantir_perfil_antes_de_gravar('criado_por');
create trigger a0_garantir_perfil before insert on public.historico_codigos_convite
  for each row execute function public.garantir_perfil_antes_de_gravar('alterado_por');
create trigger a0_garantir_perfil before insert on public.atividades
  for each row execute function public.garantir_perfil_antes_de_gravar('usuario_alvo_id');

-- 4.3 O mestre atual nunca aparece como jogador da própria campanha.
create or replace function public.validar_participacao()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.campanhas c where c.id = new.campanha_id and c.mestre_id = new.usuario_id) then
    raise exception 'O mestre da campanha não pode ser registrado também como jogador.';
  end if;
  return new;
end $$;
create trigger participacoes_validar before insert on public.participacoes
  for each row execute function public.validar_participacao();

create or replace function public.validar_troca_mestre()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.participacoes p where p.campanha_id = new.id and p.usuario_id = new.mestre_id) then
    raise exception 'O novo mestre ainda consta como jogador; remova a participação antes de trocar o mestre.';
  end if;
  return new;
end $$;
create trigger campanhas_validar_mestre before update of mestre_id on public.campanhas
  for each row when (old.mestre_id is distinct from new.mestre_id)
  execute function public.validar_troca_mestre();

-- 4.4 Só vincula personagem de quem é mestre ou jogador da campanha ativa.
create or replace function public.validar_vinculo_personagem()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_c public.campanhas;
begin
  select * into v_c from public.campanhas where id = new.campanha_id;
  if v_c.status <> 'ativa' then
    raise exception 'Campanha arquivada: não é possível vincular personagens.';
  end if;
  if v_c.mestre_id <> new.proprietario_id and not exists (
       select 1 from public.participacoes p
       where p.campanha_id = new.campanha_id and p.usuario_id = new.proprietario_id) then
    raise exception 'O dono do personagem não participa desta campanha.';
  end if;
  return new;
end $$;
create trigger pc_validar before insert on public.personagens_campanhas
  for each row execute function public.validar_vinculo_personagem();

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

-- 4.5 Sessões: presenças pendentes para os jogadores + atividades.
create or replace function public.sessao_apos_inserir()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.presencas (sessao_id, campanha_id, usuario_id)
  select new.id, new.campanha_id, p.usuario_id
  from public.participacoes p where p.campanha_id = new.campanha_id;

  insert into public.atividades (campanha_id, tipo, descricao)
  values (new.campanha_id, 'sessao_agendada',
          'Sessão agendada: ' || new.titulo || ' (' || to_char(new.data_sessao, 'DD/MM/YYYY') || ').');
  return new;
end $$;
create trigger sessoes_apos_inserir after insert on public.sessoes
  for each row execute function public.sessao_apos_inserir();

create or replace function public.sessao_apos_alterar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.atividades (campanha_id, tipo, descricao)
  values (new.campanha_id, 'sessao_alterada', 'Sessão alterada: ' || new.titulo || '.');
  return new;
end $$;
create trigger sessoes_apos_alterar after update of titulo, data_sessao, horario, descricao on public.sessoes
  for each row when (old.status = new.status and
                     (old.titulo, old.data_sessao, old.horario, old.descricao)
                     is distinct from (new.titulo, new.data_sessao, new.horario, new.descricao))
  execute function public.sessao_apos_alterar();

-- 4.6 Missão disponibilizada => atividade.
create or replace function public.missao_apos_disponibilizar()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.visibilidade = 'disponivel' and (tg_op = 'INSERT' or old.visibilidade <> 'disponivel') then
    insert into public.atividades (campanha_id, tipo, descricao)
    values (new.campanha_id, 'missao_disponibilizada', 'Nova missão disponível: ' || new.titulo || '.');
  end if;
  return new;
end $$;
create trigger missoes_apos_gravar after insert or update of visibilidade on public.missoes
  for each row execute function public.missao_apos_disponibilizar();

-- 4.7 Aviso manual publicado => atividade.
create or replace function public.aviso_apos_inserir()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.tipo = 'manual' then
    insert into public.atividades (campanha_id, tipo, descricao)
    values (new.campanha_id, 'aviso_publicado', 'Novo aviso publicado' || coalesce(': ' || new.titulo, '') || '.');
  end if;
  return new;
end $$;
create trigger avisos_apos_inserir after insert on public.avisos
  for each row execute function public.aviso_apos_inserir();

-- =====================================================================
-- 5. OPERAÇÕES TRANSACIONAIS (RPC)
--    O navegador chama estas funções; não há INSERT/UPDATE/DELETE direto
--    em participacoes, vínculos, códigos, status etc.
--    Erros: 28000 = não autenticado | 42501 = sem permissão | P0001 = regra.
-- =====================================================================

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

create or replace function public.gerar_novo_codigo(p_campanha_id uuid)
returns text
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_codigo text;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode gerar um novo código.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(p_campanha_id) then raise exception 'Campanha arquivada.'; end if;

  v_codigo := public.gerar_codigo_convite();
  update public.campanhas set codigo_convite = v_codigo where id = p_campanha_id;  -- o anterior deixa de valer
  insert into public.historico_codigos_convite (campanha_id, alterado_por) values (p_campanha_id, v_uid);
  return v_codigo;
end $$;

-- Só o mestre lê o código de convite.
create or replace function public.obter_codigo_convite(p_campanha_id uuid)
returns text
language plpgsql stable security definer set search_path = '' as $$
declare v_codigo text;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode ver o código de convite.' using errcode = '42501';
  end if;
  select codigo_convite into v_codigo from public.campanhas where id = p_campanha_id;
  return v_codigo;
end $$;

create or replace function public.arquivar_campanha(p_campanha_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode arquivar a campanha.' using errcode = '42501';
  end if;
  update public.campanhas set status = 'arquivada', arquivada_em = now()
  where id = p_campanha_id and status = 'ativa';
end $$;

create or replace function public.restaurar_campanha(p_campanha_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode restaurar a campanha.' using errcode = '42501';
  end if;
  update public.campanhas set status = 'ativa', arquivada_em = null
  where id = p_campanha_id and status = 'arquivada';
end $$;

-- Exclusão definitiva. Devolve o caminho da capa para o app remover o arquivo
-- do Storage (a cascata SQL não apaga objetos do Storage).
create or replace function public.excluir_campanha(p_campanha_id uuid)
returns text
language plpgsql security definer set search_path = '' as $$
declare v_capa text;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not public.eh_mestre(p_campanha_id) then
    raise exception 'Somente o mestre pode excluir a campanha.' using errcode = '42501';
  end if;
  delete from public.campanhas where id = p_campanha_id returning capa_url into v_capa;
  return v_capa;  -- personagens das bibliotecas pessoais permanecem
end $$;

create or replace function public.associar_personagem(p_personagem_id uuid, p_campanha_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  if not exists (select 1 from public.personagens where id = p_personagem_id and proprietario_id = v_uid) then
    raise exception 'Este personagem não pertence à sua biblioteca.' using errcode = '42501';
  end if;
  if not public.pertence_campanha(p_campanha_id) then
    raise exception 'Você não participa desta campanha.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(p_campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if exists (select 1 from public.personagens_campanhas where personagem_id = p_personagem_id) then
    raise exception 'Este personagem já está vinculado a uma campanha.';
  end if;
  insert into public.personagens_campanhas (personagem_id, proprietario_id, campanha_id)
  values (p_personagem_id, v_uid, p_campanha_id);
end $$;

-- Decisão 3: o mestre "exclui" apenas desvinculando. O dono também pode.
create or replace function public.desvincular_personagem(p_personagem_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid(); v_pc public.personagens_campanhas;
begin
  if v_uid is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_pc from public.personagens_campanhas where personagem_id = p_personagem_id;
  if not found then raise exception 'Este personagem não está vinculado a nenhuma campanha.'; end if;
  if v_pc.proprietario_id <> v_uid and not public.eh_mestre(v_pc.campanha_id) then
    raise exception 'Sem permissão para desvincular este personagem.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_pc.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  delete from public.personagens_campanhas where personagem_id = p_personagem_id;  -- biblioteca intacta
end $$;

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

-- Marca a sessão como concluída (vai para o histórico). O documento não define
-- conclusão automática; por isso é uma ação explícita do mestre.
create or replace function public.concluir_sessao(p_sessao_id uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare v_s public.sessoes;
begin
  if auth.uid() is null then raise exception 'Faça login para continuar.' using errcode = '28000'; end if;
  select * into v_s from public.sessoes where id = p_sessao_id for update;
  if not found then raise exception 'Sessão não encontrada.'; end if;
  if not public.eh_mestre(v_s.campanha_id) then
    raise exception 'Somente o mestre pode concluir sessões.' using errcode = '42501';
  end if;
  if not public.campanha_ativa(v_s.campanha_id) then raise exception 'Campanha arquivada.'; end if;
  if v_s.status <> 'agendada' then raise exception 'Somente sessões agendadas podem ser concluídas.'; end if;
  update public.sessoes set status = 'concluida' where id = p_sessao_id;
end $$;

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

-- ---------------------------------------------------------------------
-- Consultas que respeitam privacidade (leitura)
-- ---------------------------------------------------------------------

-- Lista de participantes: mestre atual + jogadores.
create or replace function public.participantes_da_campanha(p_campanha_id uuid)
returns table (usuario_id uuid, nome_exibicao text, avatar_url text, papel text, entrou_em timestamptz)
language sql stable security definer set search_path = '' as $$
  select * from (
    select c.mestre_id as usuario_id, pf.nome_exibicao, pf.avatar_url, 'mestre'::text as papel, c.criada_em as entrou_em
    from public.campanhas c join public.perfis pf on pf.id = c.mestre_id
    where c.id = p_campanha_id and public.pertence_campanha(p_campanha_id)
    union all
    select pa.usuario_id, pf.nome_exibicao, pf.avatar_url, 'jogador'::text, pa.entrou_em
    from public.participacoes pa join public.perfis pf on pf.id = pa.usuario_id
    where pa.campanha_id = p_campanha_id and public.pertence_campanha(p_campanha_id)
  ) t order by (t.papel = 'mestre') desc, t.entrou_em;
$$;

-- PERFIL SIMPLES dos personagens da campanha (visível a todos os integrantes).
-- Detalhes completos (história, atributos...) só pela tabela personagens
-- (dono ou mestre) — o RLS cuida disso.
create or replace function public.personagens_da_campanha(p_campanha_id uuid)
returns table (personagem_id uuid, nome text, imagem_url text, proprietario_id uuid,
               nome_proprietario text, campanha_id uuid, associado_em timestamptz)
language sql stable security definer set search_path = '' as $$
  select p.id, p.nome, p.imagem_url, p.proprietario_id, pf.nome_exibicao, pc.campanha_id, pc.associado_em
  from public.personagens_campanhas pc
  join public.personagens p  on p.id = pc.personagem_id
  join public.perfis pf      on pf.id = p.proprietario_id
  where pc.campanha_id = p_campanha_id and public.pertence_campanha(p_campanha_id)
  order by pc.associado_em;
$$;

-- Missões: oculta some para jogador; bloqueada mostra só que existe (sem título,
-- descrição, estado nem sessões). sessao_ids = sessões às quais a missão está ligada.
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

-- =====================================================================
-- 6. ROW LEVEL SECURITY
--    Regra geral: ativar RLS em tudo; negar por padrão; liberar o mínimo.
--    Campanha arquivada = somente consulta (decisão 4).
-- =====================================================================
alter table public.perfis                    enable row level security;
alter table public.campanhas                 enable row level security;
alter table public.participacoes             enable row level security;
alter table public.historico_codigos_convite enable row level security;
alter table public.personagens               enable row level security;
alter table public.personagens_campanhas     enable row level security;
alter table public.sessoes                   enable row level security;
alter table public.presencas                 enable row level security;
alter table public.missoes                   enable row level security;
-- (missoes_sessoes: ver o bloco 'missoes_sessoes' mais abaixo)
alter table public.avisos                    enable row level security;
alter table public.informacoes_privadas      enable row level security;
-- (chat_mensagens: ver o bloco 'chat' mais abaixo)
-- (npcs: ver o bloco 'npcs' mais abaixo)
alter table public.atividades                enable row level security;

-- perfis: o próprio + quem compartilha campanha
create policy perfis_select on public.perfis for select to authenticated
  using (id = (select auth.uid()) or public.compartilham_campanha((select auth.uid()), id));
create policy perfis_update on public.perfis for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- campanhas: integrantes consultam; mestre edita dados (só se ativa)
create policy campanhas_select on public.campanhas for select to authenticated
  using (public.pertence_campanha(id));
create policy campanhas_update on public.campanhas for update to authenticated
  using (mestre_id = (select auth.uid()) and status = 'ativa')
  with check (mestre_id = (select auth.uid()));

-- participacoes / historico de códigos / atividades: leitura
create policy participacoes_select on public.participacoes for select to authenticated
  using (public.pertence_campanha(campanha_id));
create policy historico_codigos_select on public.historico_codigos_convite for select to authenticated
  using (public.eh_mestre(campanha_id));
create policy atividades_select on public.atividades for select to authenticated
  using (public.pertence_campanha(campanha_id));

-- personagens: dono vê tudo; mestre vê os vinculados à sua campanha
create policy personagens_select on public.personagens for select to authenticated
  using (proprietario_id = (select auth.uid()) or public.eh_mestre_do_personagem(id));
create policy personagens_insert on public.personagens for insert to authenticated
  with check (proprietario_id = (select auth.uid()));
create policy personagens_update on public.personagens for update to authenticated
  using (proprietario_id = (select auth.uid()) or public.eh_mestre_do_personagem(id, true))
  with check (proprietario_id = (select auth.uid()) or public.eh_mestre_do_personagem(id, true));
create policy personagens_delete on public.personagens for delete to authenticated
  using (proprietario_id = (select auth.uid()));   -- mestre NÃO apaga (decisão 3)

create policy pc_select on public.personagens_campanhas for select to authenticated
  using (proprietario_id = (select auth.uid()) or public.pertence_campanha(campanha_id));

-- sessoes: integrantes consultam; mestre cria/edita (campanha ativa). Sem DELETE.
create policy sessoes_select on public.sessoes for select to authenticated
  using (public.pertence_campanha(campanha_id)
         and (status = 'agendada' or public.historico_visivel(campanha_id)));  -- histórico pode ser privado
create policy sessoes_insert on public.sessoes for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy sessoes_update on public.sessoes for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

-- presencas: jogador vê/altera a própria; mestre consulta todas
create policy presencas_select on public.presencas for select to authenticated
  using (usuario_id = (select auth.uid()) or public.eh_mestre(campanha_id));
create policy presencas_update on public.presencas for update to authenticated
  using (usuario_id = (select auth.uid()) and public.campanha_ativa(campanha_id))
  with check (usuario_id = (select auth.uid()) and public.campanha_ativa(campanha_id));

-- missoes: mestre tudo (ativa); jogador só as "disponíveis" diretamente.
-- (bloqueadas, de forma mascarada, via listar_missoes)
create policy missoes_select on public.missoes for select to authenticated
  using (public.eh_mestre(campanha_id) or (visibilidade = 'disponivel' and public.eh_jogador(campanha_id)));
create policy missoes_insert on public.missoes for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy missoes_update on public.missoes for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy missoes_delete on public.missoes for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

alter table public.missoes_sessoes enable row level security;
-- vê as ligações quem vê a missão (jogador: só as disponíveis; mestre: todas)
create policy ms_select on public.missoes_sessoes for select to authenticated
  using (public.pertence_campanha(campanha_id)
         and exists (select 1 from public.missoes m where m.id = missoes_sessoes.missao_id)
         and exists (select 1 from public.sessoes s where s.id = missoes_sessoes.sessao_id));

-- avisos: integrantes leem; só o mestre publica avisos MANUAIS (decisão 7)
create policy avisos_select on public.avisos for select to authenticated
  using (public.pertence_campanha(campanha_id));
create policy avisos_insert on public.avisos for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id)
              and tipo = 'manual' and autor_id = (select auth.uid()));

-- informacoes_privadas: SOMENTE o mestre atual (leitura sempre; escrita se ativa)
create policy info_privadas_select on public.informacoes_privadas for select to authenticated
  using (public.eh_mestre(campanha_id));
create policy info_privadas_insert on public.informacoes_privadas for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy info_privadas_update on public.informacoes_privadas for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy info_privadas_delete on public.informacoes_privadas for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

-- npcs
alter table public.npcs enable row level security;
-- NPCs existem só dentro da campanha e só o mestre atual os vê e manipula.
create policy npcs_select on public.npcs for select to authenticated
  using (public.eh_mestre(campanha_id));
create policy npcs_insert on public.npcs for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy npcs_update on public.npcs for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
create policy npcs_delete on public.npcs for delete to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));

alter table public.cartinhas enable row level security;
alter table public.cartinha_mensagens enable row level security;
-- Só o mestre da campanha e o jogador que enviou veem a cartinha (os outros jogadores, nunca).
-- Escrita só pelas funções.
create policy cartinhas_select on public.cartinhas for select to authenticated
  using (public.eh_mestre(campanha_id)
         or (remetente_id = (select auth.uid()) and public.pertence_campanha(campanha_id)));
create policy cartinha_mensagens_select on public.cartinha_mensagens for select to authenticated
  using (exists (select 1 from public.cartinhas c where c.id = cartinha_mensagens.cartinha_id));

-- chat
alter table public.chat_mensagens enable row level security;
-- Todos os integrantes leem todas as mensagens (o rótulo confidencial/pública não restringe leitura).
-- Com o chat desligado, só o mestre enxerga o histórico. Ninguém escreve direto: só pela função.
create policy chat_select on public.chat_mensagens for select to authenticated
  using (public.eh_mestre(campanha_id)
         or (public.pertence_campanha(campanha_id) and public.chat_ativo(campanha_id)));

-- =====================================================================
-- 7. PERMISSÕES (GRANTs) — segunda camada de defesa, por coluna
--    O Supabase concede tudo por padrão; aqui retiramos e liberamos só o
--    necessário. anon (visitante não logado) não acessa nada.
-- =====================================================================
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
grant usage on schema public to authenticated;

grant select on public.perfis, public.participacoes,
                public.historico_codigos_convite, public.personagens,
                public.personagens_campanhas, public.sessoes, public.presencas,
                public.missoes, public.missoes_sessoes, public.avisos, public.informacoes_privadas,  -- missoes_sessoes: escrita só pela função definir_sessoes_da_missao
                public.atividades, public.npcs,
                public.chat_mensagens, public.cartinhas, public.cartinha_mensagens to authenticated;  -- chat: escrita só pela função enviar_mensagem_chat

-- campanhas: SELECT por coluna. O código de convite fica de fora: só o mestre o
-- obtém, pela função obter_codigo_convite().
grant select (id, mestre_id, nome, sistema_rpg, descricao, capa_url, status,
              chat_modo, historico_publico, criada_em, atualizada_em, arquivada_em) on public.campanhas to authenticated;
grant update (nome_exibicao, avatar_url, descricao, pronomes)   on public.perfis    to authenticated;
grant update (nome, sistema_rpg, descricao, capa_url, historico_publico) on public.campanhas to authenticated;

grant insert (nome, imagem_url, historia, atributos, habilidades, inventario) on public.personagens to authenticated;
grant update (nome, imagem_url, historia, atributos, habilidades, inventario) on public.personagens to authenticated;
grant delete on public.personagens to authenticated;

grant insert (campanha_id, titulo, data_sessao, horario, descricao) on public.sessoes to authenticated;
grant update (titulo, data_sessao, horario, descricao)              on public.sessoes to authenticated;  -- status só via RPC

grant update (estado) on public.presencas to authenticated;

grant insert (campanha_id, titulo, descricao, estado, visibilidade) on public.missoes to authenticated;
grant update (titulo, descricao, estado, visibilidade)                           on public.missoes to authenticated;
grant delete on public.missoes to authenticated;

grant insert (campanha_id, titulo, mensagem) on public.avisos to authenticated;  -- tipo='manual' e autor por padrão

grant insert (campanha_id, tipo, titulo, conteudo) on public.informacoes_privadas to authenticated;
grant update (tipo, titulo, conteudo)              on public.informacoes_privadas to authenticated;
grant delete on public.informacoes_privadas to authenticated;

grant select, delete on public.npcs to authenticated;
grant insert (campanha_id, nome, historico, imagem_url) on public.npcs to authenticated;
grant update (nome, historico, imagem_url)              on public.npcs to authenticated;

-- funções que o navegador pode chamar
grant execute on function
  public.eh_mestre(uuid), public.eh_jogador(uuid), public.pertence_campanha(uuid),
  public.campanha_ativa(uuid), public.compartilham_campanha(uuid, uuid),
  public.eh_mestre_do_personagem(uuid, boolean), public.pode_ver_imagem_personagem(uuid),
  public.uuid_seguro(text),
  public.criar_campanha(text, text, text, text), public.entrar_em_campanha(text),
  public.sair_da_campanha(uuid), public.remover_jogador(uuid, uuid),
  public.transferir_mestre(uuid, uuid), public.gerar_novo_codigo(uuid),
  public.garantir_perfil(), public.obter_codigo_convite(uuid),
  public.arquivar_campanha(uuid), public.restaurar_campanha(uuid), public.excluir_campanha(uuid),
  public.associar_personagem(uuid, uuid), public.desvincular_personagem(uuid),
  public.cancelar_sessao(uuid), public.concluir_sessao(uuid),
  public.participantes_da_campanha(uuid), public.personagens_da_campanha(uuid),
  public.listar_missoes(uuid), public.definir_sessoes_da_missao(uuid, uuid[]),
  public.chat_ativo(uuid), public.pode_ver_imagem_npc(text),
  public.definir_chat(uuid, text), public.enviar_mensagem_chat(uuid, text, uuid, uuid, boolean),
  public.historico_visivel(uuid), public.excluir_sessao(uuid), public.excluir_mensagem_chat(uuid),
  public.enviar_cartinha(uuid, text, text, text), public.responder_cartinha(uuid, text, text),
  public.comentar_cartinha(uuid, text), public.encerrar_cartinha(uuid)
to authenticated;

-- =====================================================================
-- 8. STORAGE (imagens). Buckets PRIVADOS: use URLs assinadas.
--    capa_url / imagem_url guardam o CAMINHO do objeto, não uma URL pública.
--      capas-campanhas    : {campanha_id}/arquivo.ext
--      imagens-personagens: {proprietario_id}/{personagem_id}/arquivo.ext
-- =====================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('capas-campanhas',     'capas-campanhas',     false, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('imagens-personagens', 'imagens-personagens', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- capas: integrantes leem; só o mestre (campanha ativa) grava
create policy capas_select on storage.objects for select to authenticated
  using (bucket_id = 'capas-campanhas'
         and public.pertence_campanha(public.uuid_seguro((storage.foldername(name))[1])));
create policy capas_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'capas-campanhas'
              and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1]))
              and public.campanha_ativa(public.uuid_seguro((storage.foldername(name))[1])));
create policy capas_update on storage.objects for update to authenticated
  using (bucket_id = 'capas-campanhas'
         and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));
create policy capas_delete on storage.objects for delete to authenticated
  using (bucket_id = 'capas-campanhas'
         and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));

-- imagens de personagens: dono grava; dono, mestre e integrantes da campanha
-- em que o personagem está vinculado leem (perfil simples)
create policy imgpers_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-personagens'
         and ((storage.foldername(name))[1] = (select auth.uid())::text
              or public.pode_ver_imagem_personagem(public.uuid_seguro((storage.foldername(name))[2]))));
create policy imgpers_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'imagens-personagens' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy imgpers_update on storage.objects for update to authenticated
  using (bucket_id = 'imagens-personagens' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy imgpers_delete on storage.objects for delete to authenticated
  using (bucket_id = 'imagens-personagens' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- Imagens de NPC: bucket PRIVADO, só o mestre; limite de 1 MB (bem menor que o de personagens).
--   imagens-npcs: {campanha_id}/{npc_id}/foto.ext
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('imagens-npcs', 'imagens-npcs', false, 1048576, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy npcimg_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-npcs'
         and (public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1]))
              or public.pode_ver_imagem_npc(name)));  -- integrantes só veem a imagem de NPC que já falou no chat
create policy npcimg_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'imagens-npcs'
              and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1]))
              and public.campanha_ativa(public.uuid_seguro((storage.foldername(name))[1])));
create policy npcimg_update on storage.objects for update to authenticated
  using (bucket_id = 'imagens-npcs' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));
create policy npcimg_delete on storage.objects for delete to authenticated
  using (bucket_id = 'imagens-npcs' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));

-- Atualização instantânea do chat (Realtime respeita o RLS). Se o projeto não tiver a publicação, o site usa consulta periódica.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'chat_mensagens') then
    alter publication supabase_realtime add table public.chat_mensagens;
  end if;
end $$;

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

-- FIM

commit;
