-- Strive database: training, nutrition and body metrics.
-- Run once in a new Supabase project (SQL editor), then put the project URL and publishable key in config/local.env.
-- There is no sign-in: Strive is a personal app and the key in your (never committed) local.env is the credential.

create table public.profile (
  id integer primary key default 1 check (id = 1),
  name text,
  height_cm numeric,
  birth_year integer,
  sex text check (sex = any (array['male','female'])),
  goal text,
  kcal_target integer,
  protein_g_target integer,
  carbs_g_target integer,
  fat_g_target integer,
  timezone text not null default 'Asia/Jakarta',
  updated_at timestamptz not null default now()
);

create table public.exercises (
  id bigint generated always as identity primary key,
  name text not null unique,
  primary_muscle text not null check (primary_muscle = any (array['chest','back','lats','traps','front_delts','side_delts',
    'rear_delts','biceps','triceps','quads','hamstrings','glutes','adductors','abductors','calves','abs','obliques','full_body','cardio'])),
  secondary_muscles text[] not null default '{}',
  equipment text check (equipment = any (array['barbell','dumbbell','machine','cable','smith','bodyweight','other'])),
  hevy_template_id text unique,
  notes text,
  created_at timestamptz not null default now()
);

create table public.programs (
  id bigint generated always as identity primary key,
  name text not null,
  description text,
  started_on date,
  ended_on date,
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.program_days (
  id bigint generated always as identity primary key,
  program_id bigint not null references public.programs(id),
  day_order integer not null,
  name text not null
);

create table public.program_exercises (
  id bigint generated always as identity primary key,
  program_day_id bigint not null references public.program_days(id),
  exercise_id bigint not null references public.exercises(id),
  position integer not null,
  sets integer not null,
  rep_min integer not null,
  rep_max integer not null,
  target_rir integer not null default 1,
  rest_seconds integer not null,
  notes text
);

create table public.workouts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  program_day_id bigint references public.program_days(id),
  started_at timestamptz not null,
  ended_at timestamptz,
  source text not null default 'chat' check (source = any (array['chat','hevy_import','app','watch'])),
  hevy_id uuid unique,
  notes text,
  created_at timestamptz not null default now()
);

create table public.workout_sets (
  id bigint generated always as identity primary key,
  workout_id uuid not null references public.workouts(id) on delete cascade,
  exercise_id bigint not null references public.exercises(id),
  exercise_order integer not null,
  set_order integer not null,
  set_type text not null default 'normal' check (set_type = any (array['warmup','normal','failure','dropset'])),
  weight_kg numeric,
  reps integer,
  rir numeric,
  duration_seconds integer,
  notes text
);

create table public.meals (
  id bigint generated always as identity primary key,
  eaten_at timestamptz not null default now(),
  meal_type text check (meal_type = any (array['breakfast','lunch','dinner','snack','pre_workout','post_workout','drink'])),
  description text not null,
  calories numeric not null,
  protein_g numeric not null default 0,
  carbs_g numeric not null default 0,
  fat_g numeric not null default 0,
  fiber_g numeric,
  estimate_source text not null default 'manual' check (estimate_source = any (array['photo','label','manual','database'])),
  confidence text check (confidence = any (array['low','medium','high'])),
  notes text,
  created_at timestamptz not null default now()
);

create table public.supplements (
  id bigint generated always as identity primary key,
  taken_at timestamptz not null default now(),
  name text not null,
  dose_amount numeric,
  dose_unit text,
  calories numeric not null default 0,
  protein_g numeric not null default 0,
  carbs_g numeric not null default 0,
  fat_g numeric not null default 0,
  notes text
);

create table public.body_metrics (
  id bigint generated always as identity primary key,
  measured_at timestamptz not null default now(),
  weight_kg numeric,
  waist_cm numeric,
  body_fat_pct numeric,
  notes text
);

-- Access: row-level security on, with one policy per table that lets the app's key read and write. Anyone holding
-- your project URL and publishable key can therefore use this data: keep config/local.env and your builds private.
do $$
declare t text;
begin
  foreach t in array array['profile','exercises','programs','program_days','program_exercises',
                           'workouts','workout_sets','meals','supplements','body_metrics'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy "strive app" on public.%I for all to anon, authenticated using (true) with check (true)', t);
  end loop;
end $$;

-- Your targets (edit): the Nutrition tab measures against these
insert into public.profile (name, kcal_target, protein_g_target, carbs_g_target, fat_g_target)
values ('You', 2300, 170, 250, 70);
