-- APPLICATA su Supabase il 17/12/2026 (migrazione "studio_rls_ruoli"). Registro, non eseguito automaticamente.
-- ST-4: policy RLS per le tabelle studio_* basate sui ruoli (profiles.studio_ruolo / is_admin),
-- al posto della sola regola "auth.uid() = user_id" che oggi blocca ogni collaboratore.
--
-- Come funziona current_user_role(area): SECURITY DEFINER, search_path=public.
--   1) se profiles.is_admin = true  -> 'operatore' (qualunque area)
--   2) altrimenti profiles.<area>_ruolo ('nessuno' | 'osservatore' | 'operatore')
--   3) nessun profilo, area sconosciuta o utente anonimo (auth.uid() null) -> 'nessuno'
-- Quindi is_admin NON serve nelle policy: l'admin è già 'operatore'.
--
-- Convenzione:
--   lettura   = ruolo IN ('osservatore','operatore')
--   scrittura = ruolo  = 'operatore'
--   tutto TO authenticated (anon escluso). (select ...) intorno alla funzione = valutata una volta per query.
--   I dati Studio appartengono all'admin: in scrittura user_id deve essere quello di un admin.

do $$
declare t text;
begin
  foreach t in array array['studio_orders','studio_filaments','studio_expenses','studio_hardware','studio_projects','studio_hardware_types'] loop
    execute format('create policy "studio_read" on public.%I for select to authenticated using ((select public.current_user_role(''studio'')) in (''osservatore'',''operatore''))', t);
    execute format('create policy "studio_insert" on public.%I for insert to authenticated with check ((select public.current_user_role(''studio'')) = ''operatore'' and user_id in (select p.user_id from public.profiles p where p.is_admin))', t);
    execute format('create policy "studio_update" on public.%I for update to authenticated using ((select public.current_user_role(''studio'')) = ''operatore'') with check ((select public.current_user_role(''studio'')) = ''operatore'' and user_id in (select p.user_id from public.profiles p where p.is_admin))', t);
    execute format('create policy "studio_delete" on public.%I for delete to authenticated using ((select public.current_user_role(''studio'')) = ''operatore'')', t);
  end loop;
end $$;

-- Rimozione delle vecchie policy (auth.uid() = user_id, ruolo public/anon incluso, più la duplicata "own")
drop policy "own" on public.studio_orders;
drop policy "delete own orders" on public.studio_orders;
drop policy "insert own orders" on public.studio_orders;
drop policy "update own orders" on public.studio_orders;
drop policy "own" on public.studio_filaments;
drop policy "delete own filaments" on public.studio_filaments;
drop policy "insert own filaments" on public.studio_filaments;
drop policy "update own filaments" on public.studio_filaments;
drop policy "own" on public.studio_expenses;
drop policy "delete own expenses" on public.studio_expenses;
drop policy "insert own expenses" on public.studio_expenses;
drop policy "update own expenses" on public.studio_expenses;
drop policy "own" on public.studio_hardware;
drop policy "delete own hardware" on public.studio_hardware;
drop policy "insert own hardware" on public.studio_hardware;
drop policy "update own hardware" on public.studio_hardware;
drop policy "own" on public.studio_projects;
drop policy "delete own projects" on public.studio_projects;
drop policy "insert own projects" on public.studio_projects;
drop policy "update own projects" on public.studio_projects;
drop policy "own hardware types" on public.studio_hardware_types;
