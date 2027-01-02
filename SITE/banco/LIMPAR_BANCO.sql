-- =====================================================================
--  ⚠️  ATENÇÃO — ESTE SCRIPT APAGA TODOS OS DADOS DO SITE  ⚠️
--  Apaga: campanhas, integrantes, personagens, sessões, missões, avisos, NPCs, chat,
--         informações privadas, atividades e perfis.
--  NÃO apaga: as contas de login (Authentication → Users) nem os arquivos de imagem
--             já enviados (ficam órfãos; apague-os em Storage se quiser).
--  Depois de limpar, as tabelas são recriadas pelo SCHEMA, e os perfis das contas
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

commit;
