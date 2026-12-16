-- Segnalato da Studio durante la revisione della migrazione condivisa:
-- trigger_mbs_watcher() era eseguibile da qualunque utente autenticato,
-- anche con ia_team_ruolo='nessuno' (il controllo esisteva solo lato UI
-- su carica_mbs.html, non nel database). Aggiunto un controllo di ruolo
-- dentro la funzione stessa.

create or replace function public.trigger_mbs_watcher()
returns bigint
language plpgsql
security definer
set search_path to 'public', 'extensions'
as $function$
declare
  req_id bigint;
begin
  if (select public.current_user_role('ia_team')) <> 'operatore' then
    raise exception 'Azione riservata agli operatori IA TEAM' using errcode = '42501';
  end if;

  req_id := net.http_post(
    url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/actions/workflows/a1_mbs_watcher.yml/dispatches',
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'github_repo_dispatch_pat'),
      'Accept', 'application/vnd.github+json',
      'Content-Type', 'application/json',
      'User-Agent', 'gdc-mbs-watcher-trigger'
    ),
    body := jsonb_build_object('ref', 'main')
  );
  return req_id;
end;
$function$;
