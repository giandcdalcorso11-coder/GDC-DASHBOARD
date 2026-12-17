-- ============================================================================
-- BASELINE DELLO SCHEMA COMPLETO — progetto Supabase GDC-WEBAPP (pnzabwfsgkvejnrtrjcp)
-- Generata il 17/12/2026 introspezionando il database reale (information_schema/
-- pg_catalog): tabelle, colonne, vincoli, indici, RLS, funzioni, trigger, policy.
-- Copre ENTRAMBE le app (GDC IA TEAM + GDC Studio) + le parti condivise
-- (profiles, user_settings, ecc.).
--
-- Scopo: un unico file che ricostruisce l'intero schema su un database vuoto
-- (disaster recovery / nuovo ambiente), o che documenta lo stato attuale senza
-- effetto se eseguito sul database già esistente (tutto è scritto in modo
-- idempotente: IF NOT EXISTS sulle tabelle/indici, CREATE OR REPLACE sulle
-- funzioni, DROP+CREATE su trigger/policy).
--
-- NON è un sostituto delle migrazioni incrementali già applicate (restano
-- tutte nella cartella, per la cronologia) — è uno snapshot leggibile in un
-- colpo solo. Lista colonne di studio_* fornita da GDC Studio il 17/12/2026,
-- incrociata con una query diretta sul database: nessuna discrepanza trovata.
--
-- Estensioni richieste (già presenti sul progetto, non reinstallate qui):
-- pg_net (schema public), pgcrypto/pgsodium per gen_random_uuid() (nativa da
-- Postgres 13), vault (Supabase Vault, per i secrets usati dai trigger notify_*).
-- ============================================================================


-- ────────────────────────────────────────────────────────────────────────────
-- TABELLE
-- ────────────────────────────────────────────────────────────────────────────

-- profiles (condivisa IA TEAM + Studio): una riga per account Supabase Auth.
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text,
  is_admin boolean not null default false,
  ia_team_ruolo text not null default 'nessuno' check (ia_team_ruolo in ('nessuno','osservatore','operatore')),
  studio_ruolo text not null default 'nessuno' check (studio_ruolo in ('nessuno','osservatore','operatore')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  banned boolean not null default false
);

-- companies (IA TEAM): CRM/pipeline commerciale, 13 step + rami (lanes).
create table if not exists public.companies (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  settore text,
  lingua text default 'it',
  score integer default 0,
  tag text[],
  step_attuale integer default 1,
  step_1 boolean default false, step_2 boolean default false, step_3 boolean default false,
  step_4 boolean default false, step_5 boolean default false, step_6 boolean default false,
  step_7 boolean default false, step_8 boolean default false, step_9 boolean default false,
  step_10 boolean default false, step_11 boolean default false, step_12 boolean default false,
  step_13 boolean default false,
  data_mail_inviata date,
  note text,
  drive_folder text,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  a7_status text,
  a7_processed_at timestamptz,
  a7_processed_file_id text,
  a7_draft_id text,
  step_1_date timestamptz, step_2_date timestamptz, step_3_date timestamptz, step_4_date timestamptz,
  step_5_date timestamptz, step_6_date timestamptz, step_7_date timestamptz, step_8_date timestamptz,
  step_9_date timestamptz, step_10_date timestamptz, step_11_date timestamptz, step_12_date timestamptz,
  step_13_date timestamptz,
  step_notes jsonb default '{}',
  drive_folder_scheda text,
  drive_folder_azienda text,
  step8_azione_richiesta boolean default true,
  step9_azione_richiesta boolean default true,
  step10_azione_richiesta boolean default true,
  step11_azione_richiesta boolean default true,
  step12_azione_richiesta boolean default true,
  followup_count integer not null default 0,
  followup_stopped boolean not null default false,
  followup_last_date timestamptz,
  followup_max integer not null default 3,
  contatto_nominativo text,
  contatto_linkedin_url text,
  azienda_instagram_handle text,
  linkedin_contattato_date timestamptz,
  linkedin_stato text check (linkedin_stato in ('in_attesa','tocca_a_te','gestito')),
  instagram_contattato_date timestamptz,
  instagram_stato text check (instagram_stato in ('in_attesa','tocca_a_te','gestito')),
  last_manual_contact_date timestamptz,
  linkedin_primo_contatto_date timestamptz,
  instagram_primo_contatto_date timestamptz,
  lanes jsonb not null default '[]',
  trunk_events jsonb not null default '{}',
  rejected boolean not null default false
);
create index if not exists idx_companies_step on public.companies (step_attuale);

