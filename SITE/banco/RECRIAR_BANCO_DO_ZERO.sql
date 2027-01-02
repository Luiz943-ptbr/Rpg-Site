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
drop policy if exists npcimg_select_conhecidos on storage.objects;
drop policy if exists npcimg_select_combate on storage.objects;
drop policy if exists perfimg_select on storage.objects;
drop policy if exists perfimg_dono on storage.objects;
drop policy if exists avisoimg_select on storage.objects;
drop policy if exists avisoimg_mestre on storage.objects;
drop policy if exists npcimg_select_conversa on storage.objects;
drop policy if exists npcimg_delete on storage.objects;
drop policy if exists npcimg_insert on storage.objects;
drop policy if exists npcimg_select on storage.objects;
drop policy if exists npcimg_update on storage.objects;

-- 3) tabelas (levam junto índices, gatilhos, políticas de linha e a publicação do chat)
drop table if exists public.chat_testes cascade;
drop table if exists public.conversa_mensagens cascade;
drop table if exists public.conversas cascade;
drop table if exists public.personagem_confidencial cascade;
drop table if exists public.npc_confidencial cascade;
drop table if exists public.rolagens cascade;
drop table if exists public.arcos cascade;
drop table if exists public.npc_fichas cascade;
drop table if exists public.bestiario cascade;
drop table if exists public.combate_aliados cascade;
drop table if exists public.combate_participantes cascade;
drop table if exists public.combates cascade;
drop table if exists public.anotacao_comentarios cascade;
drop table if exists public.anotacoes cascade;
drop table if exists public.npc_organizacoes_membros cascade;
drop table if exists public.npc_organizacoes cascade;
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
      and p.proname = any (array['arquivar_campanha', 'associar_personagem', 'aviso_apos_inserir', 'campanha_ativa', 'cancelar_sessao', 'chat_ativo', 'comentar_cartinha', 'compartilham_campanha', 'concluir_sessao', 'criar_campanha', 'criar_perfil_ao_cadastrar', 'definir_atualizado_em', 'definir_chat', 'definir_sessoes_da_missao', 'desvincular_personagem', 'eh_jogador', 'eh_mestre', 'eh_mestre_do_personagem', 'encerrar_cartinha', 'entrar_em_campanha', 'enviar_cartinha', 'enviar_mensagem_chat', 'excluir_campanha', 'excluir_mensagem_chat', 'excluir_sessao', 'garantir_perfil', 'garantir_perfil_antes_de_gravar', 'garantir_perfil_de', 'gerar_codigo_convite', 'gerar_novo_codigo', 'historico_visivel', 'listar_missoes', 'missao_apos_disponibilizar', 'obter_codigo_convite', 'participantes_da_campanha', 'personagens_da_campanha', 'pertence_campanha', 'pode_ver_imagem_npc', 'pode_ver_imagem_personagem', 'remover_jogador', 'responder_cartinha', 'restaurar_campanha', 'salvar_homebrew', 'salvar_anotacao', 'corrigir_anotacao', 'agentes_do_escudo', 'ajustar_estatistica', 'definir_estatistica', 'tg_chat_sem_monstro', 'nome_identidade', 'criar_conversa', 'listar_conversas', 'mensagens_conversa', 'enviar_mensagem_conversa', 'finalizar_conversa', 'solicitar_teste', 'listar_testes', 'responder_teste', 'pode_ver_imagem_conversa', 'tg_normalizar_estatisticas', 'combate_estado', 'rolar', 'sortear_dado', 'semear_bestiario', 'tg_semear_bestiario', 'pode_ver_imagem_combate', 'definir_membros_organizacao', 'definir_organizacoes_do_npc', 'sair_da_campanha', 'sessao_apos_alterar', 'sessao_apos_inserir', 'transferir_mestre', 'uuid_seguro', 'validar_participacao', 'validar_troca_mestre', 'validar_vinculo_missao_sessao', 'validar_vinculo_personagem'])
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

