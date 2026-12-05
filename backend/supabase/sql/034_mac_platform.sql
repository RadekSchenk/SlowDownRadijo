-- The Mac app (Mac Catalyst, docs/mac.md): its listening stats' app version
-- ends in "mac", as Android's ends in "android". Registrations from it count
-- as platform "mac" in the station's statistics (024_account_stats.sql).
--
-- The same columns as before, so `create or replace` keeps the grants.
-- Run after 033. Safe to re-run.

create or replace view account_stats_daily as
  select (p.registered_at at time zone 'Europe/Prague')::date as day,
         case when l.app_version ilike '%android%' then 'android'
              when l.app_version ilike '%mac' then 'mac'
              when l.app_version is not null then 'ios'
              else 'unknown' end as platform,
         coalesce(i.provider, 'unknown') as method,
         count(*)::int as registrations
  from profiles p
  left join listeners l on l.id = p.id
  left join lateral (
    select provider from auth.identities
    where user_id = p.id and provider <> 'anonymous'
    order by created_at limit 1
  ) i on true
  where p.registered_at is not null
  group by 1, 2, 3;