-- schede_aziendali (IA TEAM): scheda HTML per azienda, scritta da A5.2.
create table if not exists public.schede_aziendali (
  company_id uuid primary key references public.companies(id) on delete cascade,
  html text not null,
  updated_at timestamptz not null default now()
);

-- scheda_pdf_requests (IA TEAM): richieste di export PDF della scheda azienda.
create table if not exists public.scheda_pdf_requests (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  status text not null default 'pending',
  pdf_url text,
  error_message text,
  requested_at timestamptz not null default now(),
  completed_at timestamptz
);

-- posts (IA TEAM): post Instagram originali, categorizzazione A1/manuale.
create table if not exists public.posts (
  id text primary key,
  mese text not null,
  data text,
  ora text,
  tipo_contenuto text,
  caption text,
  categoria_primaria text check (categoria_primaria is null or categoria_primaria in ('SPORT','RELATION','GDC STUFF','DIVULGAZIONE')),
  categoria_secondaria text,
  permalink text,
  episodio_serie integer,
  updated_at timestamptz not null default now(),
  categoria_primaria_suggerita text check (categoria_primaria_suggerita is null or categoria_primaria_suggerita in ('SPORT','RELATION','GDC STUFF','DIVULGAZIONE')),
  categoria_secondaria_suggerita text,
  image_url text
);
create index if not exists posts_mese_idx on public.posts (mese);

-- categoria_secondaria_vocabolario (IA TEAM): valori liberi aggiunti nel tempo.
create table if not exists public.categoria_secondaria_vocabolario (
  id bigint generated by default as identity primary key,
  categoria_primaria text not null,
  valore text not null,
  created_at timestamptz not null default now(),
  unique (categoria_primaria, valore)
);

-- kpi_mensili (IA TEAM): KPI medi mensili, scritti da A1.
create table if not exists public.kpi_mensili (
  mese text primary key,
  anno integer not null,
  mese_num integer not null,
  er_medio numeric,
  viz_medie_post numeric,
  reach_medio_post numeric,
  like_medio numeric,
  commenti_medi numeric,
  salvataggi_medi numeric,
  tasso_viralita_medio numeric,
  sentiment_score_medio numeric,
  viz_medie_stories numeric,
  reach_medio_stories numeric,
  updated_at timestamptz not null default now()
);

-- report_mensili (IA TEAM): output HTML di A2/A3/A4.
create table if not exists public.report_mensili (
  agente text not null check (agente in ('a2','a3','a4')),
  mese text not null,
  anno integer not null,
  mese_num integer not null,
  html text not null,
  updated_at timestamptz not null default now(),
  primary key (agente, mese)
);
create index if not exists report_mensili_agente_idx on public.report_mensili (agente, anno, mese_num);

-- bpt_calendars (IA TEAM): calendario impegni tornei, alimentato da script esterno.
create table if not exists public.bpt_calendars (
  id bigint generated by default as identity primary key,
  mese_num integer not null check (mese_num >= 1 and mese_num <= 12),
  anno integer not null check (anno >= 2020 and anno <= 2100),
  mese_label text not null,
  testo text not null,
  n_tornei integer not null default 0,
  updated_at timestamptz not null default now(),
  unique (mese_num, anno)
);

-- agent_states (IA TEAM): stato corrente di ciascun agente (pallini home).
create table if not exists public.agent_states (
  agent_id text primary key,
  stato text not null,
  updated_at timestamptz default now(),
  mese text,
  n_post integer,
  n_stories integer,
  drive_folder text,
  calendario_bpt text,
  n_tornei integer,
  mbs_missing boolean default false,
  mbs_missing_mese text,
  last_notified_at timestamptz
);

-- activity_log (IA TEAM): feed attività/notifiche in-app.
create table if not exists public.activity_log (
  id bigint generated by default as identity primary key,
  created_at timestamptz not null default now(),
  agent_id text not null,
  tipo text not null,
  titolo text not null,
  descrizione text,
  link text,
  letto boolean not null default false
);
create index if not exists idx_activity_log_created_at on public.activity_log (created_at desc);