-- =====================================================================
--  MIGRACAO_v14.sql — bestiário de Ordem Paranormal e fichas só do mestre
--  Segura de repetir; requer até a v13.
-- =====================================================================
create table if not exists public.bestiario (slug text primary key, nome text not null, ficha jsonb not null);
alter table public.bestiario enable row level security;
revoke all on public.bestiario from anon, authenticated;
insert into public.bestiario (slug, nome, ficha) values
('oprpg-1', 'Aberração de Carne', $f${"fonte":"Livro de regras","pagina":182,"elemento":"Sangue","vd":40,"tamanho":"Grande","presenca":"DT 15 · 3d6 mental · NEX 30%+ é imune","sentidos":"PERCEPÇÃO 1d20+5 Percepção às cegas INICIATIVA 1d20","defesa":"19","fortitude":"3d20+10","reflexos":"1d20","vontade":"1d20","pv":"70","machucado":"35","imunidades":"","resistencias":"Balístico, impacto, perfuração 5, Sangue 10","vulnerabilidades":"Morte","atributos":{"AGI":"1","FOR":"3","INT":"0","PRE":"1","VIG":"3"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo x2","teste":"3d20+10","dano":"2d6+6 impacto"}],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 3d20+12","Agarrado"]},{"tipo":"Movimento","nome":"Abocanhar","ataques":[],"destaques":["Dano 3d6 perfuração","Fortitude DT 15","Atletismo DT 20","Sucesso: metade","Agarrado"]}],"extra":[]}$f$),
('oprpg-5', 'Aniquilação', $f${"fonte":"Livro de regras","pagina":186,"elemento":"Sangue","vd":380,"tamanho":"Colossal","presenca":"DT 45 · 9d8 mental","sentidos":"PERCEPÇÃO 4d20+20 Percepção às cegas INICIATIVA 4d20+20","defesa":"58","fortitude":"5d20+30","reflexos":"4d20+25","vontade":"4d20+20","pv":"1200","machucado":"600","imunidades":"","resistencias":"Dano 50","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"5","INT":"3","PRE":"4","VIG":"5"},"deslocamento":"15m","pericias":"ATLETISMO 5d20+20 | DESLOCAMENTO 15m 10","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"5d20+40","dano":"4d10+30 Sangue"},{"nome":"Tentáculos Espinhentos","alcance":"Corpo a corpo x2","teste":"5d20+40","dano":"2d12+30 Sangue"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Disparo De Espinhos","alcance":"Distância x3 médio","teste":"4d20+40","dano":"2d10+20 Sangue"}],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 5d20+50","Agarrado"]},{"tipo":"Reação","nome":"Instinto Aniquilador","ataques":[],"destaques":["Alcance curto"]},{"tipo":"Livre","nome":"Apertar E Destruir","ataques":[],"destaques":["Agarrado"]},{"tipo":"Movimento","nome":"Bater As Asas","ataques":[],"destaques":["Dano 8d6","Fortitude DT 40","Sucesso: metade","Alcance longo","Atordoado"]},{"tipo":"Movimento","nome":"Estrangulamento Final","ataques":[],"destaques":["Reflexos DT 30","Agarrado","Asfixiado"]},{"tipo":"Completa","nome":"Tempestade De Espinhos","ataques":[],"destaques":["Dano 20d6+20 Sangue","Reflexos DT 40","Sucesso: metade","Alcance médio","1×/cena"]}],"extra":[]}$f$),
('oprpg-7', 'Carente', $f${"fonte":"Livro de regras","pagina":188,"elemento":"Sangue","vd":300,"tamanho":"Grande","presenca":"DT 35 · 7d8 mental · NEX 90%+ é imune","sentidos":"PERCEPÇÃO 3d20+10 Percepção às cegas INICIATIVA 4d20+15","defesa":"40","fortitude":"4d20+25","reflexos":"4d20+25","vontade":"3d20+15","pv":"700","machucado":"350","imunidades":"","resistencias":"Balístico, impacto, perfuração e Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"4","INT":"2","PRE":"3","VIG":"4"},"deslocamento":"12m","pericias":"ATLETISMO 4d20+20 ENGANAÇÃO 3d20+15 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Traço","nome":"Carência","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Regeneração De Sangue","ataques":[],"destaques":["Cura Acelerada 20","Inconsciente"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras De Sangue","alcance":"Corpo a corpo x2","teste":"4d20+35","dano":"2d8+20 Sangue"},{"nome":"Ferrão De Sangue","alcance":"Corpo a corpo","teste":"4d20+35","dano":"2d12+20 Sangue"},{"nome":"Tentáculo","alcance":"Corpo a corpo","teste":"4d20+35","dano":"2d8+20 Sangue"}],"destaques":[]},{"tipo":"Movimento","nome":"Forma Infantil","ataques":[],"destaques":[]},{"tipo":"Reação","nome":"Rasteira De Tentáculo","ataques":[],"destaques":["1×/rodada","Caído"]},{"tipo":"Livre","nome":"Sugada Mortal","ataques":[],"destaques":["Fortitude DT 35","Debilitado","Enjoado"]},{"tipo":"Movimento","nome":"Você É Minha Mamãe?","ataques":[],"destaques":["Reflexos DT 25","Paralisado"]}],"extra":[]}$f$),
('oprpg-9', 'Dama de Sangue', $f${"fonte":"Livro de regras","pagina":190,"elemento":"Sangue","vd":60,"tamanho":"Enorme","presenca":"DT 20 · 3d6 mental · NEX 35%+ é imune","sentidos":"PERCEPÇÃO 2d20+10 Percepção às cegas INICIATIVA 2d20","defesa":"20","fortitude":"2d20+10","reflexos":"2d20+5","vontade":"2d20","pv":"105","machucado":"52","imunidades":"","resistencias":"Balístico, impacto e perfuração 10, Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"2","FOR":"3","INT":"1","PRE":"2","VIG":"2"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Consumir","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Tentáculo","alcance":"Corpo a corpo x2","teste":"3d20+10","dano":"2d6+5 impacto"}],"destaques":[]},{"tipo":"Traço","nome":"Enigma De","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Arremessar (Flor Rosa)","ataques":[],"destaques":["Dano 2d6 impacto","Reflexos DT 15","Alcance curto","Caído"]},{"tipo":"Movimento","nome":"Chuva De Ácido (Flor Vermelha)","ataques":[],"destaques":["Dano 4d4 químico","Fortitude DT 15","Sucesso: metade","Alcance curto"]},{"tipo":"Movimento","nome":"Espinhos (Flor Amarela)","ataques":[],"destaques":["Dano 2d8 perfuração","Reflexos DT 15","Sucesso: metade","Alcance médio"]},{"tipo":"Movimento","nome":"Grito Devastador (Flor Roxa)","ataques":[],"destaques":["Vontade DT 15","Alcance curto","Confuso"]},{"tipo":"Padrão","nome":"Miasma Fétido (Flor Azul)","ataques":[],"destaques":["Rola 1d4+1","Fortitude DT 15","Alcance curto","Enjoado"]},{"tipo":"Padrão","nome":"Prisão De Tentáculos (Flor Verde)","ataques":[],"destaques":["Alcance curto","Agarrado"]},{"tipo":"Movimento","nome":"Visão Macabra (Flor Laranja)","ataques":[],"destaques":["Dano 1d6","Vontade DT 15","Sucesso: metade","Alcance médio"]}],"extra":[]}$f$),
('oprpg-12', 'Enpap-X', $f${"fonte":"Livro de regras","pagina":193,"elemento":"Sangue","vd":180,"tamanho":"Grande","presenca":"DT 25 · 6d6 mental · NEX 60%+ é imune","sentidos":"PERCEPÇÃO 2d20+10 Percepção às cegas INICIATIVA 2d20+10","defesa":"36","fortitude":"3d20+15","reflexos":"2d20+15","vontade":"2d20+10","pv":"360","machucado":"180","imunidades":"","resistencias":"Balístico, impacto e perfuração 10, Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"2","FOR":"4","INT":"1","PRE":"2","VIG":"3"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Transformação","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Socão","alcance":"Corpo a corpo x4","teste":"4d20+20","dano":"2d10+10 impacto"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Correntes","alcance":"Distância x3 curto","teste":"2d20+15","dano":"2d8+10 impacto"}],"destaques":[]},{"tipo":"Livre","nome":"Acorrentar","ataques":[],"destaques":["Dano 4d6 impacto","Teste 2d20+17","Agarrado"]},{"tipo":"Reação","nome":"Forma Desencadeada","ataques":[],"destaques":[]},{"tipo":"Reação","nome":"Crescer","ataques":[],"destaques":["Rola 1d6","Dano 1d6","Rola 2d6","Rola 3d6"]},{"tipo":"Movimento","nome":"Marcas Do Terror","ataques":[],"destaques":["Dano 4d6 mental","Vontade DT 25","Sucesso: metade","Alcance curto"]}],"extra":[{"titulo":"Transformação","texto":"Começa como Existido; ao chegar a 0 PV passa a usar esta ficha, com todos os PV."}]}$f$),
('oprpg-13', 'Kerberos', $f${"fonte":"Livro de regras","pagina":194,"elemento":"Sangue","vd":340,"tamanho":"Enorme","presenca":"DT 35 · 10d6 mental · NEX 99%+ é imune","sentidos":"PERCEPÇÃO 3d20+20 Percepção às cegas INICIATIVA 4d20+15","defesa":"46","fortitude":"5d20+25","reflexos":"4d20+20","vontade":"3d20+15","pv":"1150","machucado":"575","imunidades":"","resistencias":"Balístico, impacto, perfuração e Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"5","INT":"0","PRE":"3","VIG":"5"},"deslocamento":"18m","pericias":"ATLETISMO 5d20+25 | DESLOCAMENTO 18m 12","acoes":[{"tipo":"Traço","nome":"Ataque Flexível","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"5d20+40","dano":"4d12+30 Sangue"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Disparo De Espinhos","alcance":"Distância médio","teste":"4d20+35","dano":"4d8+20 Sangue"}],"destaques":[]},{"tipo":"Livre","nome":"Devorar","ataques":[],"destaques":["Fortitude DT 40","1×/cena"]},{"tipo":"Completa","nome":"Derrubar E Devorar","ataques":[],"destaques":["Rola 4d12+40","Teste 5d20+45"]}],"extra":[]}$f$),
('oprpg-16', 'Minotauro', $f${"fonte":"Livro de regras","pagina":197,"elemento":"Sangue","vd":280,"tamanho":"Grande","presenca":"DT 35 · 8d6 mental · NEX 80%+ é imune","sentidos":"PERCEPÇÃO 3d20+20 Percepção às cegas INICIATIVA 4d20+15","defesa":"44","fortitude":"5d20+20","reflexos":"4d20+15","vontade":"3d20+10","pv":"750","machucado":"375","imunidades":"","resistencias":"Balístico, impacto, perfuração e Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"5","INT":"1","PRE":"3","VIG":"5"},"deslocamento":"12m","pericias":"ATLETISMO 5d20+20 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Chifres","alcance":"Corpo a corpo","teste":"5d20+30","dano":"6d12+20 perfuração"},{"nome":"Machado","alcance":"Corpo a corpo x2","teste":"5d20+32","dano":"4d12+20 corte"}],"destaques":[]},{"tipo":"Livre","nome":"Cravar Chifres","ataques":[],"destaques":["Dano 4d12+20 Sangue","Agarrado"]}],"extra":[]}$f$),
('oprpg-18', 'Mulher Afogada', $f${"fonte":"Livro de regras","pagina":199,"elemento":"Sangue","vd":140,"tamanho":"Grande","presenca":"DT 25 · 4d8 mental · NEX 50%+ é imune","sentidos":"PERCEPÇÃO 2d20+5 Percepção às cegas INICIATIVA 4d20+10","defesa":"28","fortitude":"3d20+10","reflexos":"4d20+10","vontade":"2d20+5","pv":"240","machucado":"120","imunidades":"","resistencias":"Balístico, Energia, impacto e perfuração 10, Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"3","INT":"2","PRE":"2","VIG":"3"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Forma De Sangue","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"3d20+15","dano":"4d8+8 perfuração"},{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"4d20+15","dano":"4d6+6 corte"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Jato De Sangue","alcance":"Distância curto","teste":"4d20+10","dano":"4d8+8 Sangue"}],"destaques":[]},{"tipo":"Movimento","nome":"Sugar Sangue","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Afogar Em Sangue","ataques":[],"destaques":["Fortitude DT 24","Alcance curto","Asfixiado"]},{"tipo":"Reação","nome":"Arrancar Sangue","ataques":[],"destaques":["Dano 6d6 Sangue","Fraco"]},{"tipo":"Movimento","nome":"Invadir Órgãos","ataques":[],"destaques":["Dano 6d6 Sangue","Enjoado"]}],"extra":[]}$f$),
('oprpg-20', 'Titã de Sangue', $f${"fonte":"Livro de regras","pagina":201,"elemento":"Sangue","vd":220,"tamanho":"Colossal","presenca":"DT 30 · 7d6 mental · NEX 70%+ é imune","sentidos":"PERCEPÇÃO 1d20+15 Percepção às cegas INICIATIVA 2d20+10","defesa":"35","fortitude":"4d20+15","reflexos":"2d20+10","vontade":"1d20+10","pv":"550","machucado":"275","imunidades":"","resistencias":"Balístico, impacto, perfuração e Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"2","FOR":"5","INT":"1","PRE":"1","VIG":"4"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Sede De Sangue","ataques":[],"destaques":["Dano 4d6 Sangue","Sangrando"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"5d20+25","dano":"4d12+10 perfuração"},{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"5d20+25","dano":"4d8+10 corte"}],"destaques":[]},{"tipo":"Livre","nome":"Estraçalhar","ataques":[],"destaques":["Dano 4d12+10 perfuração","Reflexos DT 30","Sucesso: metade","Sangrando"]}],"extra":[]}$f$),
('oprpg-21', 'Zumbi de Sangue', $f${"fonte":"Livro de regras","pagina":202,"elemento":"Sangue","vd":20,"tamanho":"Médio","presenca":"DT 15 · 2d6 mental · NEX 25%+ é imune","sentidos":"PERCEPÇÃO 1d20+10 Percepção às cegas INICIATIVA 2d20+5","defesa":"17","fortitude":"2d20+5","reflexos":"2d20+5","vontade":"1d20+5","pv":"45","machucado":"22","imunidades":"","resistencias":"Balístico, impacto e perfuração 5, Sangue 10","vulnerabilidades":"Morte","atributos":{"AGI":"2","FOR":"2","INT":"0","PRE":"1","VIG":"2"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"2d20+5","dano":"1d6+5 corte"}],"destaques":[]}],"extra":[]}$f$),
('oprpg-22', 'Zumbi de Sangue Bestial', $f${"fonte":"Livro de regras","pagina":203,"elemento":"Sangue","vd":100,"tamanho":"Grande","presenca":"DT 20 · 4d6 mental · NEX 45%+ é imune","sentidos":"PERCEPÇÃO 2d20+10 Percepção às cegas INICIATIVA 2d20+15","defesa":"23","fortitude":"3d20+10","reflexos":"2d20+5","vontade":"2d20+5","pv":"200","machucado":"100","imunidades":"","resistencias":"Balístico, impacto e perfuração 5, Sangue 10","vulnerabilidades":"Morte","atributos":{"AGI":"2","FOR":"3","INT":"0","PRE":"2","VIG":"3"},"deslocamento":"12m","pericias":"FURTIVIDADE 2d20+13 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Traço","nome":"Furtivo E Letal","ataques":[],"destaques":["Desprevenido"]},{"tipo":"Traço","nome":"Instinto Predatório","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida De Sangue","alcance":"Corpo a corpo","teste":"3d20+15","dano":"2d10+5 perfuração"},{"nome":"Garras De Sangue","alcance":"Corpo a corpo x2","teste":"3d20+15","dano":"2d6+5 corte"}],"destaques":[]},{"tipo":"Traço","nome":"Ngue Bestial","ataques":[],"destaques":["Desprevenido"]}],"extra":[]}$f$),
('oprpg-25', 'O Diabo', $f${"fonte":"Livro de regras","pagina":206,"elemento":"Sangue","vd":400,"tamanho":"Médio","presenca":"DT 45 · 10d8 mental","sentidos":"PERCEPÇÃO 6d20+25 Percepção às cegas INICIATIVA 6d20+35","defesa":"66","fortitude":"6d20+35","reflexos":"6d20+35","vontade":"6d20+35","pv":"1666","machucado":"833","imunidades":"Condições de atordoamento e paralisia, dano, dano e efeitos de Sangue","resistencias":"Balístico, impacto e perfuração 20","vulnerabilidades":"Morte","atributos":{"AGI":"6","FOR":"6","INT":"6","PRE":"6","VIG":"6"},"deslocamento":"18m","pericias":"","acoes":[{"tipo":"Traço","nome":"Ardiloso","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Decepar Máscara","ataques":[],"destaques":["Recupera 50 PV"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Arma Sangrenta","alcance":"Corpo a corpo x2","teste":"6d20+45","dano":"2d10+50 Sangue"},{"nome":"Chifre Do Diabo","alcance":"Corpo a corpo","teste":"6d20+45","dano":"2d8+50 Sangue"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Arma Sangrenta","alcance":"Distância x2 médio","teste":"6d20+45","dano":"2d10+50 Sangue"}],"destaques":[]},{"tipo":"Livre","nome":"Explodir Em Sangue","ataques":[],"destaques":["Dano 10d6 Sangue"]},{"tipo":"Livre","nome":"Sangrar","ataques":[],"destaques":["Dano 8d8 Sangue"]},{"tipo":"Movimento","nome":"Transportar Pelo Sangue","ataques":[],"destaques":["Morrendo"]},{"tipo":"Padrão","nome":"Senhor Do Sangue","ataques":[],"destaques":["Alcance médio","1×/cena"]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Pacto","ataques":[],"destaques":["Dano 10d6 mental"]},{"tipo":"Completa","nome":"Desejos De Sangue","ataques":[],"destaques":["Vontade DT 45","Alcance médio","Alcance curto"]}],"extra":[]}$f$),
('oprpg-28', 'Aracnasita', $f${"fonte":"Livro de regras","pagina":209,"elemento":"Morte","vd":80,"tamanho":"Grande","presenca":"DT 20 · 4d6 mental · NEX 40%+ é imune","sentidos":"PERCEPÇÃO 1d20+10 Percepção às cegas INICIATIVA 3d20+10","defesa":"23","fortitude":"2d20+5","reflexos":"3d20+10","vontade":"1d20+5","pv":"140","machucado":"70","imunidades":"Dano","resistencias":"","vulnerabilidades":"Energia","atributos":{"AGI":"3","FOR":"2","INT":"1","PRE":"1","VIG":"2"},"deslocamento":"12m","pericias":"FURTIVIDADE 3d20+8 DESLOCAMENTO 12m | 8","acoes":[{"tipo":"Traço","nome":"Percepção Tátil","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"3d20+15","dano":"2d10+10 perfuração"}],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Estacar","ataques":[],"destaques":["Dano 1d10 Morte","Atletismo DT 20","Agarrado"]},{"tipo":"Reação","nome":"Desovar Aranhas","ataques":[],"destaques":["Dano 2d6 mental","Dano 2d8 Morte","Vontade DT 15","Fortitude DT 15","Sucesso: metade","Alcance curto","Alcance médio","1×/cena"]},{"tipo":"Movimento","nome":"Disparar Teia","ataques":[],"destaques":["Dano 2d8+10 Morte","Reflexos DT 20","Atletismo DT 20","Alcance curto","Agarrado"]}],"extra":[]}$f$),
('oprpg-30', 'Carniçal Preto da Morte', $f${"fonte":"Livro de regras","pagina":211,"elemento":"Morte","vd":200,"tamanho":"Médio","presenca":"DT 30 · 6d6 mental · NEX 65%+ é imune","sentidos":"PERCEPÇÃO 3d20+15 Percepção às cegas INICIATIVA 4d20+15","defesa":"38","fortitude":"3d20+15","reflexos":"4d20+15","vontade":"3d20+15","pv":"400","machucado":"200","imunidades":"Dano balístico","resistencias":"Corte, impacto e perfuração 10, Morte 20","vulnerabilidades":"Energia","atributos":{"AGI":"4","FOR":"4","INT":"3","PRE":"3","VIG":"3"},"deslocamento":"12m","pericias":"ATLETISMO 4d20+15 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Traço","nome":"Físico Paranormal","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Instinto Mortal","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Corpo Fechado","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garra Da Morte","alcance":"Corpo a corpo x2","teste":"4d20+25","dano":"4d10+20 Morte"}],"destaques":[]},{"tipo":"Reação","nome":"Pancada Poderosa","ataques":[],"destaques":["Dano 4d6 impacto"]},{"tipo":"Movimento","nome":"Comando","ataques":[],"destaques":["Vontade DT 29","Alcance curto"]},{"tipo":"Padrão","nome":"Hipnose","ataques":[],"destaques":["Vontade DT 29","Alcance curto"]},{"tipo":"Completa","nome":"Reanimar Corpos","ataques":[],"destaques":["Rola 2d4+2","Alcance médio","1×/cena"]}],"extra":[]}$f$),
('oprpg-32', 'Ceifador Espiral', $f${"fonte":"Livro de regras","pagina":213,"elemento":"Morte","vd":380,"tamanho":"Grande","presenca":"DT 45 · 9d8 mental","sentidos":"PERCEPÇÃO 5d20+20 Percepção às cegas INICIATIVA 5d20+20","defesa":"58","fortitude":"5d20+25","reflexos":"5d20+25","vontade":"5d20+25","pv":"999","machucado":"499","imunidades":"Condições de paralisia e lento, efeitos e dano de Morte","resistencias":"Dano 50","vulnerabilidades":"Energia","atributos":{"AGI":"5","FOR":"5","INT":"5","PRE":"5","VIG":"5"},"deslocamento":"15m","pericias":"","acoes":[{"tipo":"Traço","nome":"Decepar","ataques":[],"destaques":["Dano 1d10"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Foice Da Morte","alcance":"Corpo a corpo x2","teste":"5d20+40","dano":"5d10+20 Morte"}],"destaques":[]},{"tipo":"Movimento","nome":"Transporte Pelo Pó","ataques":[],"destaques":[]},{"tipo":"Completa","nome":"Contemplar A Espiral","ataques":[],"destaques":["Dano 10d10+30 mental","Vontade DT 43","Sucesso: metade","Alcance médio"]},{"tipo":"Completa","nome":"Cinzas Das Terras Desoladas","ataques":[],"destaques":["Dano 10d10+20 Morte","Fortitude DT 43","Sucesso: metade","Alcance longo","Enjoado"]}],"extra":[]}$f$),
('oprpg-33', 'Enraizado', $f${"fonte":"Livro de regras","pagina":214,"elemento":"Morte","vd":120,"tamanho":"Médio","presenca":"DT 20 · 4d6 mental · NEX 50%+ é imune","sentidos":"PERCEPÇÃO 1d20+10 Percepção às cegas INICIATIVA 3d20+10","defesa":"28","fortitude":"3d20+10","reflexos":"3d20+10","vontade":"1d20+5","pv":"140","machucado":"70","imunidades":"","resistencias":"Corte, impacto e perfuração 10, Morte 20","vulnerabilidades":"Energia","atributos":{"AGI":"3","FOR":"3","INT":"1","PRE":"1","VIG":"3"},"deslocamento":"9m","pericias":"ATLETISMO 3d20+10 | DESLOCAMENTO 9m 6","acoes":[{"tipo":"Traço","nome":"Imortalidade","ataques":[],"destaques":["Rola 1d2"]},{"tipo":"Traço","nome":"Veneno Pútrido","ataques":[],"destaques":["Dano 4d12 Morte","Fortitude DT 23","Envenenado"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Punho Espinhento","alcance":"Corpo a corpo x2","teste":"3d20+15","dano":"2d8+8 impacto"}],"destaques":[]}],"extra":[]}$f$),
('oprpg-35', 'Escutado', $f${"fonte":"Livro de regras","pagina":216,"elemento":"Morte","vd":160,"tamanho":"Médio","presenca":"DT 25 · 4d8 mental · NEX 55%+ é imune","sentidos":"PERCEPÇÃO 2d20+10 Percepção às cegas INICIATIVA 4d20+10","defesa":"29","fortitude":"3d20+10","reflexos":"4d20+10","vontade":"2d20+5","pv":"290","machucado":"145","imunidades":"Dano","resistencias":"","vulnerabilidades":"","atributos":{"AGI":"4","FOR":"3","INT":"1","PRE":"2","VIG":"3"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Enigma","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"De Medo","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Multiplicação Melódica","ataques":[],"destaques":["Alcance curto"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo x2","teste":"3d20+20","dano":"3d6+10 perfuração"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Cabeça Arremessada","alcance":"Distância x2 curto","teste":"4d20+15","dano":"1d10+10 impacto"}],"destaques":[]},{"tipo":"Movimento","nome":"Vomitar Lodo","ataques":[],"destaques":["Dano 4d10+10 Morte","Reflexos DT 25","Sucesso: metade","Alcance curto","1×/cena","Lento"]}],"extra":[]}$f$),
('oprpg-36', 'Esqueleto de Lodo', $f${"fonte":"Livro de regras","pagina":217,"elemento":"Morte","vd":20,"tamanho":"Médio","presenca":"DT 14 · 2d4 mental · NEX 25%+ é imune","sentidos":"PERCEPÇÃO 1d20 Percepção às cegas INICIATIVA 2d20","defesa":"14","fortitude":"2d20","reflexos":"2d20+5","vontade":"1d20","pv":"40","machucado":"20","imunidades":"","resistencias":"Corte, impacto e perfuração 5, Morte 10","vulnerabilidades":"Energia","atributos":{"AGI":"2","FOR":"2","INT":"0","PRE":"1","VIG":"1"},"deslocamento":"6m","pericias":"","acoes":[{"tipo":"Traço","nome":"Imortalidade","ataques":[],"destaques":["Rola 1d3"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"2d20+5","dano":"2d6+2 corte"}],"destaques":[]},{"tipo":"Completa","nome":"Espiral De Lodo","ataques":[],"destaques":["Dano 2d10 Morte","Reflexos DT 14","Sucesso: metade"]},{"tipo":"Traço","nome":"Esqueleto","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"De Lodo","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-38', 'Marionete', $f${"fonte":"Livro de regras","pagina":219,"elemento":"Morte","vd":280,"tamanho":"Médio","presenca":"DT 35 · 8d6 mental · NEX 85%+ é imune","sentidos":"PERCEPÇÃO 5d20+15 Percepção às cegas INICIATIVA 3d20+15","defesa":"40","fortitude":"2d20+10","reflexos":"3d20+15","vontade":"5d20+20","pv":"700","machucado":"350","imunidades":"","resistencias":"Corte, impacto, perfuração e Morte 20","vulnerabilidades":"Energia","atributos":{"AGI":"3","FOR":"5","INT":"1","PRE":"5","VIG":"2"},"deslocamento":"6m","pericias":"","acoes":[{"tipo":"Traço","nome":"Momento Passivo","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Foice Da Morte","alcance":"Corpo a corpo x2","teste":"5d20+30","dano":"10d8+10 Morte"}],"destaques":[]},{"tipo":"Reação","nome":"Reflexos Guiados Por Corda","ataques":[],"destaques":["1×/rodada"]},{"tipo":"Completa","nome":"Ironia Do Destino","ataques":[],"destaques":["Agarrado"]}],"extra":[]}$f$),
('oprpg-40', 'Múmia Xipófaga', $f${"fonte":"Livro de regras","pagina":221,"elemento":"Morte","vd":240,"tamanho":"Médio","presenca":"DT 30 · 6d8 mental · NEX 75%+ é imune","sentidos":"PERCEPÇÃO 3d20+10 Percepção às cegas INICIATIVA 5d20+15","defesa":"35","fortitude":"4d20+15","reflexos":"5d20+15","vontade":"3d20+10","pv":"400","machucado":"200","imunidades":"","resistencias":"Corte, impacto e perfuração 10, Morte 20","vulnerabilidades":"Energia, fogo","atributos":{"AGI":"5","FOR":"4","INT":"2","PRE":"3","VIG":"4"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Faixas Da Permanência","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garra Enfaixada","alcance":"Corpo a corpo x2","teste":"4d20+30","dano":"4d8+30 corte"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Vomitar Lodo","alcance":"Distância x2 curto","teste":"5d20+25","dano":"3d6+30 Morte"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrada Mumificadora","ataques":[],"destaques":["Dano 4d8+30 Morte","Teste 4d20+30","Agarrado"]},{"tipo":"Padrão","nome":"Amalgamar","ataques":[],"destaques":["Recupera 200 PV"]}],"extra":[]}$f$),
('oprpg-43', 'Nidere', $f${"fonte":"Livro de regras","pagina":224,"elemento":"Morte","vd":320,"tamanho":"Grande","presenca":"DT 35 · 8d6 mental · NEX 95%+ é imune","sentidos":"PERCEPÇÃO 4d20+25 Faro INICIATIVA 5d20+25","defesa":"50","fortitude":"5d20+25","reflexos":"5d20+25","vontade":"4d20+15","pv":"800","machucado":"400","imunidades":"","resistencias":"Corte, impacto, perfuração e Morte 20","vulnerabilidades":"Energia","atributos":{"AGI":"5","FOR":"5","INT":"3","PRE":"4","VIG":"5"},"deslocamento":"24m","pericias":"FURTIVIDADE 5d20+23 SOBREVIVÊNCIA 4d20+20 | DESLOCAMENTO 24m 18 224","acoes":[{"tipo":"Traço","nome":"Caçador Veloz","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Regeneração Acelerada","ataques":[],"destaques":["Cura Acelerada 50"]},{"tipo":"Traço","nome":"Senso De Direção Perfeito","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garra Invertida","alcance":"Corpo a corpo x2","teste":"5d20+35","dano":"4d10+40 Morte"},{"nome":"Mordida Invertida","alcance":"Corpo a corpo","teste":"5d20+35","dano":"4d12+40 Morte"}],"destaques":[]},{"tipo":"Livre","nome":"Reverter","ataques":[],"destaques":["Enjoado"]},{"tipo":"Livre","nome":"Rastrear E Abater","ataques":[],"destaques":["Dano 6d6","Desprevenido"]}],"extra":[]}$f$),
('oprpg-45', 'Sempiternal', $f${"fonte":"Livro de regras","pagina":226,"elemento":"Morte","vd":360,"tamanho":"Médio","presenca":"DT 40 · 8d8 mental","sentidos":"PERCEPÇÃO 5d20+20 INICIATIVA 5d20+25","defesa":"53","fortitude":"4d20+20","reflexos":"5d20+30","vontade":"5d20+25","pv":"990","machucado":"445","imunidades":"Condições lento e de paralisia, e dano e efeitos de Morte","resistencias":"Corte, impacto e perfuração 20","vulnerabilidades":"Energia","atributos":{"AGI":"5","FOR":"5","INT":"4","PRE":"5","VIG":"4"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Toque Acelerador","ataques":[],"destaques":["Rola 1d10","Debilitado","Fraco"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Dedos Alongados","alcance":"Corpo a corpo x4","teste":"5d20+40","dano":"4d10 Morte"}],"destaques":[]},{"tipo":"Movimento","nome":"Correntes De Lodo","ataques":[],"destaques":["Dano 20d6 Morte","Fortitude DT 40","Sucesso: metade","Alcance médio"]}],"extra":[]}$f$),
('oprpg-46', 'Succ', $f${"fonte":"Livro de regras","pagina":227,"elemento":"Morte","vd":40,"tamanho":"Médio","presenca":"DT 15 · 3d6 mental · NEX 30%+ é imune","sentidos":"PERCEPÇÃO 1d20+5 Percepção às cegas INICIATIVA 4d20+5","defesa":"20","fortitude":"1d20","reflexos":"4d20+10","vontade":"1d20+5","pv":"65","machucado":"32","imunidades":"","resistencias":"Corte, impacto e perfuração 5, Morte 10","vulnerabilidades":"Energia","atributos":{"AGI":"4","FOR":"2","INT":"0","PRE":"1","VIG":"1"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"4d20+10","dano":"2d8+2 perfuração"}],"destaques":[]},{"tipo":"Livre","nome":"Sucção","ataques":[],"destaques":["Fortitude DT 17","Inconsciente","Morrendo"]}],"extra":[]}$f$),
('oprpg-49', 'O Deus da Morte', $f${"fonte":"Livro de regras","pagina":230,"elemento":"Morte","vd":400,"tamanho":"Grande","presenca":"DT 45 · 10d8 mental","sentidos":"PERCEPÇÃO 5d20+30 Percepção às cegas INICIATIVA 6d20+30","defesa":"60","fortitude":"7d20+35","reflexos":"6d20+35","vontade":"5d20+35","pv":"2000","machucado":"1000","imunidades":"Condições de atordoamento e paralisia, dano e efeitos de Morte","resistencias":"Corte, impacto e perfuração 20","vulnerabilidades":"Energia","atributos":{"AGI":"6","FOR":"6","INT":"5","PRE":"5","VIG":"7"},"deslocamento":"15m","pericias":"","acoes":[{"tipo":"Traço","nome":"Ciclo Infinito","ataques":[],"destaques":["Recupera 50 PV"]},{"tipo":"Traço","nome":"Destruir O Diabo","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Morte","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Senhor Do Tempo","ataques":[],"destaques":["Rola 1d20"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Soco Espiral","alcance":"Corpo a corpo x2","teste":"6d20+45","dano":"5d10+50 Morte"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrão","ataques":[],"destaques":["Teste 6d20+47"]},{"tipo":"Livre","nome":"Controlar Relógio Interno","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Controlar Mortos","ataques":[],"destaques":["Alcance longo"]},{"tipo":"Movimento","nome":"Espiral Descendente","ataques":[],"destaques":["Rola 3d20","Paralisado"]},{"tipo":"Padrão","nome":"Espiral Destrutiva","ataques":[],"destaques":["Dano 10d10+50 Morte","Fortitude DT 45","Sucesso: metade","Alcance longo"]}],"extra":[]}$f$),
('oprpg-53', 'Anjo', $f${"fonte":"Livro de regras","pagina":234,"elemento":"Conhecimento","vd":380,"tamanho":"Enorme","presenca":"DT 40 · 10d6 mental","sentidos":"PERCEPÇÃO 5d20+25 Percepção às cegas INICIATIVA 4d20+25","defesa":"57","fortitude":"5d20+25","reflexos":"4d20+25","vontade":"5d20+30","pv":"1111","machucado":"555","imunidades":"Condições de paralisia, dano e efeitos de Conhecimento","resistencias":"Dano 50","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"5","INT":"5","PRE":"5","VIG":"5"},"deslocamento":"24m","pericias":"","acoes":[{"tipo":"Traço","nome":"Julgamento","ataques":[],"destaques":["Morrendo"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Asas Do Conhecimento","alcance":"Corpo a corpo x2","teste":"5d20+40","dano":"4d10+40 Conhecimento"},{"nome":"Olhares Do Saber","alcance":"Distância x2  Longo","teste":"4d20+40","dano":"6d8+20 Conhecimento"}],"destaques":[]},{"tipo":"Livre","nome":"Faixas Detentoras","ataques":[],"destaques":["Teste 5d20+45","Agarrado","Fascinado"]},{"tipo":"Padrão","nome":"Chamas Reveladoras","ataques":[],"destaques":["Dano 10d8 Conhecimento","Vontade DT 43","Sucesso: metade","Alcance médio"]},{"tipo":"Completa","nome":"Raio Dourado","ataques":[],"destaques":["Dano 15d8+50 Conhecimento","Reflexos DT 43","Sucesso: metade","Alcance longo","1×/cena"]},{"tipo":"Traço","nome":"E Medo","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-56', 'Bicho-Papão', $f${"fonte":"Livro de regras","pagina":237,"elemento":"Conhecimento","vd":300,"tamanho":"Grande","presenca":"DT 35 · 7d8 mental · NEX 90%+ é imune","sentidos":"PERCEPÇÃO 5d20+20 Percepção às cegas INICIATIVA 5d20+20","defesa":"41","fortitude":"4d20+15","reflexos":"5d20+25","vontade":"5d20+20","pv":"750","machucado":"375","imunidades":"","resistencias":"Balístico, corte, impacto e Conhecimento 20","vulnerabilidades":"Sangue","atributos":{"AGI":"5","FOR":"4","INT":"3","PRE":"5","VIG":"4"},"deslocamento":"15m","pericias":"ATLETISMO 4d20+15 FURTIVIDADE 5d20+18 DESLOCAMENTO 15m | 10","acoes":[{"tipo":"Traço","nome":"Tamanho Adaptável","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Tormento Infantil","ataques":[],"destaques":["Desprevenido"]},{"tipo":"Traço","nome":"Destruir Mente","ataques":[],"destaques":["Dano 1d8 mental"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras Atormentadoras","alcance":"Corpo a corpo x3","teste":"5d20+35","dano":"4d10+10 Conhecimento"}],"destaques":[]},{"tipo":"Movimento","nome":"Atormentar","ataques":[],"destaques":["Dano 3d8 mental","Rola 3d8","Vontade DT 30","Sucesso: metade","Alcance curto"]},{"tipo":"Completa","nome":"Saltar E Assustar","ataques":[],"destaques":["Dano 10d8 mental","Vontade DT 35","Sucesso: metade","Alcance curto"]}],"extra":[]}$f$),
('oprpg-57', 'Espreitador', $f${"fonte":"Livro de regras","pagina":238,"elemento":"Conhecimento","vd":220,"tamanho":"Médio","presenca":"DT 30 · 7d6 mental · NEX 70%+ é imune","sentidos":"PERCEPÇÃO 3d20+15 Percepção às cegas INICIATIVA 4d20+15","defesa":"34","fortitude":"2d20+10","reflexos":"4d20+15","vontade":"3d20+15","pv":"500","machucado":"250","imunidades":"Dano","resistencias":"","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"2","INT":"3","PRE":"3","VIG":"2"},"deslocamento":"12m","pericias":"FURTIVIDADE 4d20+20 DESLOCAMENTO 12m | 8","acoes":[{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo x2","teste":"2d20+10","dano":"1d6+2 impacto"}],"destaques":[]},{"tipo":"Movimento","nome":"Correr Pelas Frestas","ataques":[],"destaques":["Alcance longo"]},{"tipo":"Completa","nome":"Espreitar","ataques":[],"destaques":["Dano 10d6 mental","Vontade DT 30","Sucesso: metade","1×/cena"]},{"tipo":"Padrão","nome":"Cópia Observada","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-59', 'Existido', $f${"fonte":"Livro de regras","pagina":240,"elemento":"Conhecimento","vd":20,"tamanho":"Médio","presenca":"DT 14 · 1d6 mental · NEX 25%+ é imune","sentidos":"PERCEPÇÃO 2d20+5 Percepção às cegas INICIATIVA 1d20+5","defesa":"13","fortitude":"2d20","reflexos":"1d20","vontade":"2d20+10","pv":"36","machucado":"18","imunidades":"","resistencias":"Balístico, corte e impacto 5, Conhecimento 10","vulnerabilidades":"Sangue","atributos":{"AGI":"1","FOR":"1","INT":"4","PRE":"2","VIG":"2"},"deslocamento":"9m","pericias":"CIÊNCIAS 4d20+10 OCULTISMO 4d20+10 | DESLOCAMENTO 9m 6","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo","teste":"1d20+5","dano":"1d4+1 impacto"}],"destaques":[]},{"tipo":"Livre","nome":"Brilho Enlouquecedor","ataques":[],"destaques":["Dano 1d6 mental","Vontade DT 14","Sucesso: metade","Alcance médio","1×/rodada"]},{"tipo":"Traço","nome":"Fortalecimento Paranormal","ataques":[],"destaques":["Dano 2d4 Conhecimento"]},{"tipo":"Traço","nome":"Existido","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-60', 'Lembrado', $f${"fonte":"Livro de regras","pagina":241,"elemento":"Conhecimento","vd":100,"tamanho":"Médio","presenca":"DT 20 · 4d6 mental · NEX 45%+ é imune","sentidos":"PERCEPÇÃO 2d20+10 Percepção às cegas INICIATIVA 2d20+10","defesa":"22","fortitude":"2d20+5","reflexos":"2d20","vontade":"2d20+10","pv":"180","machucado":"90","imunidades":"","resistencias":"Balístico, corte e impacto 10, Conhecimento 20","vulnerabilidades":"Sangue","atributos":{"AGI":"2","FOR":"2","INT":"4","PRE":"2","VIG":"2"},"deslocamento":"9m","pericias":"CIÊNCIAS 4d20+10 OCULTISMO 4d20+10 | DESLOCAMENTO 9m 6","acoes":[{"tipo":"Traço","nome":"Aura Manifestada","ataques":[],"destaques":["Alcance curto"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo x2","teste":"2d20+5","dano":"2d4+7 impacto"}],"destaques":[]},{"tipo":"Padrão","nome":"Expandir Aura","ataques":[],"destaques":["Dano 6d6 mental","Vontade DT 20","Sucesso: metade","Alcance curto"]}],"extra":[]}$f$),
('oprpg-62', 'Estrangeiro', $f${"fonte":"Livro de regras","pagina":243,"elemento":"Conhecimento","vd":340,"tamanho":"Grande","presenca":"DT 40 · 10d6 mental · NEX 99%+ é imune","sentidos":"PERCEPÇÃO 5d20+25 Percepção às cegas INICIATIVA 3d20+20","defesa":"50","fortitude":"3d20+15","reflexos":"3d20+20","vontade":"5d20+25","pv":"750","machucado":"375","imunidades":"Dano","resistencias":"","vulnerabilidades":"Sangue","atributos":{"AGI":"3","FOR":"5","INT":"5","PRE":"5","VIG":"3"},"deslocamento":"15m","pericias":"CIÊNCIA 5d20+20 OCULTISMO 5d20+20 FURTIVIDADE 3d20+20 | DESLOCAMENTO Voo 15m 10","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Toque Sutil","alcance":"Corpo a corpo x3","teste":"5d20+35","dano":"4d8+10 Conhecimento"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Rajada Psíquica","alcance":"Distância x2  EXTREMO","teste":"5d20+35","dano":"4d10+20 Conhecimento"}],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Comandar","ataques":[],"destaques":["Vontade DT 35","Alcance curto"]},{"tipo":"Livre","nome":"Apagar Memória","ataques":[],"destaques":["Rola 1d4"]},{"tipo":"Livre","nome":"Oblívio","ataques":[],"destaques":["Dano 6d6 mental","Vontade DT 30"]},{"tipo":"Completa","nome":"Incubar","ataques":[],"destaques":["Dano 1d6 mental"]}],"extra":[]}$f$),
('oprpg-63', 'Ocioso', $f${"fonte":"Livro de regras","pagina":244,"elemento":"Conhecimento","vd":260,"tamanho":"Grande","presenca":"DT 35 · 8d6 mental · NEX 80%+ é imune","sentidos":"PERCEPÇÃO 5d20+15 Percepção INICIATIVA 1d20 às cegas","defesa":"37","fortitude":"3d20+15","reflexos":"1d20","vontade":"5d20+20","pv":"390","machucado":"195","imunidades":"","resistencias":"Balístico, corte, impacto e Conhecimento 20","vulnerabilidades":"Sangue","atributos":{"AGI":"1","FOR":"5","INT":"1","PRE":"5","VIG":"3"},"deslocamento":"0m","pericias":"","acoes":[{"tipo":"Traço","nome":"Sempre Presente","ataques":[],"destaques":[]},{"tipo":"Reação","nome":"Retaliação","ataques":[],"destaques":["Rola 4d10+20","Teste 5d20+30"]},{"tipo":"Livre","nome":"Permanecer Próximo","ataques":[],"destaques":["1×/rodada"]},{"tipo":"Completa","nome":"Aterrorizar","ataques":[],"destaques":["Dano 4d10+10 mental"]},{"tipo":"Traço","nome":"Ocioso","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-65', 'Parasita de Culpa', $f${"fonte":"Livro de regras","pagina":246,"elemento":"Conhecimento","vd":60,"tamanho":"Médio","presenca":"DT 20 · 2d6 mental · NEX 35%+ é imune","sentidos":"PERCEPÇÃO 4d20 Percepção às cegas INICIATIVA 1d20","defesa":"15","fortitude":"1d20+10","reflexos":"2d20+10","vontade":"4d20+10","pv":"90","machucado":"45","imunidades":"Dano (exceto causado pelo hospedeiro)","resistencias":"","vulnerabilidades":"","atributos":{"AGI":"2","FOR":"0","INT":"4","PRE":"4","VIG":"1"},"deslocamento":"6m","pericias":"","acoes":[{"tipo":"Traço","nome":"Devorar Culpa","ataques":[],"destaques":["Alcance médio"]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo","teste":"1d20","dano":"1d4 impacto"}],"destaques":[]},{"tipo":"Completa","nome":"Fixar","ataques":[],"destaques":[]},{"tipo":"Completa","nome":"Atormentar","ataques":[],"destaques":["Dano 2d6 mental","Vontade DT 20","Sucesso: metade","Inconsciente"]},{"tipo":"Completa","nome":"Cópias Do Hospedeiro","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-67', 'Rastejador Sombrio', $f${"fonte":"Livro de regras","pagina":248,"elemento":"Conhecimento","vd":180,"tamanho":"Médio","presenca":"DT 25 · 6d6 mental · NEX 60%+ é imune","sentidos":"PERCEPÇÃO 3d20+15 Percepção às cegas INICIATIVA 4d20+15","defesa":"41","fortitude":"3d20+15","reflexos":"4d20+15","vontade":"3d20+10","pv":"330","machucado":"165","imunidades":"","resistencias":"Balístico, corte e impacto 10, Conhecimento 20","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"3","INT":"3","PRE":"3","VIG":"3"},"deslocamento":"12m","pericias":"FURTIVIDADE 4d20+15 OCULTISMO 3d20+15 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Traço","nome":"Vulnerabilidade A Luz","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Toque Da Dor","alcance":"Corpo a corpo x3","teste":"4d20+20","dano":"4d8+5 Conhecimento"}],"destaques":[]},{"tipo":"Livre","nome":"Desespero","ataques":[],"destaques":["Vontade DT 25"]},{"tipo":"Livre","nome":"Rastejar","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Tentáculos Das Sombras","ataques":[],"destaques":["Dano 4d6 mental","Reflexos DT 28","Alcance médio","Agarrado"]}],"extra":[]}$f$),
('oprpg-69', 'Silhueta', $f${"fonte":"Livro de regras","pagina":250,"elemento":"Conhecimento","vd":360,"tamanho":"Médio","presenca":"DT 40 · 8d8 mental","sentidos":"PERCEPÇÃO 5d20+25 Percepção às cegas INICIATIVA 4d20+20","defesa":"55","fortitude":"4d20+20","reflexos":"4d20+20","vontade":"5d20+25","pv":"500","machucado":"250","imunidades":"Condições de paralisia, efeitos e dano de Conhecimento, manobras de combate","resistencias":"Dano 30","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"4","INT":"5","PRE":"5","VIG":"4"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Aura Tangível","ataques":[],"destaques":["Dano 20d12 Conhecimento","Fortitude DT 42","Sucesso: metade"]},{"tipo":"Traço","nome":"Conhecimento Verdadeiro","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Reescrever A Realidade","ataques":[],"destaques":["Alcance curto"]},{"tipo":"Padrão","nome":"Toque Devastador","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-70', 'Vulto', $f${"fonte":"Livro de regras","pagina":251,"elemento":"Conhecimento","vd":40,"tamanho":"Médio","presenca":"DT 15 · 3d6 mental · NEX 30%+ é imune","sentidos":"PERCEPÇÃO 2d20+5 Percepção às cegas INICIATIVA 4d20+5","defesa":"19","fortitude":"1d20","reflexos":"4d20+5","vontade":"2d20+5","pv":"60","machucado":"30","imunidades":"","resistencias":"Balístico, corte e perfuração 5, Conhecimento 10","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"2","INT":"2","PRE":"2","VIG":"1"},"deslocamento":"12m","pericias":"FURTIVIDADE 4d20+10 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Traço","nome":"Aura Tangível","ataques":[],"destaques":["Dano 2d6 Conhecimento"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Toque Macabro","alcance":"Corpo a corpo x2","teste":"4d20+10","dano":"2d6 Conhecimento"}],"destaques":[]},{"tipo":"Completa","nome":"Plantar Paranoia","ataques":[],"destaques":["Vontade DT 15","Alcance médio","Abalado","Apavorado"]}],"extra":[]}$f$),
('oprpg-73', 'Máscara do Desespero', $f${"fonte":"Livro de regras","pagina":254,"elemento":"Conhecimento","vd":400,"tamanho":"Minúsculo","presenca":"DT 45 · 10d8 mental","sentidos":"PERCEPÇÃO 6d20+35 Percepção às cegas INICIATIVA 4d20+25","defesa":"55","fortitude":"5d20+35","reflexos":"4d20+25","vontade":"6d20+35","pv":"1200","machucado":"600","imunidades":"Condições, dano","resistencias":"","vulnerabilidades":"Sangue","atributos":{"AGI":"4","FOR":"4","INT":"6","PRE":"6","VIG":"5"},"deslocamento":"12m","pericias":"CIÊNCIA 6d20+35 OCULTISMO 6d20+35 RELIGIÃO 6d20+35 | DESLOCAMENTO Voo 12m 8","acoes":[{"tipo":"Traço","nome":"Destronar O Anfitrião","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Conjuração Verdadeira","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Onipresença","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Reescrever Realidade","ataques":[],"destaques":["Dano 10d6 Conhecimento","Dano 10d6 mental","DT 45","Vontade DT 45","Alcance médio","Morrendo"]}],"extra":[]}$f$),
('oprpg-76', 'Anárquico', $f${"fonte":"Livro de regras","pagina":257,"elemento":"Energia","vd":20,"tamanho":"Médio","presenca":"DT 14 · 2d6 mental · NEX 25%+ é imune","sentidos":"PERCEPÇÃO –2d20 Visão no escuro INICIATIVA 3d20+5","defesa":"21","fortitude":"1d20","reflexos":"3d20+10","vontade":"–2d20","pv":"30","machucado":"15","imunidades":"","resistencias":"Energia 5","vulnerabilidades":"Conhecimento","atributos":{"AGI":"3","FOR":"2","INT":"0","PRE":"0","VIG":"1"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Comportamento Errático","ataques":[],"destaques":["Rola 1d6","Dano 2d8 Energia","Dano 2d6 Energia","Dano 1d6","Fortitude DT 14","Reflexos DT 14","Sucesso: metade","Alcance médio","Alcance curto","Atordoado","Desprevenido"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada Errática","alcance":"Corpo a corpo","teste":"2d20+5","dano":"2d12 impacto"}],"destaques":[]}],"extra":[]}$f$),
('oprpg-78', 'Anárquico Descontrolado', $f${"fonte":"Livro de regras","pagina":259,"elemento":"Energia","vd":120,"tamanho":"Médio","presenca":"DT 21 · 4d6 mental · NEX 50%+ é imune","sentidos":"PERCEPÇÃO 2d20+5 Visão no escuro INICIATIVA 4d20+10","defesa":"28","fortitude":"3d20+10","reflexos":"4d20+10","vontade":"2d20+5","pv":"120","machucado":"60","imunidades":"","resistencias":"Balístico, corte e perfuração 10, Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"4","FOR":"3","INT":"2","PRE":"2","VIG":"3"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada Energética","alcance":"Corpo a corpo x2","teste":"4d20+15","dano":"4d12 impacto"}],"destaques":[]},{"tipo":"Livre","nome":"Aceleração","ataques":[],"destaques":["Dano 4d12 Energia"]},{"tipo":"Movimento","nome":"Autodestruição","ataques":[],"destaques":["Dano 8d12 Energia","Reflexos DT 25","Sucesso: metade","Alcance curto"]}],"extra":[]}$f$),
('oprpg-80', 'Anomalia', $f${"fonte":"Livro de regras","pagina":261,"elemento":"Energia","vd":380,"tamanho":"Médio","presenca":"DT 45 · 9d8 mental","sentidos":"PERCEPÇÃO — Visão no escuro INICIATIVA —","defesa":"—","fortitude":"5d20+15","reflexos":"5d20+15","vontade":"5d20+15","pv":"1000","machucado":"500","imunidades":"Dano e todas as condições","resistencias":"","vulnerabilidades":"Conhecimento","atributos":{"AGI":"–","FOR":"–","INT":"5","PRE":"5","VIG":"–"},"deslocamento":"0m","pericias":"","acoes":[{"tipo":"Traço","nome":"Imaterial","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Existência Impossível","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Romper Consciência","ataques":[],"destaques":["Dano 10d6 mental","Vontade DT 41","Sucesso: metade"]},{"tipo":"Livre","nome":"Manipular Ondas Da Existência","ataques":[],"destaques":["Dano 2d12 Energia","Reflexos DT 30","Sucesso: metade","Alcance médio"]},{"tipo":"Completa","nome":"Manifestar O Impossível","ataques":[],"destaques":["Rola 2d4","Alcance curto"]}],"extra":[]}$f$),
('oprpg-82', 'Anomiático', $f${"fonte":"Livro de regras","pagina":263,"elemento":"Energia","vd":240,"tamanho":"Médio","presenca":"DT 30 · 6d8 mental · NEX 75%+ é imune","sentidos":"PERCEPÇÃO 4d20+10 Visão no escuro INICIATIVA 5d20+15","defesa":"41","fortitude":"3d20+10","reflexos":"5d20+20","vontade":"4d20+15","pv":"600","machucado":"300","imunidades":"","resistencias":"Balístico, corte e perfuração 10, Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"5","FOR":"3","INT":"1","PRE":"4","VIG":"3"},"deslocamento":"18m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garra Desintegradora","alcance":"Corpo a corpo x2","teste":"5d20+30","dano":"4d12+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Comportamento Errático","ataques":[],"destaques":["Rola 1d6","Rola 4d12+20","Rola 6d12+20","Rola 8d12+20","Dano 10d12+20 Energia","Reflexos DT 30","Sucesso: metade","Alcance médio","Alcance curto","Desprevenido"]}],"extra":[]}$f$),
('oprpg-84', 'Ciborgue', $f${"fonte":"Livro de regras","pagina":265,"elemento":"Energia","vd":80,"tamanho":"Grande","presenca":"DT 15 · 2d6 mental · NEX 40%+ é imune","sentidos":"PERCEPÇÃO 2d20+5 Visão no escuro INICIATIVA 2d20+10","defesa":"25","fortitude":"3d20+10","reflexos":"3d20+5","vontade":"2d20","pv":"160","machucado":"80","imunidades":"Condições de paralisia","resistencias":"Balístico, corte e perfuração 10, Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"3","FOR":"3","INT":"2","PRE":"2","VIG":"3"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Estado De Combate","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Regeneração Energética","ataques":[],"destaques":["Recupera 20 PV"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Braço Laminado","alcance":"Corpo a corpo x2","teste":"3d20+10","dano":"1d12+10 corte"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Punho Energizado","alcance":"Corpo a corpo","teste":"3d20+10","dano":"2d8+10 impacto"}],"destaques":[]},{"tipo":"Completa","nome":"Investida Energética","ataques":[],"destaques":["Dano 2d8","Rola 4d8+10","Fortitude DT 20"]},{"tipo":"Padrão","nome":"Agredir (Gama)","ataques":[{"nome":"Canhão","alcance":"Distância longo","teste":"3d20+10","dano":"4d12+5 Energia"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Raio Energético","alcance":"Distância médio","teste":"3d20+10","dano":"1d12+5 Energia"}],"destaques":[]},{"tipo":"Movimento","nome":"Criar Barreira","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Reiniciar","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Desorientar","ataques":[],"destaques":["Vontade DT 20","Alquebrado","Atordoado"]}],"extra":[]}$f$),
('oprpg-86', 'Infecticídio', $f${"fonte":"Livro de regras","pagina":267,"elemento":"Energia","vd":280,"tamanho":"Enorme","presenca":"DT 35 · 8d6 mental · NEX 85%+ é imune","sentidos":"PERCEPÇÃO 1d20+10 Visão no escuro INICIATIVA 3d20+15","defesa":"25","fortitude":"5d20+20","reflexos":"3d20","vontade":"1d20+15","pv":"600","machucado":"300","imunidades":"","resistencias":"Balístico, corte, perfuração e Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"3","FOR":"5","INT":"1","PRE":"1","VIG":"5"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Horda","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancadas Infectadas","alcance":"Corpo a corpo x3","teste":"5d20+30","dano":"4d12+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Infecção","ataques":[],"destaques":["Fortitude DT 30"]},{"tipo":"Reação","nome":"Consumação Insidiosa","ataques":[],"destaques":[]},{"tipo":"Completa","nome":"Atropelar","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-87', 'Perturbado de Energia', $f${"fonte":"Livro de regras","pagina":268,"elemento":"Energia","vd":40,"tamanho":"Médio","presenca":"DT 15 · 2d8 mental · NEX 30%+ é imune","sentidos":"PERCEPÇÃO –2d20 Visão no escuro INICIATIVA 4d20+10","defesa":"19","fortitude":"–2d20","reflexos":"4d20+10","vontade":"–2d20","pv":"60","machucado":"30","imunidades":"","resistencias":"Balístico, corte e perfuração 5, Energia 10","vulnerabilidades":"Conhecimento","atributos":{"AGI":"4","FOR":"1","INT":"0","PRE":"0","VIG":"0"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Toque Plasmático","alcance":"Corpo a corpo x2","teste":"4d20+10","dano":"2d12 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Implantar Confusão","ataques":[],"destaques":["Dano 2d8 mental","Vontade DT 15","Sucesso: metade","1×/rodada","Vulnerável"]}],"extra":[]}$f$),
('oprpg-88', 'Sukkalgir', $f${"fonte":"Livro de regras","pagina":269,"elemento":"Energia","vd":160,"tamanho":"Médio","presenca":"DT 25 · 4d8 mental · NEX 55%+ é imune","sentidos":"PERCEPÇÃO 3d20+10 Visão no escuro INICIATIVA 3d20+10","defesa":"34","fortitude":"2d20+5","reflexos":"3d20+10","vontade":"3d20+15","pv":"220","machucado":"110","imunidades":"Dano balístico, de corte e de perfuração","resistencias":"Impacto e Energia 10","vulnerabilidades":"Conhecimento","atributos":{"AGI":"3","FOR":"2","INT":"3","PRE":"3","VIG":"2"},"deslocamento":"18m","pericias":"","acoes":[{"tipo":"Traço","nome":"Aura Desesperada","ataques":[],"destaques":["Dano 2d12 mental","Vontade DT 25","Sucesso: metade","Alcance curto"]},{"tipo":"Traço","nome":"Espírito Plasmático","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida Do Outro Lado","alcance":"Corpo a corpo x2","teste":"3d20+15","dano":"2d12 mental"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrão","ataques":[],"destaques":["Teste 3d20+15"]},{"tipo":"Completa","nome":"Grito De Desespero","ataques":[],"destaques":["Dano 3d12 mental","Vontade DT 20","Sucesso: metade","Alcance médio"]},{"tipo":"Traço","nome":"Sukkalgir","ataques":[],"destaques":[]}],"extra":[]}$f$),
('oprpg-90', 'Telopsia', $f${"fonte":"Livro de regras","pagina":271,"elemento":"Energia","vd":340,"tamanho":"Médio","presenca":"DT 40 · 10d6 mental · NEX 99%+ é imune","sentidos":"PERCEPÇÃO 5d20+25 Visão no escuro INICIATIVA 4d20+20","defesa":"48","fortitude":"2d20+15","reflexos":"4d20+20","vontade":"5d20+25","pv":"560","machucado":"280","imunidades":"Condições de paralisia","resistencias":"Balístico, corte, perfuração e Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"4","FOR":"2","INT":"3","PRE":"5","VIG":"2"},"deslocamento":"12m","pericias":"FURTIVIDADE 4d20+20 | DESLOCAMENTO 12m 8","acoes":[{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Toque Desintegrador","alcance":"Corpo a corpo x3","teste":"4d20+35","dano":"6d12+30 Energia"}],"destaques":[]},{"tipo":"Movimento","nome":"Viajar Pela Tela","ataques":[],"destaques":["Alcance longo"]},{"tipo":"Padrão","nome":"Tela Zumbificadora","ataques":[],"destaques":["Dano 6d6 mental","Vontade DT 30","Sucesso: metade","Alcance médio","Confuso","Fascinado"]},{"tipo":"Completa","nome":"Prender Na Tela","ataques":[],"destaques":["Dano 2d12 mental","Fortitude DT 30","Alcance curto","Paralisado"]}],"extra":[]}$f$),
('oprpg-92', 'Tempestuoso', $f${"fonte":"Livro de regras","pagina":273,"elemento":"Energia","vd":360,"tamanho":"Médio","presenca":"DT 40 · 8d8 mental","sentidos":"PERCEPÇÃO 5d20+20 Visão no escuro INICIATIVA 4d20+25","defesa":"56","fortitude":"4d20+20","reflexos":"5d20+30","vontade":"5d20+25","pv":"950","machucado":"475","imunidades":"Condições de paralisia","resistencias":"Balístico, corte, perfuração e Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"5","FOR":"4","INT":"2","PRE":"5","VIG":"4"},"deslocamento":"24m","pericias":"","acoes":[{"tipo":"Traço","nome":"Aura Radioativa","ataques":[],"destaques":["Dano 2d20+20 Energia","Fortitude DT 40","Sucesso: metade","Alcance curto"]},{"tipo":"Traço","nome":"Espectro Radioativo","ataques":[],"destaques":["Alcance curto"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras Radioativas","alcance":"Corpo a corpo x2*","teste":"5d20+40","dano":"4d20+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Raio De Energia Radioativa","ataques":[],"destaques":["Dano 4d20+20 Energia","Reflexos DT 40","Sucesso: metade","Alcance médio"]},{"tipo":"Completa","nome":"Expandir Em Radiação","ataques":[],"destaques":["Dano 10d20+20 Energia","Reflexos DT 40","Sucesso: metade","Alcance longo"]}],"extra":[]}$f$),
('oprpg-93', 'Viajante', $f${"fonte":"Livro de regras","pagina":274,"elemento":"Energia","vd":200,"tamanho":"Médio","presenca":"NEX 60% · DT 20 · 6d6 mental","sentidos":"PERCEPÇÃO 4d20+15 Visão no escuro INICIATIVA 4d20+15","defesa":"34","fortitude":"2d20+10","reflexos":"4d20+15","vontade":"4d20+15","pv":"360","machucado":"180","imunidades":"","resistencias":"Balístico, corte e perfuração 10, Energia 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"4","FOR":"2","INT":"3","PRE":"4","VIG":"2"},"deslocamento":"9m","pericias":"","acoes":[{"tipo":"Traço","nome":"Invisibilidade Permanente","ataques":[],"destaques":["Desprevenido"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo x2","teste":"4d20+15","dano":"2d12+10 impacto"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrão","ataques":[],"destaques":["Teste 4d20+15"]},{"tipo":"Completa","nome":"Devorar Memória","ataques":[],"destaques":["Dano 4d12 mental","Rola 1d12","Vontade DT 29","Sucesso: metade"]}],"extra":[]}$f$),
('oprpg-97', 'Anfitrião', $f${"fonte":"Livro de regras","pagina":278,"elemento":"Energia","vd":400,"tamanho":"Médio","presenca":"DT 45 · 10d8 mental","sentidos":"PERCEPÇÃO 6d20+25 Visão no escuro INICIATIVA 7d20+35","defesa":"59","fortitude":"5d20+25","reflexos":"7d20+35","vontade":"6d20+25","pv":"01413","machucado":"706","imunidades":"Condições de paralisia, dano, dano e efeitos de Energia","resistencias":"","vulnerabilidades":"Conhecimento","atributos":{"AGI":"7","FOR":"5","INT":"6","PRE":"6","VIG":"5"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Transformar A Morte","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":["Dano 2d10 mental","Rola 1d6","Dano 4d10 mental","Dano 4d20 Energia","Alcance longo"]},{"tipo":"Padrão","nome":"Teatro (Amphitruo)","ataques":[],"destaques":["Dano 10d6 mental","DT 35","Vontade DT 45"]},{"tipo":"Padrão","nome":"Queimar (Aeneas)","ataques":[],"destaques":["Dano 10d6+20 Energia","Reflexos DT 45","Sucesso: metade","Alcance médio"]},{"tipo":"Padrão","nome":"Agredir (Liber)","ataques":[{"nome":"Corte Caótico","alcance":"Corpo a corpo","teste":"7d20+45","dano":"3d12+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Romance Forçado (Liber)","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir (Plautus)","ataques":[{"nome":"Lança E Adaga","alcance":"Corpo a corpo x2","teste":"7d20+45","dano":"2d12+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Eu Sou O Caos (Plautus)","ataques":[],"destaques":["Dano 4d12 Energia","Desprevenido"]},{"tipo":"Padrão","nome":"Agredir (Silenus)","ataques":[{"nome":"Corte De Água","alcance":"Corpo a corpo","teste":"7d20+45","dano":"5d12+20 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Afogamento (Silenus)","ataques":[],"destaques":["Fortitude DT 35","Asfixiado"]},{"tipo":"Movimento","nome":"Teletransporte","ataques":[],"destaques":["Alcance médio"]}],"extra":[]}$f$),
('oprpg-101', 'Degolificada', $f${"fonte":"Livro de regras","pagina":282,"elemento":"Energia","vd":320,"tamanho":"Médio","presenca":"DT 40 · 9d6 mental · NEX 95%+ é imune","sentidos":"PERCEPÇÃO 4d20+15 Percepção às cegas INICIATIVA 3d20","defesa":"45","fortitude":"4d20+20","reflexos":"3d20+15","vontade":"4d20+25","pv":"850","machucado":"425","imunidades":"Dano","resistencias":"","vulnerabilidades":"","atributos":{"AGI":"3","FOR":"5","INT":"3","PRE":"4","VIG":"4"},"deslocamento":"6m","pericias":"","acoes":[{"tipo":"Traço","nome":"Criatura Do Medo","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Enigma De Medo","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pancada","alcance":"Corpo a corpo x2","teste":"5d20+35","dano":"8d8+20 impacto"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrar E Estrangular","ataques":[],"destaques":["Teste 5d20+35","Agarrado","Asfixiado"]},{"tipo":"Livre","nome":"Grito Rasgado","ataques":[],"destaques":["Dano 4d10+10 mental","Rola 1d4","Vontade DT 35","Sucesso: metade","Alcance médio","1×/cena"]},{"tipo":"Movimento","nome":"Desfiguramento Capilar","ataques":[],"destaques":["Dano 10d6+20 perfuração","Dano 6d10 mental","Fortitude DT 35","Vontade DT 35","Sucesso: metade","Agarrado"]}],"extra":[{"titulo":"Metamorfose: Sangue (devoradora)","texto":"Se matar um alvo e o mantiver agarrado até o próximo turno. Ganha mordida 5d20+35, 10d10+20 Sangue, e resistência a Sangue 20."},{"titulo":"Metamorfose: Morte (decrépita)","texto":"Após 3 erros seguidos em ataques contra ela. Deslocamento 12m, resistência a Morte 20; ação de movimento para agarrar em alcance curto (Reflexos DT 35 evita)."},{"titulo":"Metamorfose: Energia (conturbada)","texto":"Se enlouquecer um alvo. Atravessa paredes, ignora cobertura, dano vira Energia, resistência a Energia 20."},{"titulo":"Metamorfose: Conhecimento (gnóstica)","texto":"Se errarem a resposta do enigma. No fim de cada turno dela, o alvo visível mais próximo sofre 4d6 mental e fica atordoado até o fim do próprio próximo turno (Vontade DT 35: metade e evita a condição)."}]}$f$),
('sah-2', 'Sepultado', $f${"fonte":"Sobrevivendo ao Horror","pagina":127,"elemento":"Morte","vd":20,"tamanho":"Médio","presenca":"DT 15 · 2d4 mental · NEX 25%+ é imune","sentidos":"Percepção 1d20 | Iniciativa 1d20 PERCEPÇÃO ÀS CEGAS","defesa":"16","fortitude":"3d20+5","reflexos":"1d20","vontade":"1d20","pv":"50","machucado":"25","imunidades":"","resistencias":"Balístico, corte, impacto e perfuração 5, Morte 10","vulnerabilidades":"Energia","atributos":{"AGI":"1","FOR":"3","INT":"0","PRE":"1","VIG":"3"},"deslocamento":"9m","pericias":"Furtividade 1d20+10","acoes":[{"tipo":"Traço","nome":"Membros Longos","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Parte Do Cenário","ataques":[],"destaques":["DT 20"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Dedos Ósseos","alcance":"Corpo a corpo x3","teste":"3d20+5","dano":"1d6+5 corte"}],"destaques":[]},{"tipo":"Livre","nome":"Agarrão","ataques":[],"destaques":["Teste 3d20+5"]},{"tipo":"Padrão","nome":"Bater Desesperado","ataques":[],"destaques":["Vontade DT 14","Abalado","Atordoado"]},{"tipo":"Completa","nome":"Tragar","ataques":[],"destaques":["Dano 2d4 mental","Vontade DT 14","Sucesso: metade","Agarrado","Imóvel"]}],"extra":[]}$f$),
('sah-4', 'Mescla', $f${"fonte":"Sobrevivendo ao Horror","pagina":129,"elemento":"Sangue","vd":60,"tamanho":"Grande","presenca":"DT 20 · 3d6 mental · NEX 35%+ é imune","sentidos":"Percepção 1d20+5 | Iniciativa 3d20+10 FARO, PERCEPÇÃO ÀS CEGAS (ALCANCE LONGO)","defesa":"21","fortitude":"2d20+5","reflexos":"3d20+10","vontade":"1d20+5","pv":"100","machucado":"50","imunidades":"Químico","resistencias":"Balístico, corte, perfuração 10, Sangue 20","vulnerabilidades":"Morte, fogo e frio","atributos":{"AGI":"3","FOR":"3","INT":"1","PRE":"1","VIG":"2"},"deslocamento":"12m","pericias":"Acrobacia 3d20+10, Atletismo 3d20+10, Furtividade 3d20+8","acoes":[{"tipo":"Traço","nome":"Fluidos Repugnantes","ataques":[],"destaques":["Fortitude DT 20","Alcance curto","Enjoado"]},{"tipo":"Traço","nome":"Percepção Multifacetada","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"3d20+10","dano":"2d6+5 corte"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Cuspe Ácido","alcance":"Distância curto","teste":"3d20+10","dano":"3d12 Sangue"}],"destaques":[]},{"tipo":"Livre","nome":"Vomitar Ácido","ataques":[],"destaques":["Dano 1d12 Sangue"]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 3d20+12"]},{"tipo":"Completa","nome":"Camuflagem Sobrenatural","ataques":[],"destaques":["Imóvel"]},{"tipo":"Completa","nome":"Incubar Ovos","ataques":[],"destaques":["Rola 1d4","Fortitude DT 5","Teste 3d20+10"]},{"tipo":"Completa","nome":"Investida Insectoide","ataques":[],"destaques":["Alcance médio"]}],"extra":[]}$f$),
('sah-8', 'Espectro Inesquecido', $f${"fonte":"Sobrevivendo ao Horror","pagina":133,"elemento":"Energia","vd":220,"tamanho":"Média","presenca":"DT 35 · 6d8 mental · NEX 75%+ é imune","sentidos":"Percepção 3d20+15 | Iniciativa 3d20+5 PERCEPÇÃO ÀS CEGAS, VISÃO NO ESCURO","defesa":"27","fortitude":"3d20+5","reflexos":"3d20+15","vontade":"4d20+15","pv":"340","machucado":"170","imunidades":"","resistencias":"Balístico, corte, impacto, perfuração, Conhecimento e Morte 15, Energia 25","vulnerabilidades":"Conhecimento","atributos":{"AGI":"2","FOR":"1","INT":"3","PRE":"3","VIG":"2"},"deslocamento":"9m","pericias":"Atletismo 1d20+5, Ciências 3d20+10, Furtividade 2d20+10, Intimidação 3d20+5, Intuição 3d20+10, Investigação 3d20+10, Medicina 3d20+10, Percepção 3d20+10 PONTOS DE ESFORÇO 66","acoes":[{"tipo":"Traço","nome":"Balística Avançada","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Lâmina Espectral","alcance":"Corpo a corpo","teste":"2d20+10","dano":"1d4+31 Energia"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Pistola Sinalizadora Espectral","alcance":"Distância curto","teste":"3d20+15","dano":"2d6+32 Energia"}],"destaques":[]},{"tipo":"Livre","nome":"Conhecimento Aplicado","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Eclético","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Investigação Científica","ataques":[],"destaques":["1×/cena"]},{"tipo":"Livre","nome":"Na Trilha Certa","ataques":[],"destaques":[]},{"tipo":"Livre","nome":"Pensamento Ágil","ataques":[],"destaques":["1×/rodada"]},{"tipo":"Livre","nome":"Perito","ataques":[],"destaques":["Rola 1d6","Rola 1d8","Rola 1d10"]},{"tipo":"Padrão","nome":"Equipe De Trauma","ataques":[],"destaques":["Morrendo"]},{"tipo":"Padrão","nome":"Paramédico","ataques":[],"destaques":["Rola 2d10","Rola 3d10"]},{"tipo":"Completa","nome":"Aterrorizar","ataques":[],"destaques":["Dano 2d8 mental","Vontade DT 15","Sucesso: metade","Alcance curto"]}],"extra":[{"titulo":"Ficha variável","texto":"Esta é a ficha de exemplo (NEX 55%). Ajuste conforme o personagem de origem (Tabela 3.1)."}]}$f$),
('sah-10', 'Derretido', $f${"fonte":"Sobrevivendo ao Horror","pagina":135,"elemento":"Sangue","vd":80,"tamanho":"Enorme","presenca":"DT 20 · 4d6 mental · NEX 40%+ é imune","sentidos":"Percepção 1d20+5 | Iniciativa 1d20+5 PERCEPÇÃO ÀS CEGAS","defesa":"23","fortitude":"4d20+10","reflexos":"1d20+5","vontade":"1d20+5","pv":"140","machucado":"70","imunidades":"Balístico, corte, impacto e perfuração","resistencias":"Sangue 20","vulnerabilidades":"Morte, fogo e químico","atributos":{"AGI":"1","FOR":"4","INT":"0","PRE":"1","VIG":"4"},"deslocamento":"9m","pericias":"Enganação 1d20, Furtividade 1d20","acoes":[{"tipo":"Traço","nome":"Amorfo","ataques":[],"destaques":["Lento"]},{"tipo":"Traço","nome":"Liberdade De Espaço","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Matéria Nociva","ataques":[],"destaques":["Dano 6d6 Sangue","Fortitude DT 20","Sucesso: metade","1×/rodada","Enjoado","Lento"]},{"tipo":"Padrão","nome":"Arrastar Repulsivo","ataques":[],"destaques":["Dano 4d6 Sangue","Atletismo DT 20","Caído"]},{"tipo":"Padrão","nome":"Rastro Corrosivo","ataques":[],"destaques":["Dano 1d6 ácido","1×/rodada"]},{"tipo":"Padrão","nome":"Simular Corpo","ataques":[],"destaques":[]},{"tipo":"Completa","nome":"Consumir","ataques":[],"destaques":["Recupera 20 PV","Inconsciente","Morrendo"]},{"tipo":"Completa","nome":"Deslizar Nojento","ataques":[],"destaques":[]}],"extra":[]}$f$),
('sah-12', 'O Uivar', $f${"fonte":"Sobrevivendo ao Horror","pagina":137,"elemento":"Energia","vd":100,"tamanho":"Média","presenca":"DT 20 · 4d6 mental · NEX 45%+ é imune","sentidos":"Percepção 3d20+10 | Iniciativa 3d20+10 PERCEPÇÃO ÀS CEGAS","defesa":"20","fortitude":"1d20+5","reflexos":"3d20+10","vontade":"3d20+10","pv":"100","machucado":"50","imunidades":"Dano","resistencias":"","vulnerabilidades":"","atributos":{"AGI":"3","FOR":"-","INT":"3","PRE":"3","VIG":"1"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Alterações Climáticas","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Vibrações Térmicas","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Granizo Perfurante","ataques":[],"destaques":["Dano 2d8 perfuração","Reflexos DT 20","Sucesso: metade"]},{"tipo":"Padrão","nome":"Congelar","ataques":[],"destaques":["Dano 2d8 frio","Fortitude DT 20","Sucesso: metade"]},{"tipo":"Padrão","nome":"Beijo Gélido","ataques":[],"destaques":["Dano 6d6 Energia","Dano 6d6 mental","Fortitude DT 20","Vontade DT 20","Sucesso: metade","Recupera 20 PV","Lento","Morrendo","Petrificado"]}],"extra":[]}$f$),
('sah-15', 'Melancolia', $f${"fonte":"Sobrevivendo ao Horror","pagina":140,"elemento":"Conhecimento","vd":140,"tamanho":"Minúscula","presenca":"DT 25 · 4d8 mental · NEX 50%+ é imune","sentidos":"Percepção 3d20+5 | Iniciativa 4d20+5 VISÃO NO ESCURO","defesa":"29","fortitude":"1d20+5","reflexos":"4d20+5","vontade":"3d20+5","pv":"200","machucado":"100","imunidades":"Dano","resistencias":"","vulnerabilidades":"","atributos":{"AGI":"4","FOR":"-","INT":"4","PRE":"3","VIG":"1"},"deslocamento":"9m","pericias":"Furtividade 4d20+5","acoes":[{"tipo":"Traço","nome":"Parasita Invisível","ataques":[],"destaques":["Vontade DT 25"]},{"tipo":"Traço","nome":"Parasitose Melancólica","ataques":[],"destaques":["Vontade DT 25","Vontade DT 30","Vontade DT 35","Vontade DT 40","Abalado","Alquebrado","Esmorecido","Frustrado"]},{"tipo":"Traço","nome":"Parasitas Poderosos","ataques":[],"destaques":["DT 40"]}],"extra":[]}$f$),
('sah-18', 'Quibungo', $f${"fonte":"Sobrevivendo ao Horror","pagina":143,"elemento":"Sangue","vd":160,"tamanho":"Grande","presenca":"DT 25 · 4d8 mental · NEX 55%+ é imune","sentidos":"Percepção 3d20+10 | Iniciativa 4d20+10 FARO, VISÃO NO ESCURO","defesa":"34","fortitude":"4d20+10","reflexos":"4d20+10","vontade":"3d20+5","pv":"320","machucado":"160","imunidades":"","resistencias":"Balístico, impacto, perfuração e Sangue 20","vulnerabilidades":"Morte","atributos":{"AGI":"4","FOR":"4","INT":"1","PRE":"3","VIG":"4"},"deslocamento":"15m","pericias":"Atletismo 4d20+10, Furtividade 4d20+8, Sobrevivência 1d20+20","acoes":[{"tipo":"Traço","nome":"Besta Da Mata","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Regeneração Acelerada","ataques":[],"destaques":["Cura Acelerada 10"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x4","teste":"4d20+20","dano":"2d6+10 corte"},{"nome":"Mordida","alcance":"Corpo a corpo","teste":"4d20+20","dano":"3d12+10 perfuração"}],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 4d20+22"]},{"tipo":"Livre","nome":"Dilacerar","ataques":[],"destaques":["Dano 1d12+10 perfuração","1×/rodada"]},{"tipo":"Reação","nome":"Instintos Bestiais","ataques":[],"destaques":["1×/rodada"]},{"tipo":"Completa","nome":"Bocarra Torturadora","ataques":[],"destaques":["Dano 1d12+10 Sangue","Dano 1d12+10 perfuração","Dano 4d8 mental","Vontade DT 25","Sucesso: metade","Recupera 25 PV","Agarrado","Caído","Inconsciente","Morrendo"]},{"tipo":"Completa","nome":"Investida Brutal","ataques":[],"destaques":[]}],"extra":[]}$f$),
('sah-22', 'Profundo', $f${"fonte":"Sobrevivendo ao Horror","pagina":147,"elemento":"Energia","vd":200,"tamanho":"Enorme","presenca":"DT 30 · 6d6 mental · NEX 65%+ é imune","sentidos":"Percepção 2d20+10 | Iniciativa 4d20+15 PERCEPÇÃO ÀS CEGAS, VISÃO NO ESCURO","defesa":"34","fortitude":"2d20+10","reflexos":"4d20+15","vontade":"2d20+10","pv":"380","machucado":"190","imunidades":"","resistencias":"Balístico, corte, impacto, perfuração, Energia e Sangue 20","vulnerabilidades":"Conhecimento","atributos":{"AGI":"4","FOR":"4","INT":"2","PRE":"2","VIG":"2"},"deslocamento":"6m","pericias":"Furtividade 4d20+10","acoes":[{"tipo":"Traço","nome":"Camuflagem Submersa","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Regeneração Acelerada","ataques":[],"destaques":["Cura Acelerada 20"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Mordida","alcance":"Corpo a corpo","teste":"4d20+25","dano":"4d10+20 perfuração"},{"nome":"Tentáculos","alcance":"Corpo a corpo x6","teste":"4d20+25","dano":"2d10+10 impacto"}],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 4d20+30","Agarrado"]},{"tipo":"Livre","nome":"Mastigar","ataques":[],"destaques":["1×/rodada"]},{"tipo":"Completa","nome":"Engolir","ataques":[],"destaques":["Dano 2d10 Sangue","Dano 2d10 perfuração","Percepção DT 25","Teste 4d20+30","Agarrado","Caído","Cego"]},{"tipo":"Completa","nome":"Onda Energética","ataques":[],"destaques":["Vontade DT 25"]}],"extra":[]}$f$),
('sah-24', 'Memento Mori', $f${"fonte":"Sobrevivendo ao Horror","pagina":149,"elemento":"Morte","vd":260,"tamanho":"Média","presenca":"DT 35 · 8d6 mental · NEX 80%+ é imune","sentidos":"Percepção 3d20+20 | Iniciativa 1d20+15 VISÃO NO ESCURO","defesa":"44","fortitude":"3d20+20","reflexos":"1d20+15","vontade":"3d20+20","pv":"650","machucado":"325","imunidades":"","resistencias":"Balístico, corte, impacto, perfuração e Morte 20","vulnerabilidades":"Energia","atributos":{"AGI":"1","FOR":"1","INT":"3","PRE":"3","VIG":"3"},"deslocamento":"9m","pericias":"Furtividade 1d20+30","acoes":[{"tipo":"Traço","nome":"A Ampulheta Da Morte","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Ininterrupto","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Inevitável Fim","ataques":[],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"5d20+30","dano":"4d10+30 corte"}],"destaques":[]},{"tipo":"Movimento","nome":"Visagem","ataques":[],"destaques":["Alcance extremo"]},{"tipo":"Padrão","nome":"Encarar O Abismo","ataques":[],"destaques":["Dano 4d10+30 Morte","Vontade DT 35","Sucesso: metade","Alcance curto"]},{"tipo":"Padrão","nome":"Revelar A Ampulheta","ataques":[],"destaques":["Dano 8d6 mental","Vontade DT 35","Sucesso: metade"]},{"tipo":"Completa","nome":"Atrair A Ampulheta","ataques":[],"destaques":["Alcance curto"]}],"extra":[]}$f$),
('sah-26', 'Rascunho', $f${"fonte":"Sobrevivendo ao Horror","pagina":151,"elemento":"Conhecimento","vd":300,"tamanho":"Média","presenca":"DT 35 · 7d8 mental · NEX 90%+ é imune","sentidos":"Percepção 5d20+25 | Iniciativa 2d20+15 PERCEPÇÃO ÀS CEGAS, VISÃO NO ESCURO","defesa":"48","fortitude":"5d20+20","reflexos":"2d20+15","vontade":"5d20+25","pv":"750","machucado":"375","imunidades":"","resistencias":"Balístico, corte, impacto, perfuração, Conhecimento e Energia 20","vulnerabilidades":"Sangue","atributos":{"AGI":"2","FOR":"2","INT":"5","PRE":"5","VIG":"2"},"deslocamento":"15m","pericias":"","acoes":[{"tipo":"Traço","nome":"Ele Não Existe","ataques":[],"destaques":["Cego"]},{"tipo":"Traço","nome":"Vulnerabilidade À Luz","ataques":[],"destaques":[]},{"tipo":"Movimento","nome":"Possuir Objeto","ataques":[],"destaques":["Dano 4d6 impacto","Reflexos DT 35","Sucesso: metade","Alcance médio","1×/rodada"]},{"tipo":"Padrão","nome":"Aterrorizar","ataques":[],"destaques":["Dano 7d8 mental","Vontade DT 35","Sucesso: metade"]},{"tipo":"Completa","nome":"Piscar","ataques":[],"destaques":["Alcance extremo"]}],"extra":[]}$f$),
('sah-28', 'Medusa', $f${"fonte":"Sobrevivendo ao Horror","pagina":153,"elemento":"Conhecimento","vd":320,"tamanho":"Grande","presenca":"DT 40 · 9d6 mental · NEX 95%+ é imune","sentidos":"Percepção 5d20+25 | Iniciativa 4d20+20 FARO, VISÃO NO ESCURO","defesa":"50","fortitude":"4d20+20","reflexos":"4d20+20","vontade":"5d20+25","pv":"380","machucado":"190","imunidades":"Conhecimento","resistencias":"Corte, impacto, perfuração e Morte 20","vulnerabilidades":"Sangue","atributos":{"AGI":"5","FOR":"5","INT":"4","PRE":"5","VIG":"3"},"deslocamento":"12m","pericias":"","acoes":[{"tipo":"Traço","nome":"Camuflagem Sombria","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Conhecimento De Eras","ataques":[],"destaques":[]},{"tipo":"Traço","nome":"Olhar Petrificante","ataques":[],"destaques":["Reflexos DT 40","Cego","Paralisado","Petrificado"]},{"tipo":"Traço","nome":"Recuperação Acelerada","ataques":[],"destaques":["Cura Acelerada 20"]},{"tipo":"Traço","nome":"Veneno Mortal","ataques":[],"destaques":["Dano 4d10 Morte","Fortitude DT 40","Envenenado"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"5d20+35","dano":"8d8+20 corte"},{"nome":"Cauda","alcance":"Distância curto","teste":"5d20+35","dano":"8d8+40 impacto"}],"destaques":[]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Jato Venenoso","alcance":"Distância longo","teste":"5d20+35","dano":"8d12 Morte"}],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 5d20+37"]},{"tipo":"Livre","nome":"Dilacerar","ataques":[],"destaques":["Dano 8d8 corte"]},{"tipo":"Padrão","nome":"Sussurrar Maléfico","ataques":[],"destaques":["Dano 6d10 mental","Vontade DT 40","Sucesso: metade","Alcance médio"]},{"tipo":"Padrão","nome":"Sugestões Irresistíveis","ataques":[],"destaques":["Vontade DT 40","Alcance médio"]},{"tipo":"Completa","nome":"Rastejar Imparável","ataques":[],"destaques":[]}],"extra":[]}$f$),
('sah-31', 'Amigo Imaginário', $f${"fonte":"Sobrevivendo ao Horror","pagina":156,"elemento":"Morte","vd":360,"tamanho":"Grande","presenca":"DT 40 · 8d8 mental","sentidos":"Percepção 5d20+30 | Iniciativa 5d20+30 PERCEPÇÃO ÀS CEGAS (ALCANCE EXTREMO)","defesa":"56","fortitude":"4d20+20","reflexos":"5d20+30","vontade":"5d20+30","pv":"1000","machucado":"500","imunidades":"Morte, Sangue","resistencias":"Balístico, corte, impacto e perfuração 20","vulnerabilidades":"Energia","atributos":{"AGI":"5","FOR":"5","INT":"3","PRE":"5","VIG":"4"},"deslocamento":"12m","pericias":"Furtividade 5d20+28 (5d20+48 se estiver em um quadro)","acoes":[{"tipo":"Traço","nome":"Quadros","ataques":[],"destaques":["Dano 8d8 mental","Vontade DT 40"]},{"tipo":"Traço","nome":"O Sino","ataques":[],"destaques":["Vontade DT 40","Alcance extremo","Pasmo"]},{"tipo":"Traço","nome":"Frenesi De Sangue","ataques":[],"destaques":["Pasmo"]},{"tipo":"Padrão","nome":"Agredir","ataques":[{"nome":"Garras","alcance":"Corpo a corpo x2","teste":"5d20+40","dano":"4d10+10 corte"},{"nome":"Tentáculos","alcance":"Distância médio","teste":"5d20+40","dano":"4d10+20 impacto"}],"destaques":[]},{"tipo":"Reação","nome":"Agarrão","ataques":[],"destaques":["Teste 5d20+42","Agarrado","Vulnerável"]},{"tipo":"Completa","nome":"Derreter","ataques":[],"destaques":["Dano 4d10+10 Morte","Dano 4d10+10 Sangue","Fortitude DT 40","Sucesso: metade","Agarrado"]},{"tipo":"Completa","nome":"Dissolver","ataques":[],"destaques":["Dano 4d10+20 químico","Fortitude DT 40","Sucesso: metade","Agarrado"]}],"extra":[]}$f$)
on conflict (slug) do update set nome = excluded.nome, ficha = excluded.ficha;

alter table public.npcs add column if not exists bestiario_slug text;
create unique index if not exists npcs_bestiario_uni on public.npcs (campanha_id, bestiario_slug);

-- A ficha fica fora de npcs: jogadores leem NPCs conhecidos, mas nunca a ficha.
create table if not exists public.npc_fichas (
  npc_id uuid primary key references public.npcs (id) on delete cascade,
  ficha  jsonb not null,
  notas  text check (char_length(notas) <= 20000)
);
alter table public.npc_fichas enable row level security;
drop policy if exists npcfichas_select on public.npc_fichas;
create policy npcfichas_select on public.npc_fichas for select to authenticated
  using (exists (select 1 from public.npcs n where n.id = npc_id and public.eh_mestre(n.campanha_id)));
drop policy if exists npcfichas_update on public.npc_fichas;
create policy npcfichas_update on public.npc_fichas for update to authenticated
  using (exists (select 1 from public.npcs n where n.id = npc_id and public.eh_mestre(n.campanha_id) and public.campanha_ativa(n.campanha_id)));
revoke all on public.npc_fichas from anon, authenticated;
grant select on public.npc_fichas to authenticated;
grant update (notas) on public.npc_fichas to authenticated;

create or replace function public.semear_bestiario(p_campanha uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.campanhas where id = p_campanha and sistema_rpg ~* 'ordem\s*paranormal') then return; end if;
  insert into public.npcs (campanha_id, nome, tipo, bestiario_slug)
    select p_campanha, b.nome, 'monstro', b.slug from public.bestiario b
    on conflict (campanha_id, bestiario_slug) do nothing;
  insert into public.npc_fichas (npc_id, ficha)
    select n.id, b.ficha from public.npcs n join public.bestiario b on b.slug = n.bestiario_slug
    where n.campanha_id = p_campanha
    on conflict (npc_id) do nothing;
end $$;
revoke all on function public.semear_bestiario(uuid) from public, anon, authenticated;

create or replace function public.tg_semear_bestiario()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.semear_bestiario(new.id);
  return new;
end $$;
revoke all on function public.tg_semear_bestiario() from public, anon, authenticated;
drop trigger if exists campanhas_bestiario_ins on public.campanhas;
create trigger campanhas_bestiario_ins after insert on public.campanhas
  for each row execute function public.tg_semear_bestiario();
drop trigger if exists campanhas_bestiario_upd on public.campanhas;
create trigger campanhas_bestiario_upd after update of sistema_rpg on public.campanhas
  for each row when (old.sistema_rpg is distinct from new.sistema_rpg) execute function public.tg_semear_bestiario();

-- campanhas que já existem
select public.semear_bestiario(id) from public.campanhas;

-- combate_estado passa a informar o npc_id (o mestre abre a ficha pelo nome)
create or replace function public.combate_estado(p_campanha uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_mestre boolean := public.eh_mestre(p_campanha); v_ativo boolean;
begin
  if not public.pertence_campanha(p_campanha) then raise exception 'Você não participa desta campanha.'; end if;
  select coalesce((select ativo from public.combates where campanha_id = p_campanha), false) into v_ativo;
  if not v_ativo and not v_mestre then return jsonb_build_object('ativo', false); end if;
  return jsonb_build_object('ativo', v_ativo,
    'participantes', coalesce((select jsonb_agg(x order by x.iniciativa desc, x.nome) from (
        select c.id, c.iniciativa, c.personagem_id, c.npc_id, coalesce(p.nome, n.nome) as nome,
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

-- =====================================================================
--  MIGRACAO_v15.sql — elementos e edição das fichas pelo mestre
--  Segura de repetir; requer até a v14. Não sobrescreve fichas editadas.
-- =====================================================================
alter table public.npcs add column if not exists elemento text
  check (elemento in ('Sangue','Morte','Energia','Conhecimento'));
grant insert (elemento), update (elemento) on public.npcs to authenticated;
update public.npcs n set elemento = b.ficha->>'elemento'
  from public.bestiario b where b.slug = n.bestiario_slug and n.elemento is null;

grant insert (npc_id, ficha, notas), update (ficha) on public.npc_fichas to authenticated;
drop policy if exists npcfichas_insert on public.npc_fichas;
create policy npcfichas_insert on public.npc_fichas for insert to authenticated
  with check (jsonb_typeof(ficha) = 'object' and exists (select 1 from public.npcs n
    where n.id = npc_id and public.eh_mestre(n.campanha_id) and public.campanha_ativa(n.campanha_id)));

create or replace function public.semear_bestiario(p_campanha uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.campanhas where id = p_campanha and sistema_rpg ~* 'ordem\s*paranormal') then return; end if;
  insert into public.npcs (campanha_id, nome, tipo, bestiario_slug, elemento)
    select p_campanha, b.nome, 'monstro', b.slug, b.ficha->>'elemento' from public.bestiario b
    on conflict (campanha_id, bestiario_slug) do nothing;
  insert into public.npc_fichas (npc_id, ficha)
    select n.id, b.ficha from public.npcs n join public.bestiario b on b.slug = n.bestiario_slug
    where n.campanha_id = p_campanha
    on conflict (npc_id) do nothing;
end $$;
revoke all on function public.semear_bestiario(uuid) from public, anon, authenticated;

-- =====================================================================
--  MIGRACAO_v16.sql — edição direta das barras e rodadas morrendo/enlouquecendo
--  Segura de repetir; requer até a v15.
-- =====================================================================
create or replace function public.definir_estatistica(p_personagem uuid, p_chave text, p_valor int)
returns void language plpgsql security definer set search_path = '' as $$
declare v int := greatest(0, least(coalesce(p_valor, 0), 9999)); e jsonb; m int; base text;
begin
  if p_chave not in ('vida','vida_max','vida_rod','san','san_max','san_rod','pe','pe_max') then
    raise exception 'Estatística inválida.';
  end if;
  select estatisticas into e from public.personagens
   where id = p_personagem and (proprietario_id = auth.uid() or public.eh_mestre_do_personagem(p_personagem, true))
   for update;
  if not found then raise exception 'Você não pode alterar este personagem.'; end if;
  base := split_part(p_chave, '_', 1);
  if p_chave like '%\_rod' then v := least(v, 3);
  elsif p_chave like '%\_max' then
    if v > 0 and coalesce((e->>base)::int, 0) > v then e := jsonb_set(e, array[base], to_jsonb(v)); end if;
  else
    m := coalesce((e->>(base || '_max'))::int, 0);
    if m > 0 then v := least(v, m); end if;
  end if;
  update public.personagens set estatisticas = jsonb_set(e, array[p_chave], to_jsonb(v)) where id = p_personagem;
end $$;
revoke all on function public.definir_estatistica(uuid,text,int) from public, anon;
grant execute on function public.definir_estatistica(uuid,text,int) to authenticated;

-- Voltou acima de zero: as rodadas são apagadas, venha a mudança de onde vier.
create or replace function public.tg_normalizar_estatisticas()
returns trigger language plpgsql set search_path = '' as $$
declare k text;
begin
  foreach k in array array['vida','san'] loop
    if jsonb_typeof(new.estatisticas->k) = 'number' and (new.estatisticas->>k)::numeric > 0 then
      new.estatisticas := new.estatisticas - (k || '_rod');
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists personagens_estatisticas on public.personagens;
create trigger personagens_estatisticas before insert or update of estatisticas on public.personagens
  for each row execute function public.tg_normalizar_estatisticas();

-- =====================================================================
--  MIGRACAO_v17.sql — Esquiva, foto de perfil, avisos épicos e Divisor de Arco
--  Segura de repetir; requer até a v16.
-- =====================================================================
update public.bestiario set ficha = replace(ficha::text, 'Reflexos', 'Esquiva')::jsonb where ficha::text like '%Reflexos%';
update public.npc_fichas set ficha = replace(ficha::text, 'Reflexos', 'Esquiva')::jsonb where ficha::text like '%Reflexos%';

-- Monstros não entram em organizações
delete from public.npc_organizacoes_membros m using public.npcs n where n.id = m.npc_id and n.tipo = 'monstro';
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
    select p_org, n.id from public.npcs n where n.campanha_id = v_camp and n.tipo <> 'monstro' and n.id = any (p_npcs);
end $$;

-- Foto de perfil
alter table public.perfis add column if not exists foto_url text check (foto_url like id::text || '/%');
grant update (foto_url) on public.perfis to authenticated;

-- Aparência dos avisos e Divisor de Arco (um por campanha)
alter table public.avisos add column if not exists cor text check (cor ~ '^#[0-9a-fA-F]{6}$');
alter table public.avisos add column if not exists capa_url text;
grant insert (cor, capa_url), update (cor, capa_url) on public.avisos to authenticated;
drop policy if exists avisos_update_aparencia on public.avisos;
create policy avisos_update_aparencia on public.avisos for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id))
  with check (public.eh_mestre(campanha_id));

create table if not exists public.arcos (
  campanha_id  uuid primary key references public.campanhas (id) on delete cascade,
  titulo       text not null check (char_length(btrim(titulo)) between 1 and 120),
  texto        text check (char_length(texto) <= 2000),
  cor          text not null default '#ffffff' check (cor ~ '^#[0-9a-fA-F]{6}$'),
  capa_url     text,
  publicado_em timestamptz not null default now()
);
alter table public.arcos enable row level security;
drop policy if exists arcos_select on public.arcos;
create policy arcos_select on public.arcos for select to authenticated using (public.pertence_campanha(campanha_id));
drop policy if exists arcos_insert on public.arcos;
create policy arcos_insert on public.arcos for insert to authenticated
  with check (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id));
drop policy if exists arcos_update on public.arcos;
create policy arcos_update on public.arcos for update to authenticated
  using (public.eh_mestre(campanha_id) and public.campanha_ativa(campanha_id)) with check (public.eh_mestre(campanha_id));
revoke all on public.arcos from anon, authenticated;
grant select, insert, update on public.arcos to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('imagens-perfis', 'imagens-perfis', false, 5242880, array['image/jpeg','image/png','image/webp']),
       ('imagens-avisos', 'imagens-avisos', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- Foto: cada um grava na própria pasta; vê quem já pode ver o perfil (RLS de perfis).
drop policy if exists perfimg_select on storage.objects;
create policy perfimg_select on storage.objects for select to authenticated using (bucket_id = 'imagens-perfis'
  and exists (select 1 from public.perfis p where p.id = public.uuid_seguro((storage.foldername(storage.objects.name))[1])));
drop policy if exists perfimg_dono on storage.objects;
create policy perfimg_dono on storage.objects for all to authenticated
  using (bucket_id = 'imagens-perfis' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'imagens-perfis' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists avisoimg_select on storage.objects;
create policy avisoimg_select on storage.objects for select to authenticated
  using (bucket_id = 'imagens-avisos' and public.pertence_campanha(public.uuid_seguro((storage.foldername(name))[1])));
drop policy if exists avisoimg_mestre on storage.objects;
create policy avisoimg_mestre on storage.objects for all to authenticated
  using (bucket_id = 'imagens-avisos' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])))
  with check (bucket_id = 'imagens-avisos' and public.eh_mestre(public.uuid_seguro((storage.foldername(name))[1])));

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

-- =====================================================================
--  MIGRACAO_v19.sql — ficha de Ordem Paranormal do personagem
--  Segura de repetir; requer até a v18. Não apaga dados.
-- =====================================================================
alter table public.personagens add column if not exists ficha jsonb not null default '{}'
  check (jsonb_typeof(ficha) = 'object' and pg_column_size(ficha) < 200000);
grant insert (ficha), update (ficha) on public.personagens to authenticated;

-- =====================================================================
--  MIGRACAO_v20.sql — classificação das Homebrews
--  Segura de repetir; requer até a v19. Não apaga dados.
-- =====================================================================
alter table public.homebrews add column if not exists categoria text not null default 'variado'
  check (categoria in ('variado','habilidade','ritual','item'));
alter table public.homebrews add column if not exists subtipo text
  check (subtipo in ('arma','protecao','acessorio','municao','geral','paranormal'));
grant update (categoria, subtipo) on public.homebrews to authenticated;
drop policy if exists homebrews_classificar on public.homebrews;
create policy homebrews_classificar on public.homebrews for update to authenticated
  using (dono_id = auth.uid()) with check (dono_id = auth.uid());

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

-- FIM

commit;
