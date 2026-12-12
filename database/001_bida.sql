-- Run once in a dedicated BIDA project. No accounts or grades are seeded.
begin;
create table public.bida_staff (
 id uuid primary key references auth.users(id) on delete cascade
);
alter table public.bida_staff enable row level security;
revoke all on public.bida_staff from public, anon, authenticated;
grant select on public.bida_staff to authenticated;
create policy own_role on public.bida_staff for select to authenticated using(id=(select auth.uid()));
create table public.bida_roster (
 matric text primary key check(matric ~ '^[0-9]{5,12}$'),
 student_name text not null,
 section text not null check(section in ('C','D')),
 account uuid unique references auth.users(id) on delete set null,
 review_note text
);
create table public.bida_scores (
 matric text references public.bida_roster(matric) on delete restrict,
 assessment text check (assessment in ('project','quiz1','quiz2')),
 score numeric(5,2) not null check(score between 0 and case when assessment='project' then 20 else 10 end),
 released boolean not null default false,
 primary key (matric,assessment)
);
alter table public.bida_roster enable row level security;
alter table public.bida_scores enable row level security;
revoke all on public.bida_roster,public.bida_scores from public,anon,authenticated;
grant select,insert,update on public.bida_roster,public.bida_scores to authenticated;
create policy lecturer_roster on public.bida_roster for all to authenticated
using (exists(select 1 from public.bida_staff where id=(select auth.uid())))
with check (exists(select 1 from public.bida_staff where id=(select auth.uid())));
create policy lecturer_marks on public.bida_scores for all to authenticated
using (exists(select 1 from public.bida_staff where id=(select auth.uid())))
with check (exists(select 1 from public.bida_staff where id=(select auth.uid())));
-- Student output is restricted to the caller's explicitly linked account and published rows.
create function public.bida_my_results() returns table(component text,mark numeric)
language sql stable security definer set search_path='' as $$
 select s.assessment,s.score from public.bida_scores s join public.bida_roster r using(matric)
 where r.account=(select auth.uid()) and s.released;
$$;
revoke all on function public.bida_my_results() from public,anon,authenticated;
grant execute on function public.bida_my_results() to authenticated;
commit;