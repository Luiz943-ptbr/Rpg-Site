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