-- push_subscriptions (condivisa): dispositivi registrati per le notifiche push.
create table if not exists public.push_subscriptions (
  id bigint generated by default as identity primary key,
  created_at timestamptz not null default now(),
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  device_label text,
  user_id uuid references auth.users(id) on delete cascade
);
create index if not exists push_subscriptions_user_id_idx on public.push_subscriptions (user_id);

-- token_status (IA TEAM): solo stato dei token OAuth (mai il valore reale).
create table if not exists public.token_status (
  id text primary key,
  last_refreshed_at timestamptz,
  expires_at timestamptz,
  status text,
  error_message text
);

-- user_settings (IA TEAM): preferenze per utente (notifiche, aspetto, ecc.).
create table if not exists public.user_settings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references auth.users(id) on delete cascade,
  settings jsonb default '{}',
  updated_at timestamptz default now()
);

-- drive_cache (proprietà non chiara — vedi nota in fondo al file).
create table if not exists public.drive_cache (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb,
  updated_at timestamptz default now()
);

-- pipeline_states (proprietà non chiara — vedi nota in fondo al file).
create table if not exists public.pipeline_states (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  company_name text not null,
  step_index integer default 0,
  updated_at timestamptz default now(),
  note text default '',
  step_dates jsonb default '{}',
  step_notes jsonb default '{}',
  unique (user_id, company_name)
);

-- studio_orders / studio_filaments / studio_expenses / studio_hardware /
-- studio_hardware_types / studio_projects (GDC Studio): colonne testo +
-- colonne tipizzate (*_num/data_date/data_prec) tenute allineate da
-- studio_sync_tipi(). FK verso auth.users in RESTRICT (non CASCADE): eliminare
-- l'admin non deve cancellare i dati Studio.

create table if not exists public.studio_orders (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  nome text,
  sottotitolo text,
  cliente text,
  pezzi text,
  stato text,
  prezzo text,
  pagato boolean default false,
  data text,
  bobina_usage jsonb default '[]',
  updated_at timestamptz default now(),
  prezzo_num numeric(10,2),
  pezzi_num integer,
  data_date date,
  data_prec text check (data_prec in ('giorno','mese','anno'))
);

create table if not exists public.studio_filaments (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  colore text,
  tipo text,
  grammi_totali numeric,
  grammi_residui numeric,
  prezzo_pagato numeric,
  data text,
  updated_at timestamptz default now(),
  marca text,
  data_date date,
  data_prec text check (data_prec in ('giorno','mese','anno'))
);

create table if not exists public.studio_expenses (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  descrizione text,
  sottotitolo text,
  importo text,
  categoria text,
  data text,
  updated_at timestamptz default now(),
  importo_num numeric(10,2),
  data_date date,
  data_prec text check (data_prec in ('giorno','mese','anno'))
);

create table if not exists public.studio_hardware (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  nome text,
  tipo text,
  stato text,
  note text,
  data text,
  x numeric,
  y numeric,
  updated_at timestamptz default now(),
  data_date date,
  data_prec text check (data_prec in ('giorno','mese','anno'))
);

create table if not exists public.studio_hardware_types (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  nome text not null,
  emoji text not null,
  updated_at timestamptz default now()
);

create table if not exists public.studio_projects (
  id bigint primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
  data jsonb,
  updated_at timestamptz default now()
);


-- ────────────────────────────────────────────────────────────────────────────
-- RIGA LEVEL SECURITY — abilitata su tutte le tabelle (idempotente)
-- ────────────────────────────────────────────────────────────────────────────

alter table public.profiles enable row level security;
alter table public.companies enable row level security;
alter table public.schede_aziendali enable row level security;
alter table public.scheda_pdf_requests enable row level security;
alter table public.posts enable row level security;
alter table public.categoria_secondaria_vocabolario enable row level security;
alter table public.kpi_mensili enable row level security;
alter table public.report_mensili enable row level security;
alter table public.bpt_calendars enable row level security;
alter table public.agent_states enable row level security;
alter table public.activity_log enable row level security;
alter table public.push_subscriptions enable row level security;
alter table public.token_status enable row level security;
alter table public.user_settings enable row level security;
alter table public.drive_cache enable row level security;
alter table public.pipeline_states enable row level security;
alter table public.studio_orders enable row level security;
alter table public.studio_filaments enable row level security;
alter table public.studio_expenses enable row level security;
alter table public.studio_hardware enable row level security;
alter table public.studio_hardware_types enable row level security;
alter table public.studio_projects enable row level security;


