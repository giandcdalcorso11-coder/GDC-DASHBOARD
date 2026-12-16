-- APPLICATA su Supabase il 17/12/2026. Registro, non eseguito automaticamente.
-- ST-2 + cascate verso auth.users + vincolo mancante su studio_hardware_types.
--
-- 1) user_id obbligatorio con default auth.uid() (oggi 0 righe con user_id nullo: verificato).
-- 2) ON DELETE CASCADE -> RESTRICT: eliminare l'account admin NON deve più cancellare i dati Studio.
--    Con RESTRICT l'eliminazione dell'utente fallisce finché esistono righe studio_* a suo nome
--    (prima si trasferisce la proprietà). I collaboratori non possiedono righe (i dati sono dell'admin),
--    quindi eliminare un collaboratore continua a funzionare.
-- 3) studio_hardware_types non aveva alcun vincolo verso auth.users: aggiunto (RESTRICT).
-- Nota: profiles, user_settings, pipeline_states, drive_cache restano CASCADE (di competenza IA TEAM).

do $$
declare t text;
begin
  foreach t in array array['studio_orders','studio_filaments','studio_expenses','studio_hardware','studio_projects'] loop
    execute format('alter table public.%I alter column user_id set not null', t);
    execute format('alter table public.%I alter column user_id set default auth.uid()', t);
    execute format('alter table public.%I drop constraint %I', t, t||'_user_id_fkey');
    execute format('alter table public.%I add constraint %I foreign key (user_id) references auth.users(id) on delete restrict', t, t||'_user_id_fkey');
  end loop;
end $$;

alter table public.studio_hardware_types
  add constraint studio_hardware_types_user_id_fkey foreign key (user_id) references auth.users(id) on delete restrict;
