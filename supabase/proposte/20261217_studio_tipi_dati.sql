-- PROPOSTA — NON APPLICATA. ST-1: importi numerici e date, senza perdere nulla.
-- Approccio additivo: le colonne testo originali NON vengono toccate; si aggiungono colonne tipizzate
-- più un trigger che le tiene allineate finché il frontend scrive ancora testo. Solo dopo che il frontend
-- avrà migrato (e controllato) si potranno eliminare le vecchie colonne, con un'altra migrazione.
--
-- Date parziali (es. "04/2026", "2025", "2026"): NON vengono forzate. Il testo resta; la colonna `data_prec`
-- dice con quale precisione è nota ('giorno' | 'mese' | 'anno') e `data_date` contiene il primo giorno
-- del periodo (da leggere sempre insieme a data_prec).

create or replace function public.studio_parse_data(t text, out d date, out prec text)
language plpgsql immutable set search_path = public as $$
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
  d := null; prec := null;   -- formato strano: resta solo il testo
end $$;

create or replace function public.studio_parse_num(t text) returns numeric
language sql immutable set search_path = public as $$
  select case when btrim(replace(coalesce(t,''), ',', '.')) ~ '^\d+(\.\d+)?$'
              then btrim(replace(t, ',', '.'))::numeric(10,2) end
$$;

-- Esecuzione esplicita (dopo l'eventuale ALTER DEFAULT PRIVILEGES di IA TEAM le nuove funzioni non nascono più aperte):
-- le due funzioni di parsing sono chiamate dal trigger con i privilegi di chi scrive (authenticated).
grant execute on function public.studio_parse_data(text) to authenticated, service_role;
grant execute on function public.studio_parse_num(text) to authenticated, service_role;

alter table public.studio_orders
  add column prezzo_num numeric(10,2), add column pezzi_num integer,
  add column data_date date, add column data_prec text check (data_prec in ('giorno','mese','anno'));
alter table public.studio_expenses
  add column importo_num numeric(10,2),
  add column data_date date, add column data_prec text check (data_prec in ('giorno','mese','anno'));
alter table public.studio_filaments
  add column data_date date, add column data_prec text check (data_prec in ('giorno','mese','anno'));
alter table public.studio_hardware
  add column data_date date, add column data_prec text check (data_prec in ('giorno','mese','anno'));

-- Backfill
update public.studio_orders set prezzo_num = public.studio_parse_num(prezzo),
  pezzi_num = case when pezzi ~ '^\d+$' then pezzi::int end,
  data_date = (public.studio_parse_data(data)).d, data_prec = (public.studio_parse_data(data)).prec;
update public.studio_expenses set importo_num = public.studio_parse_num(importo),
  data_date = (public.studio_parse_data(data)).d, data_prec = (public.studio_parse_data(data)).prec;
update public.studio_filaments set data_date = (public.studio_parse_data(data)).d, data_prec = (public.studio_parse_data(data)).prec;
update public.studio_hardware set data_date = (public.studio_parse_data(data)).d, data_prec = (public.studio_parse_data(data)).prec;

-- Allineamento automatico finché il frontend scrive il testo
create or replace function public.studio_sync_tipi() returns trigger
language plpgsql set search_path = public as $$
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
revoke execute on function public.studio_sync_tipi() from public, anon, authenticated;

create trigger trg_studio_sync before insert or update on public.studio_orders for each row execute function public.studio_sync_tipi();
create trigger trg_studio_sync before insert or update on public.studio_expenses for each row execute function public.studio_sync_tipi();
create trigger trg_studio_sync before insert or update on public.studio_filaments for each row execute function public.studio_sync_tipi();
create trigger trg_studio_sync before insert or update on public.studio_hardware for each row execute function public.studio_sync_tipi();
