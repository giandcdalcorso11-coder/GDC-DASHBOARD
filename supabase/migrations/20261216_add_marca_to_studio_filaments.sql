-- Marca delle bobine (GDC STUDIO > Magazzino). Applicata su Supabase il 16/12/2026.
alter table public.studio_filaments add column if not exists marca text;
-- Backfill dalle indicazioni di Gianluca: prime due bobine storiche Bambu Lab,
-- TPU Geetech, Verde Acqua Deeplee, ultimo PLA nero eSUN, tutto il resto SUNLU.
update public.studio_filaments set marca = case
  when id in (1,2) then 'Bambu Lab'
  when id = 24 then 'Geetech'
  when id = 15 then 'Deeplee'
  when id = 1795000000001 then 'eSUN'
  else 'SUNLU' end;
