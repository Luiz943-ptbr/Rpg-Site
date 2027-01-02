-- =====================================================================
--  VERIFICAR_BANCO.sql — só LÊ, não altera nada. Mostra em que versão está o seu banco
--  e quais migrações ainda faltam. Rode quando estiver em dúvida.
-- =====================================================================
select * from (
  select 1 as ordem, 'Base (tabelas do site)' as item,
         case when to_regclass('public.perfis') is not null and to_regclass('public.campanhas') is not null
              then 'OK' else 'FALTA → rode o SCHEMA (banco vazio)' end as situacao
  union all select 2, 'v4 — só o mestre vê o código de convite',
         case when to_regprocedure('public.obter_codigo_convite(uuid)') is not null then 'OK' else 'FALTA → rode MIGRACAO_v4.sql' end
  union all select 3, 'v6 — missão ligada a várias sessões (Objetivos)',
         case when to_regclass('public.missoes_sessoes') is not null then 'OK' else 'FALTA → rode MIGRACAO_v6.sql' end
  union all select 4, 'v7 — NPCs',
         case when to_regclass('public.npcs') is not null then 'OK' else 'FALTA → rode MIGRACAO_v7.sql' end
  union all select 5, 'v7 — reparo automático de contas antigas',
         case when to_regprocedure('public.garantir_perfil_de(uuid)') is not null
                and exists (select 1 from pg_trigger where tgname = 'a0_garantir_perfil')
              then 'OK' else 'FALTA → rode MIGRACAO_v7.sql' end
  union all select 6, 'v8 — Auxiliares / Chat',
         case when to_regclass('public.chat_mensagens') is not null
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'campanhas' and column_name = 'chat_modo')
                and to_regprocedure('public.enviar_mensagem_chat(uuid,text,uuid,uuid,boolean)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v8.sql' end
  union all select 7, 'v9 — perfil, histórico privado/apagar sessão, Cartinhas',
         case when to_regclass('public.cartinhas') is not null
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'perfis' and column_name = 'pronomes')
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'campanhas' and column_name = 'historico_publico')
                and to_regprocedure('public.excluir_sessao(uuid)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v9.sql' end
  union all select 8, 'v10 — Homebrews',
         case when to_regclass('public.homebrews') is not null
                and to_regclass('public.homebrews_personagens') is not null
                and to_regclass('public.homebrews_campanhas') is not null
                and to_regprocedure('public.salvar_homebrew(uuid,text,text,boolean,boolean,uuid[],uuid[])') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v10.sql' end
  union all select 9, 'v11 — NPCs conhecidos, Organizações, Anotações',
         case when to_regclass('public.anotacoes') is not null
                and to_regclass('public.npc_organizacoes_membros') is not null
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'npcs' and column_name = 'conhecido')
                and to_regprocedure('public.salvar_anotacao(uuid,uuid,uuid,uuid,uuid,text,text,text)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v11.sql' end
  union all select 10, 'v12 — comentários e correção de anotações',
         case when to_regclass('public.anotacao_comentarios') is not null
                and to_regprocedure('public.corrigir_anotacao(uuid,text,text)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v12.sql' end
  union all select 11, 'v13 — criaturas, estatísticas, Escudo do Mestre',
         case when to_regclass('public.combate_aliados') is not null
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'personagens' and column_name = 'estatisticas')
                and to_regprocedure('public.combate_estado(uuid)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v13.sql' end
  union all select 12, 'v14 — bestiário de Ordem Paranormal',
         case when to_regclass('public.npc_fichas') is not null
                and to_regclass('public.bestiario') is not null
                and to_regprocedure('public.semear_bestiario(uuid)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v14.sql' end
  union all select 13, 'v15 — elementos e edição de fichas',
         case when exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'npcs' and column_name = 'elemento')
                and exists (select 1 from pg_policies where policyname = 'npcfichas_insert')
              then 'OK' else 'FALTA → rode MIGRACAO_v15.sql' end
  union all select 14, 'v16 — barras editáveis e rodadas',
         case when to_regprocedure('public.definir_estatistica(uuid,text,integer)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v16.sql' end
  union all select 15, 'v17 — perfil, avisos e arco',
         case when to_regclass('public.arcos') is not null
                and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'perfis' and column_name = 'foto_url')
              then 'OK' else 'FALTA → rode MIGRACAO_v17.sql' end
  union all select 16, 'v18 — conversas privadas e testes',
         case when to_regclass('public.conversas') is not null and to_regclass('public.chat_testes') is not null
                and to_regprocedure('public.criar_conversa(uuid,text,text,boolean)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v18.sql' end
  union all select 17, 'v19 — ficha de Ordem Paranormal',
         case when exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'personagens' and column_name = 'ficha')
              then 'OK' else 'FALTA → rode MIGRACAO_v19.sql' end
  union all select 18, 'v20 — classificação das Homebrews',
         case when exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'homebrews' and column_name = 'categoria')
              then 'OK' else 'FALTA → rode MIGRACAO_v20.sql' end
  union all select 19, 'v22 — rolagens de dados',
         case when to_regclass('public.rolagens') is not null and to_regprocedure('public.rolar(uuid,uuid,text,text,integer,text,integer)') is not null
              then 'OK' else 'FALTA → rode MIGRACAO_v22.sql' end
  union all select 20, 'Contas de login SEM perfil (deve ser 0)',
         case when to_regclass('public.perfis') is null then '—'
              else (select count(*)::text from auth.users u where not exists (select 1 from public.perfis p where p.id = u.id)) end
) v order by ordem;
