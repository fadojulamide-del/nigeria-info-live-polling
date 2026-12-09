-- Nigeria Info live polling database. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.polls (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text not null default 'General',
  question text not null,
  poll_type text not null default 'single_choice' check (poll_type in ('single_choice','rating','word_cloud')),
  options jsonb not null default '[]'::jsonb,
  status text not null default 'draft' check (status in ('draft','open','closed')),
  results_published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.votes (
  id uuid primary key default gen_random_uuid(),
  poll_id uuid not null references public.polls(id) on delete cascade,
  voter_id text not null,
  audience text not null check (audience in ('venue','online')),
  answer text not null,
  created_at timestamptz not null default now(),
  unique (poll_id, voter_id)
);
create index if not exists votes_poll_idx on public.votes(poll_id);

-- Keep only one live question open at a time. Opening a new poll closes the previous one.
create or replace function public.close_other_open_polls() returns trigger
language plpgsql security definer set search_path=public as $$
begin
  if new.status='open' then
    update public.polls set status='closed' where id<>new.id and status='open';
  end if;
  return new;
end; $$;
drop trigger if exists one_open_poll_at_a_time on public.polls;
create trigger one_open_poll_at_a_time before insert or update of status on public.polls
for each row execute function public.close_other_open_polls();

alter table public.admins enable row level security;
alter table public.polls enable row level security;
alter table public.votes enable row level security;

-- Admin membership is assigned manually in SQL after creating an Auth user.
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path=public as $$
  select exists(select 1 from public.admins where user_id=auth.uid());
$$;

create policy "public can read open polls" on public.polls for select to anon, authenticated using (status='open' or public.is_admin());
create policy "admins manage polls" on public.polls for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "admins read votes" on public.votes for select to authenticated using (public.is_admin());

-- No direct public insert/update/delete access to votes. Voting is only through this function.
create or replace function public.cast_vote(p_poll_id uuid,p_voter_id text,p_audience text,p_answer text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p public.polls%rowtype;
begin
  if p_voter_id is null or length(p_voter_id)<16 or length(p_voter_id)>100 then return jsonb_build_object('ok',false,'message','Invalid voter session.'); end if;
  if p_audience not in ('venue','online') then return jsonb_build_object('ok',false,'message','Choose how you are watching.'); end if;
  select * into p from public.polls where id=p_poll_id;
  if not found or p.status<>'open' then return jsonb_build_object('ok',false,'message','This poll is not open.'); end if;
  if not exists(select 1 from jsonb_array_elements_text(p.options) x where x=p_answer) then return jsonb_build_object('ok',false,'message','That answer is not a valid option.'); end if;
  begin
    insert into public.votes(poll_id,voter_id,audience,answer) values(p_poll_id,p_voter_id,p_audience,p_answer);
  exception when unique_violation then
    return jsonb_build_object('ok',false,'message','A vote from this browser has already been recorded for this poll.');
  end;
  return jsonb_build_object('ok',true);
end; $$;
revoke all on function public.cast_vote(uuid,text,text,text) from public;
grant execute on function public.cast_vote(uuid,text,text,text) to anon, authenticated;

create or replace function public.get_poll_results(p_poll_id uuid,p_audience text default 'all')
returns jsonb language plpgsql security definer set search_path=public as $$
declare p public.polls%rowtype; total_count integer; result_rows jsonb;
begin
  select * into p from public.polls where id=p_poll_id;
  if not found then return jsonb_build_object('allowed',false); end if;
  if not p.results_published and not public.is_admin() then return jsonb_build_object('allowed',false); end if;
  if p_audience not in ('all','venue','online') then return jsonb_build_object('allowed',false); end if;
  select count(*) into total_count from public.votes where poll_id=p_poll_id and (p_audience='all' or audience=p_audience);
  select coalesce(jsonb_agg(jsonb_build_object('option',opt,'votes',cnt,'percentage',case when total_count=0 then 0 else round(cnt*100.0/total_count,1) end) order by ord),'[]'::jsonb)
  into result_rows from (select opt,ord,count(v.id)::integer cnt from jsonb_array_elements_text(p.options) with ordinality a(opt,ord) left join public.votes v on v.poll_id=p_poll_id and v.answer=opt and (p_audience='all' or v.audience=p_audience) group by opt,ord) q;
  return jsonb_build_object('allowed',true,'total',total_count,'results',result_rows);
end; $$;
revoke all on function public.get_poll_results(uuid,text) from public;
grant execute on function public.get_poll_results(uuid,text) to anon, authenticated;

create or replace function public.admin_export_votes()
returns table(poll_question text,category text,audience text,answer text,created_at timestamptz)
language sql security definer set search_path=public as $$
 select p.question,p.category,v.audience,v.answer,v.created_at from public.votes v join public.polls p on p.id=v.poll_id where public.is_admin() order by v.created_at;
$$;
revoke all on function public.admin_export_votes() from public;
grant execute on function public.admin_export_votes() to authenticated;

-- Enable Realtime for poll and vote changes (run if not already included).
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='polls') then
    alter publication supabase_realtime add table public.polls;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='votes') then
    alter publication supabase_realtime add table public.votes;
  end if;
end $$;
