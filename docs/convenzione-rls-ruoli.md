# Convenzione RLS basata sui ruoli (Studio → riusabile da IA TEAM)

Stato: **applicata su Studio il 17/12/2026** (`supabase/migrations/20261217_studio_rls_ruoli.sql`); verificata sul database reale con i 5 casi.

## 1. Come funziona `current_user_role(area text)`
Funzione `SECURITY DEFINER`, `search_path=public`, legge `public.profiles` per `auth.uid()`:

| Chi chiama | Risultato |
|---|---|
| `profiles.is_admin = true` | `'operatore'` per **qualunque** area |
| altrimenti, `area='ia_team'` | `profiles.ia_team_ruolo` |
| altrimenti, `area='studio'` | `profiles.studio_ruolo` |
| nessun profilo, area sconosciuta, utente anonimo (`auth.uid()` nullo) | `'nessuno'` |

Valori possibili: `'nessuno'`, `'osservatore'`, `'operatore'`. **L'admin è già `'operatore'`: nelle policy non serve controllare `is_admin()` a parte.** (`is_admin()` serve solo dove un'azione è riservata all'admin e non a un semplice operatore, es. la gestione account.)

## 2. Regola standard per le policy
- **Lettura** (`SELECT`): `current_user_role('<area>') in ('osservatore','operatore')`
- **Scrittura** (`INSERT`/`UPDATE`/`DELETE`): `current_user_role('<area>') = 'operatore'`
- Sempre `TO authenticated`. Mai `TO public` (include `anon`).
- Chiamare la funzione dentro `(select ...)`: Postgres la valuta una volta per query invece che per riga.
- Una policy per operazione (`<area>_read`, `<area>_insert`, `<area>_update`, `<area>_delete`). Niente policy `ALL` duplicate: la `"own"` (ALL) accanto a quelle per operazione è ridondante e va tolta.
- Dove i dati appartengono a un proprietario (qui: l'admin), in scrittura aggiungere `and user_id in (select p.user_id from public.profiles p where p.is_admin)` a `WITH CHECK`, così un collaboratore non crea righe a nome proprio.

## 3. Modello da copiare (sostituire `<area>` e `<tabella>`)
```sql
create policy "<area>_read"   on public.<tabella> for select to authenticated
  using ((select public.current_user_role('<area>')) in ('osservatore','operatore'));
create policy "<area>_insert" on public.<tabella> for insert to authenticated
  with check ((select public.current_user_role('<area>')) = 'operatore');
create policy "<area>_update" on public.<tabella> for update to authenticated
  using ((select public.current_user_role('<area>')) = 'operatore')
  with check ((select public.current_user_role('<area>')) = 'operatore');
create policy "<area>_delete" on public.<tabella> for delete to authenticated
  using ((select public.current_user_role('<area>')) = 'operatore');
```
Per IA TEAM: `<area>` = `'ia_team'`. Tabelle condivise tra le aree vanno decise caso per caso (nessuna regola automatica).

## 4. Test obbligatorio dei 5 casi (eseguito su Studio, dentro una transazione annullata)
Si simula l'utente con `set local role authenticated` + `set_config('request.jwt.claims', '{"sub":"<uuid>","role":"authenticated"}', true)`; per l'anonimo `set local role anon`. Il ruolo del collaboratore di prova si cambia con `update profiles` dentro la stessa transazione, poi `rollback`.

Risultati attesi (e ottenuti su `studio_orders`; 33 righe + 1 riga di prova):

| Caso | SELECT | INSERT (user_id admin) | INSERT (user_id proprio, non admin) | UPDATE | DELETE |
|---|---|---|---|---|---|
| admin | tutte | ok | ok | ok | ok |
| operatore | tutte | ok | **rifiutato** | ok | ok |
| osservatore | tutte | **rifiutato** | rifiutato | 0 righe | 0 righe |
| nessuno | 0 righe | rifiutato | rifiutato | 0 righe | 0 righe |
| anonimo | 0 righe | rifiutato | rifiutato | 0 righe | 0 righe |

## 5. Attenzioni
- UPDATE e DELETE fuori policy **non danno errore**: toccano 0 righe. Il frontend deve controllare le righe restituite (`Prefer: return=representation`) — vedi `sbPatch`/`sbDel` in `gdc_studio.html`.
- Un INSERT rifiutato risponde **403 con `code: "42501"`**: non è una sessione scaduta (quella è 401). Il frontend non deve fare logout su 403+42501.
- Non revocare `EXECUTE` su `current_user_role()` / `is_admin()`: le policy le chiamano come `authenticated`. Si può revocare solo ad `anon` (le policy `TO authenticated` non vengono valutate per `anon`).
- La subquery su `profiles` nel `WITH CHECK` presuppone che `profiles` resti leggibile da `authenticated`. Se IA TEAM restringe la lettura di `profiles` (oggi la policy è `TO public` con `using (true)`), va sostituita con una funzione `SECURITY DEFINER` dedicata.
