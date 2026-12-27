-- Apply after 001. Composite ownership is enforced even for bulk imports.
alter table public.practice_sessions
  add column lesson_slug text check (length(lesson_slug) between 1 and 80),
  add constraint practice_owner_key unique (user_id,id),
  add constraint session_consistent check (hits <= attempts and
    (finished_at is null or finished_at >= started_at) and
    jsonb_typeof(misses)='array' and jsonb_typeof(errors)='array' and jsonb_typeof(changes)='array');
alter table public.instruments add constraint instrument_owner_key unique (user_id,id);
alter table public.exercise_attempts
  add constraint attempt_own_session foreign key (user_id,session_id)
    references public.practice_sessions(user_id,id) on delete cascade;
alter table public.feedback_events
  add constraint feedback_own_session foreign key (user_id,session_id)
    references public.practice_sessions(user_id,id) on delete cascade;
alter table public.calibration_profiles
  add constraint calibration_own_instrument foreign key (user_id,instrument_id)
    references public.instruments(user_id,id) on delete cascade;
create index feedback_by_session on public.feedback_events(user_id,session_id);
create index sessions_lesson on public.practice_sessions(lesson_id);
create index attempts_exercise on public.exercise_attempts(exercise_id);

grant usage on schema public to authenticated;
grant select on public.learning_modules,public.lessons,public.lesson_exercises,public.chords,
  public.chord_voicings,public.achievements to authenticated;
grant select,insert,update,delete on public.profiles,public.user_preferences,public.instruments,
  public.practice_sessions,public.exercise_attempts,public.skill_mastery,public.feedback_events,
  public.user_achievements,public.daily_goals,public.calibration_profiles to authenticated;

-- Only the edge function may increment these counters. No audio, IPs or prompts.
create table public.coach_limits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  amount int not null check (amount>0)
);
alter table public.coach_limits enable row level security;
revoke all on public.coach_limits from public,anon,authenticated;
grant select,insert,update,delete on public.coach_limits to service_role;
create or replace function public.consume_coach_request(uid uuid)
returns boolean language sql volatile security invoker set search_path = ''
as $$
  with incremented as (
    insert into public.coach_limits as c values (uid,date_trunc('minute',now()),1)
    on conflict (user_id) do update set
      window_start=excluded.window_start,
      amount=case when c.window_start=excluded.window_start then c.amount+1 else 1 end
    returning amount
  ) select amount<=8 from incremented;
$$;
revoke all on function public.consume_coach_request(uuid) from public,anon,authenticated;
grant execute on function public.consume_coach_request(uuid) to service_role;
