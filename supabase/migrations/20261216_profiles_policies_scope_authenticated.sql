-- Le policy di profiles non avevano clausola TO, quindi si applicavano
-- anche al ruolo anon. Verificato che anon ha anche i GRANT di tabella
-- completi su profiles: prima di questa migrazione, chiunque con la sola
-- anon key pubblica poteva leggere l'intera tabella (ogni email, ogni
-- is_admin) senza login. Riscritte con TO authenticated esplicito.
-- Verificato dopo l'applicazione: anon vede 0 righe, authenticated invariato.

drop policy if exists "authenticated read" on public.profiles;
create policy "authenticated read" on public.profiles
  for select
  to authenticated
  using (true);

drop policy if exists "admin manages profiles" on public.profiles;
create policy "admin manages profiles" on public.profiles
  for update
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));
