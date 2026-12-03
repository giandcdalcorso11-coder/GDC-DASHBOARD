-- Trigger diretto per le push di A2/A3/A4: finora dipendevano solo dal cron
-- orario di a2a3a4_watcher.yml, che si è bloccato per ore (vedi sessione
-- 2026-12-03) lasciando senza notifica un ciclo A2->A3->A4 completato con
-- successo. Ora, nell'istante in cui agent_states passa a stato='done' per
-- a2/a3/a4, questo trigger ridispaccia subito lo stesso workflow via
-- workflow_dispatch (pg_net + PAT da Vault, stesso pattern già in uso per
-- notify_company_step_change). Il cron orario resta attivo come rete di
-- sicurezza.

create or replace function public.notify_agent_done()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'net', 'vault'
as $function$
declare
  v_pat text;
begin
  if new.agent_id in ('a2','a3','a4') and new.stato = 'done'
     and (old.stato is distinct from new.stato or old.updated_at is distinct from new.updated_at) then
    select decrypted_secret into v_pat
    from vault.decrypted_secrets
    where name = 'github_repo_dispatch_pat'
    limit 1;

    if v_pat is not null then
      perform net.http_post(
        url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/actions/workflows/a2a3a4_watcher.yml/dispatches',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'Accept', 'application/vnd.github+json',
          'Authorization', 'Bearer ' || v_pat,
          'X-GitHub-Api-Version', '2022-11-28'
        ),
        body := jsonb_build_object('ref', 'main')
      );
    end if;
  end if;
  return new;
end;
$function$;

create trigger trg_notify_agent_done
after update on public.agent_states
for each row
execute function public.notify_agent_done();
