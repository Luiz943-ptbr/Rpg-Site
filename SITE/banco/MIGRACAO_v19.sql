-- =====================================================================
--  MIGRACAO_v19.sql — ficha de Ordem Paranormal do personagem
--  Segura de repetir; requer até a v18. Não apaga dados.
-- =====================================================================
alter table public.personagens add column if not exists ficha jsonb not null default '{}'
  check (jsonb_typeof(ficha) = 'object' and pg_column_size(ficha) < 200000);
grant insert (ficha), update (ficha) on public.personagens to authenticated;
