-- XLMR community poll: one vote per Stellar public wallet.
-- Run this script once in Supabase SQL Editor.

create table if not exists public.xlmr_community_votes (
  id uuid primary key default gen_random_uuid(),
  wallet_address text not null unique
    check (wallet_address ~ '^G[A-Z2-7]{55}$'),
  choice text not null check (
    choice in ('transport','shopping','payments','loyalty','community')
  ),
  created_at timestamptz not null default now()
);

alter table public.xlmr_community_votes enable row level security;

-- No direct public table access: wallet addresses remain private.
revoke all on public.xlmr_community_votes from anon, authenticated;

create or replace function public.submit_xlmr_community_vote(
  p_wallet_address text,
  p_choice text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_wallet_address is null
     or p_wallet_address !~ '^G[A-Z2-7]{55}$' then
    raise exception 'Geçerli bir Stellar public wallet adresi girin.';
  end if;

  if p_choice not in ('transport','shopping','payments','loyalty','community') then
    raise exception 'Geçersiz oylama seçeneği.';
  end if;

  insert into public.xlmr_community_votes (wallet_address, choice)
  values (p_wallet_address, p_choice);
exception
  when unique_violation then
    raise exception 'Bu cüzdan adresiyle daha önce oy kullanılmış.';
end;
$$;

create or replace function public.get_xlmr_community_vote_results()
returns table(choice text, vote_count bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select v.choice, count(*)::bigint
  from public.xlmr_community_votes v
  group by v.choice;
$$;

revoke all on function public.submit_xlmr_community_vote(text,text) from public;
revoke all on function public.get_xlmr_community_vote_results() from public;
grant execute on function public.submit_xlmr_community_vote(text,text) to anon, authenticated;
grant execute on function public.get_xlmr_community_vote_results() to anon, authenticated;
