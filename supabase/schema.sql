-- XLMR campaign application database
-- Run this entire file in Supabase SQL Editor for your project.

create table if not exists public.campaign_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.xlmr_applications (
  id uuid primary key default gen_random_uuid(),
  wallet_address text not null unique,
  x_username text,
  telegram_username text,
  xlmr_idea text not null check (length(trim(xlmr_idea)) >= 30 and length(xlmr_idea) <= 1500),
  task_follow_x boolean not null default false,
  task_join_telegram boolean not null default false,
  task_like_post boolean not null default false,
  task_repost boolean not null default false,
  task_visit_website boolean not null default false,
  terms_accepted boolean not null default false,
  reward_amount numeric(20,0) not null default 20000,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'paid')),
  admin_note text,
  txid text,
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  constraint wallet_address_stellar_format
    check (wallet_address ~ '^G[A-Z2-7]{55}$'),
  constraint reward_is_fixed check (reward_amount = 20000),
  constraint terms_must_be_accepted check (terms_accepted = true),
  constraint txid_required_when_paid check (status <> 'paid' or (txid is not null and length(trim(txid)) > 0))
);

create index if not exists xlmr_applications_status_created_idx
  on public.xlmr_applications (status, created_at desc);

alter table public.campaign_admins enable row level security;
alter table public.xlmr_applications enable row level security;

create or replace function public.is_xlmr_campaign_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.campaign_admins
    where user_id = auth.uid()
  );
$$;

revoke all on function public.is_xlmr_campaign_admin() from public;
grant execute on function public.is_xlmr_campaign_admin() to anon, authenticated;

-- Applicants can submit, but cannot read, change, or delete applications.
grant insert on public.xlmr_applications to anon, authenticated;

drop policy if exists "Public can submit pending applications" on public.xlmr_applications;
create policy "Public can submit pending applications"
on public.xlmr_applications
for insert
to anon, authenticated
with check (
  status = 'pending'
  and reward_amount = 20000
  and terms_accepted = true
  and txid is null
  and paid_at is null
  and reviewed_by is null
  and reviewed_at is null
  and admin_note is null
);

-- Only explicitly registered campaign admins can inspect or manage applications.
grant select, update on public.xlmr_applications to authenticated;

drop policy if exists "Admins can view applications" on public.xlmr_applications;
create policy "Admins can view applications"
on public.xlmr_applications
for select
to authenticated
using (public.is_xlmr_campaign_admin());

drop policy if exists "Admins can update applications" on public.xlmr_applications;
create policy "Admins can update applications"
on public.xlmr_applications
for update
to authenticated
using (public.is_xlmr_campaign_admin())
with check (public.is_xlmr_campaign_admin());

-- No public policy is created for campaign_admins.
-- Add the admin user only after creating that user in Supabase Authentication:
-- insert into public.campaign_admins (user_id)
-- values ('PASTE_AUTH_USER_UUID_HERE');


-- Add the community idea field to an already-created campaign table.
alter table public.xlmr_applications
  add column if not exists xlmr_idea text;