-- ────────────────────────────────────────────────────────────────────────────
-- FUNZIONI (CREATE OR REPLACE — naturalmente idempotenti)
-- ────────────────────────────────────────────────────────────────────────────

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path to 'public'
as $$
  select coalesce((select is_admin from public.profiles where user_id = auth.uid()), false);
$$;

create or replace function public.current_user_role(area text)
returns text language sql stable security definer set search_path to 'public'
as $$
  select case
    when (select is_admin from public.profiles where user_id = auth.uid()) then 'operatore'
    when area = 'ia_team' then coalesce((select ia_team_ruolo from public.profiles where user_id = auth.uid()), 'nessuno')
    when area = 'studio' then coalesce((select studio_ruolo from public.profiles where user_id = auth.uid()), 'nessuno')
    else 'nessuno'
  end;
$$;

create or replace function public.handle_new_user_profile()
returns trigger language plpgsql security definer set search_path to 'public'
as $$
begin
  insert into public.profiles (user_id, email)
  values (new.id, new.email)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

create or replace function public.update_updated_at()
returns trigger language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.notify_company_step_change()
returns trigger language plpgsql security definer set search_path to 'public', 'net', 'vault'
as $$
declare
  v_pat text;
begin
  if new.step_attuale is distinct from old.step_attuale then
    select decrypted_secret into v_pat from vault.decrypted_secrets where name = 'github_repo_dispatch_pat' limit 1;
    if v_pat is not null then
      perform net.http_post(
        url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/dispatches',
        headers := jsonb_build_object(
          'Content-Type', 'application/json', 'Accept', 'application/vnd.github+json',
          'Authorization', 'Bearer ' || v_pat, 'X-GitHub-Api-Version', '2022-11-28'
        ),
        body := jsonb_build_object(
          'event_type', 'company-step-changed',
          'client_payload', jsonb_build_object(
            'company_id', new.id, 'nome', new.nome,
            'step_precedente', old.step_attuale, 'step_nuovo', new.step_attuale
          )
        )
      );
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.notify_scheda_pdf_requested()
returns trigger language plpgsql security definer set search_path to 'public', 'extensions'
as $$
begin
  perform net.http_post(
    url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/dispatches',
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'github_repo_dispatch_pat'),
      'Accept', 'application/vnd.github+json', 'Content-Type', 'application/json',
      'User-Agent', 'gdc-scheda-pdf-export'
    ),
    body := jsonb_build_object(
      'event_type', 'export-scheda-pdf',
      'client_payload', jsonb_build_object('request_id', NEW.id, 'company_id', NEW.company_id)
    )
  );
  return NEW;
end;
$$;

create or replace function public.notify_agent_done()
returns trigger language plpgsql security definer set search_path to 'public', 'net', 'vault'
as $$
declare
  v_pat text;
begin
  if new.agent_id in ('a2','a3','a4') and new.stato = 'done'
     and (old.stato is distinct from new.stato or old.updated_at is distinct from new.updated_at) then
    select decrypted_secret into v_pat from vault.decrypted_secrets where name = 'github_repo_dispatch_pat' limit 1;
    if v_pat is not null then
      perform net.http_post(
        url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/actions/workflows/a2a3a4_watcher.yml/dispatches',
        headers := jsonb_build_object(
          'Content-Type', 'application/json', 'Accept', 'application/vnd.github+json',
          'Authorization', 'Bearer ' || v_pat, 'X-GitHub-Api-Version', '2022-11-28'
        ),
        body := jsonb_build_object('ref', 'main')
      );
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.trigger_mbs_watcher()
returns bigint language plpgsql security definer set search_path to 'public', 'extensions'
as $$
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
      'Accept', 'application/vnd.github+json', 'Content-Type', 'application/json',
      'User-Agent', 'gdc-mbs-watcher-trigger'
    ),
    body := jsonb_build_object('ref', 'main')
  );
  return req_id;
end;
$$;

create or replace function public.submit_github_pat_healthcheck()
returns bigint language plpgsql security definer set search_path to 'public', 'extensions'
as $$
declare
  req_id bigint;
