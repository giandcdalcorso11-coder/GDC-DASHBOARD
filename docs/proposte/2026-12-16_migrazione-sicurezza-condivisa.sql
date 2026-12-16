-- ============================================================
-- PROPOSTA DI MIGRAZIONE CONDIVISA (GDC-WEBAPP, progetto Supabase
-- pnzabwfsgkvejnrtrjcp) — IA TEAM + GDC Studio
--
-- STATO: BOZZA, NON APPLICATA. Da far rivedere alla sessione di
-- GDC Studio prima di qualunque esecuzione. Nessuna riga di questo
-- file è stata eseguita sul database.
--
-- Perché serve: audit incrociato del 16/12/2026 (vedi documento di
-- sessione GDC IA TEAM, voce "Controllo sicurezza Supabase"). Due
-- problemi confermati:
--   1) le policy RLS "authenticated read"/"admin manages profiles" su
--      `profiles` non hanno clausola TO: si applicano anche al ruolo
--      anon. Verificato che anon ha ANCHE i GRANT di tabella completi
--      su `profiles` (INSERT/SELECT/UPDATE/DELETE) — oggi chiunque,
--      senza login, con la sola anon key pubblica, può leggere
--      l'intera tabella profiles (ogni email, ogni is_admin) via
--      GET /rest/v1/profiles.
--   2) il progetto concede di default EXECUTE su ogni nuova funzione
--      SECURITY DEFINER ad anon/authenticated (pg_default_acl per il
--      ruolo postgres) — spiega perché funzioni mai pensate per essere
--      chiamate da un client (trigger come notify_agent_done, o anche
--      is_admin/current_user_role, pensate per girare SOLO dentro le
--      policy RLS) risultano comunque eseguibili via RPC pubblico.
--
-- ORDINE DI APPLICAZIONE (concordato): prima le policy, poi i
-- revoke/grant sulle funzioni, poi l'ALTER DEFAULT PRIVILEGES.
-- Motivo: se si revoca prima EXECUTE da anon su is_admin()/
-- current_user_role(), finché le policy restano "TO public" un
-- tentativo di anon di leggere/scrivere righe dove la policy chiama
-- quella funzione fallirebbe con un errore di permission denied sulla
-- funzione invece di un pulito "nessuna riga visibile" dato dalla RLS
-- — restringendo prima la policy a `authenticated`, per anon la
-- funzione semplicemente non viene più chiamata.
--
-- NON tocca: current_user_role(area text) NON va eliminata — Studio
-- la userà nelle proprie nuove policy (vedi matrice IA-2 nel
-- messaggio di revisione). Qui le togliamo solo l'EXECUTE da anon,
-- authenticated la mantiene.
-- ============================================================


-- ──────────────────────────────────────────────────────────────
-- 1) POLICY — restringere esplicitamente `profiles` a `authenticated`
-- ──────────────────────────────────────────────────────────────

drop policy if exists "authenticated read" on public.profiles;
create policy "authenticated read" on public.profiles
  for select
  to authenticated
  using (true);

drop policy if exists "admin manages profiles" on public.profiles;
create policy "admin manages profiles" on public.profiles
  for update
  to authenticated
  using (is_admin())
  with check (is_admin());


-- ──────────────────────────────────────────────────────────────
-- 2) REVOKE/GRANT sulle funzioni (dopo le policy sopra)
-- ──────────────────────────────────────────────────────────────

-- 2a) Pure funzioni-trigger di IA TEAM (mai chiamate via RPC — verificato
--     nessuna pagina del repo GDC-DASHBOARD le richiama direttamente;
--     Postgres rifiuta comunque la chiamata diretta di una funzione
--     RETURNS trigger fuori contesto trigger, ma togliamo il grant per
--     igiene/difesa in profondità):
revoke execute on function public.notify_agent_done() from anon, authenticated;
revoke execute on function public.notify_company_step_change() from anon, authenticated;
revoke execute on function public.notify_scheda_pdf_requested() from anon, authenticated;
revoke execute on function public.handle_new_user_profile() from anon, authenticated;
grant  execute on function public.notify_agent_done() to service_role;
grant  execute on function public.notify_company_step_change() to service_role;
grant  execute on function public.notify_scheda_pdf_requested() to service_role;
grant  execute on function public.handle_new_user_profile() to service_role;
-- (postgres le mantiene come owner, non serve grant esplicito)

-- 2b) trigger_mbs_watcher(): RPC realmente chiamata da carica_mbs.html,
--     ma SEMPRE con l'Authorization dell'utente loggato (ruolo
--     authenticated, mai anon) — togliamo solo anon:
revoke execute on function public.trigger_mbs_watcher() from anon;
-- authenticated resta: serve davvero (vedi app/agenti/a1-analytics/carica_mbs.html)

-- 2c) is_admin() / current_user_role(text): usate DENTRO le policy RLS,
--     valutate con il ruolo di chi interroga — authenticated deve
--     mantenere EXECUTE o si rompe qualunque policy che le richiama
--     (oggi: profiles."admin manages profiles"; in futuro: le nuove
--     policy IA-2/Studio). Togliamo solo anon, che con le policy
--     corrette al punto 1 non dovrebbe più averne bisogno:
revoke execute on function public.is_admin() from anon;
revoke execute on function public.current_user_role(text) from anon;
-- NON eliminare current_user_role — Studio la userà nelle nuove policy.


-- ──────────────────────────────────────────────────────────────
-- 3) ALTER DEFAULT PRIVILEGES — le funzioni future non nascano aperte
-- ──────────────────────────────────────────────────────────────

alter default privileges for role postgres in schema public
  revoke execute on functions from anon, authenticated;

-- Da qui in avanti, ogni nuova funzione SECURITY DEFINER creata da
-- postgres (migrazioni, MCP, dashboard) nasce eseguibile SOLO da
-- postgres/service_role — chi la scrive deve concedere esplicitamente
-- EXECUTE ad authenticated (o anon, se mai necessario) quando serve
-- davvero, invece che doversene ricordare di togliere il grant dopo.
-- Non tocca le funzioni già esistenti create prima di questa riga
-- (quelle vanno sistemate una per una, come sopra).

-- ============================================================
-- FINE PROPOSTA — in attesa di revisione Studio + ok di Gianluca
-- ============================================================
