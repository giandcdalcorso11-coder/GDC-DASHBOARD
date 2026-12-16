-- Le funzioni create da qui in avanti non nascono più eseguibili di
-- default da anon/authenticated. Chi ne scrive una nuova deve concedere
-- EXECUTE esplicitamente a chi ne ha davvero bisogno, invece di doversi
-- ricordare di togliere il grant dopo. Non tocca le funzioni esistenti
-- (sistemate una per una nella migrazione precedente).

alter default privileges for role postgres in schema public
  revoke execute on functions from anon, authenticated;
