-- Table and weekly view for the "Weekly lead quality check-in" workflow.
-- Run once in the Supabase SQL editor (Postgres 15+).

create table if not exists lead_quality_checkins (
  id                  bigint generated always as identity primary key,
  created_at          timestamptz not null default now(),
  consultant          text not null,
  week_start          date not null,  -- Monday of the week, Europe/London
  general_quality     smallint not null check (general_quality between 0 and 100),
  outside_location    smallint not null check (outside_location between 0 and 100),
  overage_maintenance smallint not null check (overage_maintenance between 0 and 100),
  poor_english        smallint not null check (poor_english between 0 and 100),
  very_good_english   smallint not null check (very_good_english between 0 and 100),
  best_countries      text[] not null default '{}',
  worst_countries     text[] not null default '{}',
  missing_cities      text[] not null default '{}',
  busy_new_leads      smallint not null check (busy_new_leads between 0 and 100),
  busy_general        smallint not null check (busy_general between 0 and 100),
  -- One check-in per consultant per week. A second one is rejected
  -- and the workflow shows the "Not saved" page.
  unique (consultant, week_start)
);

-- The workflow writes with the service key. RLS with no policies keeps the table, and the
-- security_invoker views below, closed to the public API keys.
alter table lead_quality_checkins enable row level security;

-- One row per week: team averages and how many consultants answered.
create or replace view weekly_lead_quality with (security_invoker = true) as
select
  week_start,
  count(*)                                as answers,
  round(avg(general_quality))             as general_quality,
  round(avg(outside_location))            as outside_location,
  round(avg(overage_maintenance))         as overage_maintenance,
  round(avg(poor_english))                as poor_english,
  round(avg(very_good_english))           as very_good_english,
  round(avg(busy_new_leads))              as busy_new_leads,
  round(avg(busy_general))                as busy_general
from lead_quality_checkins
group by week_start
order by week_start desc;

-- Countries named as best, with how many consultants named them each week.
create or replace view weekly_best_countries with (security_invoker = true) as
select week_start, country, count(*) as mentions
from lead_quality_checkins, unnest(best_countries) as country
group by week_start, country
order by week_start desc, mentions desc;