begin
  req_id := net.http_post(
    url := 'https://api.github.com/repos/giandcdalcorso11-coder/GDC-DASHBOARD/dispatches',
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'github_repo_dispatch_pat'),
      'Accept', 'application/vnd.github+json', 'Content-Type', 'application/json',
      'User-Agent', 'gdc-credential-health-check'
    ),
    body := jsonb_build_object('event_type', 'gdc-pat-healthcheck')
  );
  return req_id;
end;
$$;

create or replace function public.get_http_response_status(request_id bigint)
returns integer language sql security definer set search_path to 'public', 'extensions'
as $$
  select status_code from net._http_response where id = request_id;
$$;

create or replace function public.studio_parse_data(t text, out d date, out prec text)
returns record language plpgsql immutable set search_path to 'public'
as $$
begin
  d := null; prec := null;
  if t is null or btrim(t) = '' then return; end if;
  t := btrim(t);
  if t ~ '^\d{1,2}/\d{1,2}/\d{4}$' then
    d := to_date(t, 'DD/MM/YYYY'); prec := 'giorno';
  elsif t ~ '^\d{1,2}/\d{4}$' then
    d := to_date('01/' || t, 'DD/MM/YYYY'); prec := 'mese';
  elsif t ~ '^\d{4}$' then
    d := make_date(t::int, 1, 1); prec := 'anno';
  end if;
exception when others then
  d := null; prec := null;
end $$;

create or replace function public.studio_parse_num(t text)
returns numeric language sql immutable set search_path to 'public'
as $$
  select case when btrim(replace(coalesce(t,''), ',', '.')) ~ '^\d+(\.\d+)?$'
              then btrim(replace(t, ',', '.'))::numeric(10,2) end
$$;

create or replace function public.studio_sync_tipi()
returns trigger language plpgsql set search_path to 'public'
as $$
begin
  if tg_table_name = 'studio_orders' then
    new.prezzo_num := public.studio_parse_num(new.prezzo);
    new.pezzi_num := case when new.pezzi ~ '^\d+$' then new.pezzi::int end;
  elsif tg_table_name = 'studio_expenses' then
    new.importo_num := public.studio_parse_num(new.importo);
  end if;
  new.data_date := (public.studio_parse_data(new.data)).d;
  new.data_prec := (public.studio_parse_data(new.data)).prec;
  return new;
end $$;


-- ────────────────────────────────────────────────────────────────────────────
-- GRANT sulle funzioni — esplicito, nessuna conta sul default del progetto
-- (vedi 20261216_alter_default_privileges_functions.sql: non copre tutti i
-- ruoli di creazione, quindi ogni funzione va dichiarata qui per sicurezza)
-- ────────────────────────────────────────────────────────────────────────────

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated, service_role;

revoke all on function public.current_user_role(text) from public, anon;
grant execute on function public.current_user_role(text) to authenticated, service_role;

revoke all on function public.handle_new_user_profile() from public, anon, authenticated;
grant execute on function public.handle_new_user_profile() to service_role;

revoke all on function public.notify_company_step_change() from public, anon, authenticated;
grant execute on function public.notify_company_step_change() to service_role;

revoke all on function public.notify_scheda_pdf_requested() from public, anon, authenticated;
grant execute on function public.notify_scheda_pdf_requested() to service_role;

revoke all on function public.notify_agent_done() from public, anon, authenticated;
grant execute on function public.notify_agent_done() to service_role;

revoke all on function public.trigger_mbs_watcher() from public, anon;
grant execute on function public.trigger_mbs_watcher() to authenticated, service_role;

revoke all on function public.submit_github_pat_healthcheck() from public, anon, authenticated;
grant execute on function public.submit_github_pat_healthcheck() to service_role;

revoke all on function public.get_http_response_status(bigint) from public, anon, authenticated;
grant execute on function public.get_http_response_status(bigint) to service_role;

revoke all on function public.studio_parse_data(text) from public, anon;
grant execute on function public.studio_parse_data(text) to authenticated, service_role;

revoke all on function public.studio_parse_num(text) from public, anon;
grant execute on function public.studio_parse_num(text) to authenticated, service_role;

revoke all on function public.studio_sync_tipi() from public, anon, authenticated;
grant execute on function public.studio_sync_tipi() to service_role;

