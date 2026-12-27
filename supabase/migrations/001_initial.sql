-- Guitar AI optional Supabase backend.
-- Apply manually to a project you own. No service-role key is used by the app.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  left_handed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_preferences (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  language text not null default 'ru' check (language in ('ru', 'en')),
  theme text not null default 'dark' check (theme in ('dark', 'light')),
  camera_enabled boolean not null default true,
  microphone_enabled boolean not null default true,
  voice_enabled boolean not null default true,
  daily_goal_minutes integer not null default 10 check (daily_goal_minutes between 1 and 240),
  a4_reference numeric not null default 440 check (a4_reference between 420 and 460),
  updated_at timestamptz not null default now()
);

create table if not exists public.instruments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  guitar_type text not null check (guitar_type in ('acoustic', 'classical', 'electric')),
  tuning text not null default 'standard',
  scale_length numeric check (scale_length is null or scale_length > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.learning_modules (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  position integer not null unique check (position >= 0)
);

create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.learning_modules(id) on delete cascade,
  slug text not null unique,
  title text not null,
  position integer not null,
  difficulty integer not null default 1 check (difficulty between 1 and 5),
  content jsonb not null default '{}'::jsonb
);

create table if not exists public.lesson_exercises (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  position integer not null,
  kind text not null check (kind in ('notes', 'chord', 'switcher', 'rhythm', 'free', 'technique')),
  target jsonb not null default '{}'::jsonb,
  bpm integer check (bpm is null or bpm between 35 and 240),
  unique (lesson_id, position)
);

create table if not exists public.chords (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  root text not null,
  quality text not null,
  difficulty integer not null default 1 check (difficulty between 1 and 5)
);

create table if not exists public.chord_voicings (
  id uuid primary key default gen_random_uuid(),
  chord_id uuid not null references public.chords(id) on delete cascade,
  strings jsonb not null,
  fingers jsonb not null,
  is_barre boolean not null default false,
  is_alternative boolean not null default false
);

create table if not exists public.practice_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  lesson_id uuid references public.lessons(id) on delete set null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  hits integer not null default 0 check (hits >= 0),
  attempts integer not null default 0 check (attempts >= 0),
  bpm integer check (bpm is null or bpm between 35 and 240),
  finished boolean not null default false,
  misses jsonb not null default '[]'::jsonb,
  errors jsonb not null default '[]'::jsonb,
  changes jsonb not null default '[]'::jsonb
);

create table if not exists public.exercise_attempts (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.practice_sessions(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  exercise_id uuid references public.lesson_exercises(id) on delete set null,
  target jsonb not null default '{}'::jsonb,
  observed jsonb not null default '{}'::jsonb,
  verdict text not null,
  confidence numeric check (confidence is null or confidence between 0 and 1),
  source text not null default 'audio',
  created_at timestamptz not null default now()
);

create table if not exists public.skill_mastery (
  user_id uuid not null references public.profiles(id) on delete cascade,
  skill text not null,
  attempts integer not null default 0 check (attempts >= 0),
  hits integer not null default 0 check (hits >= 0 and hits <= attempts),
  updated_at timestamptz not null default now(),
  primary key (user_id, skill)
);

create table if not exists public.feedback_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  session_id uuid references public.practice_sessions(id) on delete cascade,
  source text not null,
  observation jsonb not null default '{}'::jsonb,
  verdict text,
  confidence numeric check (confidence is null or confidence between 0 and 1),
  created_at timestamptz not null default now()
);

create table if not exists public.achievements (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  description text not null default ''
);

create table if not exists public.user_achievements (
  user_id uuid not null references public.profiles(id) on delete cascade,
  achievement_id uuid not null references public.achievements(id) on delete cascade,
  achieved_at timestamptz not null default now(),
  primary key (user_id, achievement_id)
);

create table if not exists public.daily_goals (
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null,
  target_minutes integer not null default 10 check (target_minutes between 1 and 240),
  actual_seconds integer not null default 0 check (actual_seconds >= 0),
  primary key (user_id, day)
);

create table if not exists public.calibration_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  instrument_id uuid references public.instruments(id) on delete cascade,
  name text not null default 'default',
  corners jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists instruments_user_idx on public.instruments(user_id);
create index if not exists lessons_module_idx on public.lessons(module_id, position);
create index if not exists exercises_lesson_idx on public.lesson_exercises(lesson_id, position);
create index if not exists voicings_chord_idx on public.chord_voicings(chord_id);
create index if not exists sessions_user_date_idx on public.practice_sessions(user_id, started_at desc);
create index if not exists attempts_session_idx on public.exercise_attempts(session_id, created_at);
create index if not exists attempts_user_idx on public.exercise_attempts(user_id, created_at desc);
create index if not exists feedback_user_idx on public.feedback_events(user_id, created_at desc);
create index if not exists calibration_user_idx on public.calibration_profiles(user_id, instrument_id);

alter table public.profiles enable row level security;
alter table public.user_preferences enable row level security;
alter table public.instruments enable row level security;
alter table public.learning_modules enable row level security;
alter table public.lessons enable row level security;
alter table public.lesson_exercises enable row level security;
alter table public.chords enable row level security;
alter table public.chord_voicings enable row level security;
alter table public.practice_sessions enable row level security;
alter table public.exercise_attempts enable row level security;
alter table public.skill_mastery enable row level security;
alter table public.feedback_events enable row level security;
alter table public.achievements enable row level security;
alter table public.user_achievements enable row level security;
alter table public.daily_goals enable row level security;
alter table public.calibration_profiles enable row level security;

-- Public educational content is readable by authenticated users; private data is owner-only.
drop policy if exists "learning_modules_read" on public.learning_modules;
create policy "learning_modules_read" on public.learning_modules for select to authenticated using (true);
drop policy if exists "lessons_read" on public.lessons;
create policy "lessons_read" on public.lessons for select to authenticated using (true);
drop policy if exists "exercises_read" on public.lesson_exercises;
create policy "exercises_read" on public.lesson_exercises for select to authenticated using (true);
drop policy if exists "chords_read" on public.chords;
create policy "chords_read" on public.chords for select to authenticated using (true);
drop policy if exists "voicings_read" on public.chord_voicings;
create policy "voicings_read" on public.chord_voicings for select to authenticated using (true);
drop policy if exists "achievements_read" on public.achievements;
create policy "achievements_read" on public.achievements for select to authenticated using (true);

drop policy if exists "profiles_owner" on public.profiles;
create policy "profiles_owner" on public.profiles for all to authenticated
  using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists "preferences_owner" on public.user_preferences;
create policy "preferences_owner" on public.user_preferences for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "instruments_owner" on public.instruments;
create policy "instruments_owner" on public.instruments for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "sessions_owner" on public.practice_sessions;
create policy "sessions_owner" on public.practice_sessions for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "attempts_owner" on public.exercise_attempts;
create policy "attempts_owner" on public.exercise_attempts for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "mastery_owner" on public.skill_mastery;
create policy "mastery_owner" on public.skill_mastery for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "feedback_owner" on public.feedback_events;
create policy "feedback_owner" on public.feedback_events for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "user_achievements_owner" on public.user_achievements;
create policy "user_achievements_owner" on public.user_achievements for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "daily_goals_owner" on public.daily_goals;
create policy "daily_goals_owner" on public.daily_goals for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "calibration_owner" on public.calibration_profiles;
create policy "calibration_owner" on public.calibration_profiles for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
