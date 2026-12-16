-- Il progetto concede di default EXECUTE su ogni nuova funzione
-- SECURITY DEFINER ad anon/authenticated (pg_default_acl per il ruolo
-- postgres) — spiega perché funzioni mai pensate per un client (i
-- trigger notify_*, o is_admin/current_user_role, pensate per girare
-- solo dentro le policy RLS) risultavano comunque eseguibili via RPC
-- pubblico. Verificato con get_advisors prima e dopo.

-- Pure funzioni-trigger (mai chiamate via RPC — nessuna pagina del repo
-- le richiama direttamente; Postgres rifiuta comunque l'esecuzione
-- diretta di una funzione RETURNS trigger fuori contesto trigger, ma
-- togliamo il grant per igiene/difesa in profondità):
revoke execute on function public.notify_agent_done() from anon, authenticated;
revoke execute on function public.notify_company_step_change() from anon, authenticated;
revoke execute on function public.notify_scheda_pdf_requested() from anon, authenticated;
revoke execute on function public.handle_new_user_profile() from anon, authenticated;
grant  execute on function public.notify_agent_done() to service_role;
grant  execute on function public.notify_company_step_change() to service_role;
grant  execute on function public.notify_scheda_pdf_requested() to service_role;
grant  execute on function public.handle_new_user_profile() to service_role;

-- trigger_mbs_watcher(): RPC realmente chiamata da carica_mbs.html, ma
-- sempre con l'Authorization dell'utente loggato (ruolo authenticated,
-- mai anon) — togliamo solo anon:
revoke execute on function public.trigger_mbs_watcher() from anon;

-- is_admin()/current_user_role(text): usate dentro le policy RLS,
-- valutate con il ruolo di chi interroga — authenticated deve
-- mantenere EXECUTE o si rompe qualunque policy che le richiama.
-- Togliamo solo anon (le policy sono ora tutte TO authenticated).
revoke execute on function public.is_admin() from anon;
revoke execute on function public.current_user_role(text) from anon;
-- NON eliminare current_user_role: usata anche dalle policy di GDC Studio.