revoke all on function public.update_updated_at() from public, anon, authenticated;
grant execute on function public.update_updated_at() to service_role;


-- ────────────────────────────────────────────────────────────────────────────
-- TRIGGER (DROP IF EXISTS + CREATE — idempotente)
-- ────────────────────────────────────────────────────────────────────────────

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile after insert on auth.users
  for each row execute function public.handle_new_user_profile();

drop trigger if exists companies_updated_at on public.companies;
create trigger companies_updated_at before update on public.companies
  for each row execute function public.update_updated_at();

drop trigger if exists trg_notify_company_step_change on public.companies;
create trigger trg_notify_company_step_change after update on public.companies
  for each row execute function public.notify_company_step_change();

drop trigger if exists trg_scheda_pdf_requested on public.scheda_pdf_requests;
create trigger trg_scheda_pdf_requested after insert on public.scheda_pdf_requests
  for each row execute function public.notify_scheda_pdf_requested();

drop trigger if exists trg_notify_agent_done on public.agent_states;
create trigger trg_notify_agent_done after update on public.agent_states
  for each row execute function public.notify_agent_done();

drop trigger if exists trg_studio_sync on public.studio_orders;
create trigger trg_studio_sync before insert or update on public.studio_orders
  for each row execute function public.studio_sync_tipi();

drop trigger if exists trg_studio_sync on public.studio_expenses;
create trigger trg_studio_sync before insert or update on public.studio_expenses
  for each row execute function public.studio_sync_tipi();

drop trigger if exists trg_studio_sync on public.studio_filaments;
create trigger trg_studio_sync before insert or update on public.studio_filaments
  for each row execute function public.studio_sync_tipi();

drop trigger if exists trg_studio_sync on public.studio_hardware;
create trigger trg_studio_sync before insert or update on public.studio_hardware
  for each row execute function public.studio_sync_tipi();


-- ────────────────────────────────────────────────────────────────────────────
-- POLICY RLS (DROP IF EXISTS + CREATE — idempotente)
-- ────────────────────────────────────────────────────────────────────────────

-- profiles (condivisa)
drop policy if exists "authenticated read" on public.profiles;
create policy "authenticated read" on public.profiles for select to authenticated using (true);
drop policy if exists "admin manages profiles" on public.profiles;
create policy "admin manages profiles" on public.profiles for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

-- companies
drop policy if exists "ia_team_read" on public.companies;
create policy "ia_team_read" on public.companies for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_update" on public.companies;
create policy "ia_team_update" on public.companies for update to authenticated
  using ((select public.current_user_role('ia_team')) = 'operatore')
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- schede_aziendali
drop policy if exists "ia_team_read" on public.schede_aziendali;
create policy "ia_team_read" on public.schede_aziendali for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- scheda_pdf_requests
drop policy if exists "ia_team_read" on public.scheda_pdf_requests;
create policy "ia_team_read" on public.scheda_pdf_requests for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_insert" on public.scheda_pdf_requests;
create policy "ia_team_insert" on public.scheda_pdf_requests for insert to authenticated
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- posts
drop policy if exists "ia_team_read" on public.posts;
create policy "ia_team_read" on public.posts for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_update" on public.posts;
create policy "ia_team_update" on public.posts for update to authenticated
  using ((select public.current_user_role('ia_team')) = 'operatore')
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- categoria_secondaria_vocabolario
drop policy if exists "ia_team_read" on public.categoria_secondaria_vocabolario;
create policy "ia_team_read" on public.categoria_secondaria_vocabolario for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_insert" on public.categoria_secondaria_vocabolario;
create policy "ia_team_insert" on public.categoria_secondaria_vocabolario for insert to authenticated
  with check ((select public.current_user_role('ia_team')) = 'operatore');

-- kpi_mensili / report_mensili / bpt_calendars (solo lettura)
drop policy if exists "ia_team_read" on public.kpi_mensili;
create policy "ia_team_read" on public.kpi_mensili for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_read" on public.report_mensili;
create policy "ia_team_read" on public.report_mensili for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_read" on public.bpt_calendars;
create policy "ia_team_read" on public.bpt_calendars for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- agent_states (scrittura solo admin)
drop policy if exists "ia_team_read" on public.agent_states;
create policy "ia_team_read" on public.agent_states for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));
drop policy if exists "ia_team_update_admin_only" on public.agent_states;
create policy "ia_team_update_admin_only" on public.agent_states for update to authenticated
  using ((select public.is_admin())) with check ((select public.is_admin()));

