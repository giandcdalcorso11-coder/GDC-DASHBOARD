-- Aggiunge user_id a push_subscriptions per poter scopare le policy RLS
-- alla proprietà della riga (prima non c'era modo di distinguere "il mio
-- dispositivo" da "il dispositivo di un altro collaboratore").
-- Backfill: le 3 subscription esistenti al momento della migrazione sono
-- tutte di Gianluca (unico account con dispositivi reali registrati).

alter table public.push_subscriptions
  add column if not exists user_id uuid references auth.users(id) on delete cascade;

update public.push_subscriptions
set user_id = 'ba208d80-0900-4641-b8de-043fc34dbbee'
where user_id is null;

create index if not exists push_subscriptions_user_id_idx on public.push_subscriptions(user_id);
