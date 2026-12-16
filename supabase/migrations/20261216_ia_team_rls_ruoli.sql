-- Policy RLS granulari per ruolo sulle tabelle di competenza GDC IA TEAM,
-- seguendo la convenzione concordata con GDC Studio (docs/convenzione-
-- rls-ruoli.md): lettura per osservatore+operatore, scrittura solo per
-- operatore (is_admin già incluso in 'operatore' da current_user_role),
-- sempre TO authenticated, current_user_role() dentro (select ...) per
-- evitare la rivalutazione per riga.
--
-- Prima di questa migrazione, TUTTE queste tabelle avevano policy
-- "authenticated = true" (nessuna distinzione di ruolo): un osservatore
-- poteva scrivere direttamente via REST bypassando i blocchi lato UI.
--
-- Eccezione documentata: agent_states in scrittura resta riservato al
-- solo admin (i pulsanti "forza stato" sono admin-only anche in UI,
-- vedi Step 11 del documento di sessione) — non il pattern standard
-- "operatore".
--
-- Verificato con test di ruolo reali (transazioni annullate, stesso
-- metodo di Studio): anon 0 righe ovunque; osservatore legge tutto ma
-- 0 righe toccate su UPDATE agent_states/companies; operatore scrive
-- companies ma non agent_states; admin scrive agent_states.

-- companies
drop policy if exists "authenticated read" on public.companies;
drop policy if exists "authenticated update" on public.companies;
create policy "ia_team_read" on public.companies for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
create policy "ia_team_update" on public.companies for update to authenticated
  using ((select public.current_user_role('ia_team')) = 'operatore')
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- schede_aziendali (solo lettura: scritta da A5.2 via connessione privilegiata)
drop policy if exists "authenticated_all_schede_aziendali" on public.schede_aziendali;
create policy "ia_team_read" on public.schede_aziendali for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- scheda_pdf_requests (lettura + richiesta export; mai update/delete da client)
drop policy if exists "authenticated_all_scheda_pdf_requests" on public.scheda_pdf_requests;
create policy "ia_team_read" on public.scheda_pdf_requests for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
create policy "ia_team_insert" on public.scheda_pdf_requests for insert to authenticated
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- posts (lettura + categorizzazione)
drop policy if exists "authenticated_all_posts" on public.posts;
create policy "ia_team_read" on public.posts for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
create policy "ia_team_update" on public.posts for update to authenticated
  using ((select public.current_user_role('ia_team')) = 'operatore')
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- categoria_secondaria_vocabolario (lettura + aggiunta nuovo valore)
drop policy if exists "authenticated_all_categoria_secondaria_vocabolario" on public.categoria_secondaria_vocabolario;
create policy "ia_team_read" on public.categoria_secondaria_vocabolario for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
create policy "ia_team_insert" on public.categoria_secondaria_vocabolario for insert to authenticated
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- kpi_mensili (solo lettura: scritta solo da A1 via service_role)
drop policy if exists "authenticated_all_kpi_mensili" on public.kpi_mensili;
create policy "ia_team_read" on public.kpi_mensili for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- report_mensili (solo lettura: scritta solo da A2/A3/A4 via connessione privilegiata)
drop policy if exists "authenticated_all_report_mensili" on public.report_mensili;
create policy "ia_team_read" on public.report_mensili for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- bpt_calendars (solo lettura: scritta da script esterno via service_role)
drop policy if exists "authenticated read" on public.bpt_calendars;
create policy "ia_team_read" on public.bpt_calendars for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- agent_states (lettura per osservatore+operatore; scrittura SOLO admin)
drop policy if exists "authenticated read" on public.agent_states;
drop policy if exists "authenticated update" on public.agent_states;
create policy "ia_team_read" on public.agent_states for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
create policy "ia_team_update_admin_only" on public.agent_states for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- activity_log (solo lettura: nessuna pagina scrive qui, solo script/sessione dedicata)
drop policy if exists "authenticated_all_activity_log" on public.activity_log;
create policy "ia_team_read" on public.activity_log for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