-- activity_log (solo lettura)
drop policy if exists "ia_team_read" on public.activity_log;
create policy "ia_team_read" on public.activity_log for select to authenticated
  using ((select public.current_user_role('ia_team')) in ('osservatore','operatore'));

-- push_subscriptions (proprietà riga, non ruolo)
drop policy if exists "push_subscriptions_read" on public.push_subscriptions;
create policy "push_subscriptions_read" on public.push_subscriptions for select to authenticated
  using ((select public.is_admin()) or user_id = (select auth.uid()));
drop policy if exists "push_subscriptions_insert" on public.push_subscriptions;
create policy "push_subscriptions_insert" on public.push_subscriptions for insert to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "push_subscriptions_update" on public.push_subscriptions;
create policy "push_subscriptions_update" on public.push_subscriptions for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "push_subscriptions_delete" on public.push_subscriptions;
create policy "push_subscriptions_delete" on public.push_subscriptions for delete to authenticated
  using ((select public.is_admin()) or user_id = (select auth.uid()));

-- user_settings / drive_cache / pipeline_states (proprietà riga, pattern preesistente)
drop policy if exists "Users see own settings" on public.user_settings;
create policy "Users see own settings" on public.user_settings for all to public
  using (auth.uid() = user_id);
drop policy if exists "own" on public.drive_cache;
create policy "own" on public.drive_cache for all to public
  using (auth.uid() = user_id);
drop policy if exists "Users see own data" on public.pipeline_states;
create policy "Users see own data" on public.pipeline_states for all to public
  using (auth.uid() = user_id);
drop policy if exists "Users can insert own data" on public.pipeline_states;
create policy "Users can insert own data" on public.pipeline_states for insert to public
  with check (auth.uid() = user_id);
drop policy if exists "Users can update own data" on public.pipeline_states;
create policy "Users can update own data" on public.pipeline_states for update to public
  using (auth.uid() = user_id);

-- studio_* (per ruolo 'studio' + proprietà all'admin su insert/update — vedi
-- docs/convenzione-rls-ruoli.md; testo identico a 20261217_studio_rls_ruoli.sql)
do $$
declare t text;
begin
  foreach t in array array['studio_orders','studio_filaments','studio_expenses','studio_hardware','studio_hardware_types','studio_projects'] loop
    execute format('drop policy if exists "studio_read" on public.%I', t);
    execute format($p$create policy "studio_read" on public.%I for select to authenticated
      using ((select public.current_user_role('studio')) in ('osservatore','operatore'))$p$, t);

    execute format('drop policy if exists "studio_insert" on public.%I', t);
    execute format($p$create policy "studio_insert" on public.%I for insert to authenticated
      with check ((select public.current_user_role('studio')) = 'operatore'
        and user_id in (select p.user_id from public.profiles p where p.is_admin))$p$, t);

    execute format('drop policy if exists "studio_update" on public.%I', t);
    execute format($p$create policy "studio_update" on public.%I for update to authenticated
      using ((select public.current_user_role('studio')) = 'operatore')
      with check ((select public.current_user_role('studio')) = 'operatore'
        and user_id in (select p.user_id from public.profiles p where p.is_admin))$p$, t);

    execute format('drop policy if exists "studio_delete" on public.%I', t);
    execute format($p$create policy "studio_delete" on public.%I for delete to authenticated
      using ((select public.current_user_role('studio')) = 'operatore')$p$, t);
  end loop;
end $$;


-- ============================================================================
-- NOTE APERTE (non risolte da questa baseline, segnalate per trasparenza)
-- ============================================================================
-- 1) drive_cache e pipeline_states: proprietà non chiara. Verificato con grep
--    sul repo GDC-DASHBOARD: zero riferimenti — non sono usate da IA TEAM.
--    Studio ha confermato di non usarle nella revisione del 16/12. Probabile
--    scaffolding di un progetto terzo (Thumbnail Generator?). Non eliminate
--    qui: solo chi le riconosce come proprie può decidere se tenerle o no.
-- 2) token_status: RLS abilitata, NESSUNA policy qui aggiunta (comportamento
--    voluto — solo service_role vi accede, bypassando RLS).
-- ============================================================================
