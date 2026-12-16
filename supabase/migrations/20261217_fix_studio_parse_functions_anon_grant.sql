-- Trovato controllando (su richiesta di Gianluca) le migrazioni ST-1/ST-2 di
-- Studio: studio_parse_data/studio_parse_num risultavano eseguibili da anon,
-- nonostante il commento nella loro migrazione dichiarasse l'intento di
-- concederle solo ad authenticated+service_role.
--
-- Causa reale, importante per il futuro: l'ALTER DEFAULT PRIVILEGES FOR ROLE
-- postgres applicato il 16/12 (vedi 20261216_alter_default_privileges_
-- functions.sql) NON copre questo caso. Esiste un secondo default ACL per il
-- ruolo "supabase_admin" (public, defaclobjtype 'f') che concede ancora
-- anon/authenticated di default sulle funzioni — e non è modificabile da qui:
-- "ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin" risponde
-- "permission denied to change default privileges" (gestito da Supabase,
-- non dal proprietario del progetto). Significa che il fix del 16/12 NON
-- previene in modo affidabile che le funzioni future nascano aperte, se
-- create tramite gli strumenti di migrazione standard — ogni nuova funzione
-- SECURITY DEFINER va comunque controllata e corretta singolarmente, come
-- fatto qui.

revoke execute on function public.studio_parse_data(text) from anon;
revoke execute on function public.studio_parse_num(text) from anon;
