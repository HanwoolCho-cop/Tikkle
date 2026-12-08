create table public.quiz_devices (
  id text primary key check (id ~ '^[a-f0-9]{32}$'),
  user_id uuid not null references auth.users (id) on delete cascade,
  fcm_fid text not null check (length(fcm_fid) between 10 and 256),
  enabled boolean not null default false,
  morning_minute integer check (morning_minute between 0 and 1439),
  noon_minute integer check (noon_minute between 0 and 1439),
  evening_minute integer check (evening_minute between 0 and 1439)
);

create table public.quiz_completions (
  user_id uuid not null references auth.users (id) on delete cascade,
  quiz_date date not null,
  slot text not null check (slot in ('morning', 'noon', 'evening')),
  primary key (user_id, quiz_date, slot)
);

create table public.quiz_deliveries (
  device_id text not null references public.quiz_devices (id) on delete cascade,
  quiz_date date not null,
  slot text not null check (slot in ('morning', 'noon', 'evening')),
  status text not null check (status in ('claimed', 'retry', 'sent', 'invalid', 'expired', 'failed')),
  attempt integer not null default 1,
  retry_at timestamptz not null,
  primary key (device_id, quiz_date, slot)
);

alter table public.quiz_devices enable row level security;
alter table public.quiz_completions enable row level security;
alter table public.quiz_deliveries enable row level security;

revoke all on public.quiz_devices, public.quiz_completions, public.quiz_deliveries from public, anon, authenticated;
grant select, insert, update on public.quiz_devices to authenticated;
grant select, insert on public.quiz_completions to authenticated;
grant select, insert, update on public.quiz_devices, public.quiz_deliveries to service_role;
grant select on public.quiz_completions to service_role;

create policy "Own installation" on public.quiz_devices
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Read own completions" on public.quiz_completions
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Submit own quiz" on public.quiz_completions
  for insert to authenticated with check ((select auth.uid()) = user_id);

create function public.claim_due_quizzes(batch_size integer default 40)
returns table (
  device_id text, quiz_date date, slot text, fcm_fid text, attempt integer, expires_at timestamptz
)
language sql
set search_path = ''
as $function$
  with moment as (
    select (statement_timestamp() at time zone 'Asia/Seoul')::date as local_date
  ), due as (
    select d.id as device_id, m.local_date as quiz_date, s.slot, d.fcm_fid,
      ((m.local_date + make_interval(mins => s.minute)) at time zone 'Asia/Seoul') as due_at
    from public.quiz_devices d
    cross join moment m
    cross join lateral (values
      ('morning', d.morning_minute), ('noon', d.noon_minute), ('evening', d.evening_minute)
    ) s(slot, minute)
    where d.enabled and s.minute is not null
      and not exists (
        select 1 from public.quiz_completions c
        where c.user_id = d.user_id and c.quiz_date = m.local_date and c.slot = s.slot
      )
  ), eligible as (
    select d.*
    from due d
    left join public.quiz_deliveries j
      on j.device_id = d.device_id and j.quiz_date = d.quiz_date and j.slot = d.slot
    where d.due_at <= statement_timestamp()
      and d.due_at + interval '30 minutes' > statement_timestamp()
      and (j.device_id is null or (
        j.status in ('retry', 'claimed') and j.attempt < 3 and j.retry_at <= statement_timestamp()
      ))
    order by d.due_at, d.device_id, d.slot
    limit greatest(0, least(batch_size, 100))
  ), claimed as (
    insert into public.quiz_deliveries as job (device_id, quiz_date, slot, status, retry_at)
    select e.device_id, e.quiz_date, e.slot, 'claimed', statement_timestamp() + interval '2 minutes'
    from eligible e
    on conflict (device_id, quiz_date, slot) do update
      set status = 'claimed', attempt = job.attempt + 1, retry_at = excluded.retry_at
      where job.status in ('retry', 'claimed') and job.attempt < 3
        and job.retry_at <= statement_timestamp()
    returning job.device_id, job.quiz_date, job.slot, job.attempt
  )
  select c.device_id, c.quiz_date, c.slot, e.fcm_fid, c.attempt, e.due_at + interval '30 minutes'
  from claimed c
  join eligible e on e.device_id = c.device_id and e.quiz_date = c.quiz_date and e.slot = c.slot
$function$;

create function public.finish_quiz_delivery(
  target_id text, target_date date, target_slot text, target_fid text,
  attempt_number integer, result_status text, retry_delay integer default 60
)
returns void
language plpgsql
set search_path = ''
as $function$
begin
  if result_status is null or result_status not in ('retry', 'sent', 'invalid', 'expired', 'failed') then
    raise exception 'Invalid delivery status';
  end if;
  update public.quiz_deliveries
    set status = result_status, retry_at = now() + make_interval(secs => greatest(60, retry_delay))
    where device_id = target_id and quiz_date = target_date and slot = target_slot
      and attempt = attempt_number and status = 'claimed';
  if found and result_status = 'invalid' then
    update public.quiz_devices set enabled = false
      where id = target_id and fcm_fid = target_fid;
  end if;
end
$function$;

revoke execute on function public.claim_due_quizzes(integer) from public, anon, authenticated;
revoke execute on function public.finish_quiz_delivery(text,date,text,text,integer,text,integer) from public, anon, authenticated;
grant execute on function public.claim_due_quizzes(integer) to service_role;
grant execute on function public.finish_quiz_delivery(text,date,text,text,integer,text,integer) to service_role;
