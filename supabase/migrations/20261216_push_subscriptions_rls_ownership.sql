-- push_subscriptions non segue il pattern per ruolo IA TEAM: registrare
-- il proprio dispositivo per le notifiche non è un'azione privilegiata,
-- va scopata alla proprietà della riga (user_id), non al ruolo.
-- Eccezione su richiesta esplicita di Gianluca: l'admin vede (e può
-- rimuovere) i dispositivi di tutti i collaboratori, per gestione/pulizia
-- di subscription non più valide; ciascun altro account vede/gestisce
-- solo i propri.

drop policy if exists "authenticated_all_push_subscriptions" on public.push_subscriptions;

create policy "push_subscriptions_read" on public.push_subscriptions for select to authenticated
  using ((select public.is_admin()) or user_id = (select auth.uid()));

create policy "push_subscriptions_insert" on public.push_subscriptions for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy "push_subscriptions_update" on public.push_subscriptions for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "push_subscriptions_delete" on public.push_subscriptions for delete to authenticated
  using ((select public.is_admin()) or user_id = (select auth.uid()));
