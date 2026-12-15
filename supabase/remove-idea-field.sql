-- Run once in Supabase SQL Editor to remove the required campaign idea field.
alter table public.xlmr_applications
  alter column xlmr_idea drop not null;

alter table public.xlmr_applications
  drop constraint if exists xlmr_applications_xlmr_idea_check;
