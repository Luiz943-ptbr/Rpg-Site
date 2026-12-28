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
  union all select 9, 'Contas de login SEM perfil (deve ser 0)',
         case when to_regclass('public.perfis') is null then '—'
              else (select count(*)::text from auth.users u where not exists (select 1 from public.perfis p where p.id = u.id)) end
) v order by ordem;
