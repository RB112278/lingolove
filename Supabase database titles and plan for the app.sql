-- =========================
-- SCHEMA: LingoLove (public)
-- =========================

-- ---------- ENUMS ----------
create type gender as enum ('male','female','nonbinary','unspecified');
create type language_code as enum ('es-LA','fr-FR','en-US');
create type subscription_tier as enum ('free','premium','elite');
create type session_mode as enum ('flirt','teach','audit','rematch_offer','new_intro');
create type emotion as enum ('neutral','playful','flirty','encouraging','serious','teasing','romantic');
create type correction_style as enum ('gentle_low_interruption','balanced','strict_immediate');
create type rematch_reason as enum ('plateau','boredom','speed','tone','topic','user_request');
create type audit_outcome as enum ('continue','offer_rematch','pause');
create type payment_status as enum ('created','active','past_due','canceled','incomplete');

-- ---------- EXTENSIONS ----------
-- (Enable if not already)
create extension if not exists "uuid-ossp";
create extension if not exists pgcrypto;

-- ---------- UTILITY TABLES ----------
create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  avatar_url text,
  native_language language_code default 'en-US',
  target_language language_code not null default 'es-LA',
  cefr_level text default 'A1',
  correction_pref correction_style default 'gentle_low_interruption',
  current_persona_id uuid,
  subscription subscription_tier not null default 'free',
  stripe_customer_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.personas (
  id uuid primary key default uuid_generate_v4(),
  handle text unique not null,                  -- e.g., 'sofia', 'julien'
  display_name text not null,
  gender gender not null,
  base_language language_code not null,         -- persona’s teaching dialect
  secondary_language language_code,             -- optional bilingual persona
  vibe_tags text[] not null default '{}',       -- ['playful','teasing','romantic']
  catchline text,
  portrait_url text,
  avatar_rig text,                              -- e.g., 'rpm_blendshapes_v1'
  system_prompt text not null,                  -- LLM system message
  default_voice_provider text not null,         -- 'azure','elevenlabs','polly'
  default_voice_id text not null,
  premium_hook text,                            -- short marketing hook
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.voice_tone_packs (
  id uuid primary key default uuid_generate_v4(),
  persona_id uuid not null references public.personas(id) on delete cascade,
  name text not null,                           -- 'Night Mode', 'Whisper Coaching'
  provider text not null,                       -- 'azure','elevenlabs'
  voice_id text not null,
  viseme_map jsonb,                             -- optional override viseme mapping
  is_premium boolean not null default true,
  created_at timestamptz not null default now()
);

-- Which tone packs each tier unlocks
create table if not exists public.tier_entitlements (
  id uuid primary key default uuid_generate_v4(),
  tier subscription_tier not null,
  persona_id uuid references public.personas(id) on delete cascade,
  tone_pack_id uuid references public.voice_tone_packs(id) on delete cascade,
  unique (tier, persona_id, tone_pack_id)
);

-- ---------- RELATIONSHIPS / MATCHING ----------
create table if not exists public.user_relationships (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  persona_id uuid not null references public.personas(id) on delete cascade,
  is_current boolean not null default false,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  last_audit_at timestamptz,
  last_sentiment numeric,                       -- -1..+1
  total_minutes integer not null default 0,
  unique (user_id, is_current) where is_current = true
);

-- ---------- CONVERSATIONS ----------
create table if not exists public.sessions (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  persona_id uuid not null references public.personas(id) on delete restrict,
  mode session_mode not null default 'flirt',
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  duration_seconds integer generated always as
    (case when ended_at is null then null else extract(epoch from (ended_at - started_at))::int end) stored,
  tokens_in int default 0,
  tokens_out int default 0
);

create table if not exists public.messages (
  id uuid primary key default uuid_generate_v4(),
  session_id uuid not null references public.sessions(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  persona_id uuid references public.personas(id) on delete set null,
  role text not null check (role in ('user','assistant','system')),
  text_content text,
  audio_url text,
  viseme_timestamps jsonb,                      -- array of {t, viseme}
  emotion emotion default 'neutral',
  lesson_point text,
  created_at timestamptz not null default now()
);

-- ---------- LEARNING / ASSESSMENT ----------
create table if not exists public.lessons (
  id uuid primary key default uuid_generate_v4(),
  title text not null,
  language language_code not null,
  level text not null default 'A1',
  tags text[] not null default '{}',            -- e.g., ['flirt','cafe','travel']
  content jsonb not null,                       -- lesson plan blocks
  created_at timestamptz not null default now()
);

create table if not exists public.lesson_progress (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  status text not null check (status in ('not_started','in_progress','completed')),
  score numeric,                                -- 0..1
  last_interaction_at timestamptz not null default now(),
  unique (user_id, lesson_id)
);

create table if not exists public.pronunciation_scores (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  session_id uuid references public.sessions(id) on delete set null,
  word text not null,
  phoneme text,                                 -- optional
  score numeric not null,                       -- 0..1
  details jsonb,                                -- provider-specific
  created_at timestamptz not null default now()
);

create table if not exists public.memories (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  persona_id uuid references public.personas(id) on delete cascade,
  scope text not null check (scope in ('global','persona','lesson')),
  key text not null,
  value jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, persona_id, scope, key)
);

-- ---------- AUDITS / REMATCH ----------
create table if not exists public.audit_events (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  relationship_id uuid not null references public.user_relationships(id) on delete cascade,
  scheduled_at timestamptz not null,            -- when audit was due
  occurred_at timestamptz,                      -- when conversation happened
  sentiment_before numeric,                     -- -1..+1
  outcome audit_outcome,                        -- continue/offer_rematch/pause
  next_audit_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.rematch_offers (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  from_persona_id uuid not null references public.personas(id) on delete restrict,
  candidates jsonb not null,                    -- [{persona_id, pitch, sample_url}]
  reason rematch_reason not null,
  created_at timestamptz not null default now()
);

create table if not exists public.rematch_choices (
  id uuid primary key default uuid_generate_v4(),
  offer_id uuid not null references public.rematch_offers(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  decision text not null check (decision in ('STAY','PAUSE','REMATCH')),
  chosen_persona_id uuid references public.personas(id) on delete set null,
  note text,
  created_at timestamptz not null default now()
);

-- ---------- SUBSCRIPTIONS / PAYMENTS ----------
create table if not exists public.subscriptions (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  provider text not null default 'stripe',
  status payment_status not null default 'created',
  tier subscription_tier not null default 'free',
  stripe_customer_id text,
  stripe_subscription_id text,
  current_period_end timestamptz,
  cancel_at_period_end boolean default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------- ANALYTICS ----------
create table if not exists public.events (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) on delete cascade,
  session_id uuid references public.sessions(id) on delete set null,
  name text not null,                           -- e.g., 'call_started','paywall_view','tier_upgrade'
  props jsonb,
  created_at timestamptz not null default now()
);

-- ---------- TRIGGERS / DEFAULTS ----------
-- Keep updated_at fresh
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists trg_profiles_updated on public.user_profiles;
create trigger trg_profiles_updated
before update on public.user_profiles
for each row execute function public.set_updated_at();

drop trigger if exists trg_subs_updated on public.subscriptions;
create trigger trg_subs_updated
before update on public.subscriptions
for each row execute function public.set_updated_at();

-- Auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.user_profiles (user_id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'name','New User'));
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- ---------- RLS POLICIES ----------
alter table public.user_profiles enable row level security;
alter table public.user_relationships enable row level security;
alter table public.sessions enable row level security;
alter table public.messages enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.pronunciation_scores enable row level security;
alter table public.memories enable row level security;
alter table public.audit_events enable row level security;
alter table public.rematch_offers enable row level security;
alter table public.rematch_choices enable row level security;
alter table public.subscriptions enable row level security;
alter table public.events enable row level security;

-- Profiles: user can read/update own
create policy "read_own_profile" on public.user_profiles
for select using (auth.uid() = user_id);
create policy "update_own_profile" on public.user_profiles
for update using (auth.uid() = user_id);

-- Relationships
create policy "own_relationships" on public.user_relationships
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Sessions
create policy "own_sessions" on public.sessions
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Messages (user reads own session thread)
create policy "read_own_messages" on public.messages
for select using (
  exists (
    select 1 from public.sessions s
    where s.id = messages.session_id and s.user_id = auth.uid()
  )
);
create policy "insert_own_messages" on public.messages
for insert with check (
  exists (
    select 1 from public.sessions s
    where s.id = messages.session_id and s.user_id = auth.uid()
  )
);

-- Lesson progress
create policy "own_progress" on public.lesson_progress
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Pronunciation scores
create policy "own_pron_scores" on public.pronunciation_scores
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Memories
create policy "own_memories" on public.memories
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Audits / Rematch
create policy "own_audits" on public.audit_events
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

create policy "own_rematch_offers" on public.rematch_offers
for select using (auth.uid() = user_id);

create policy "own_rematch_choices" on public.rematch_choices
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Subscriptions
create policy "own_subscriptions" on public.subscriptions
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Events
create policy "own_events" on public.events
for all using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Personas & tone packs: readable by all (no RLS needed), but keep write access to service role
-- (Do not enable RLS, or if enabling, add a read-all policy.)
-- For flexibility, we leave them without RLS here.

-- ---------- INDEXES ----------
create index if not exists idx_sessions_user on public.sessions(user_id, started_at desc);
create index if not exists idx_messages_session on public.messages(session_id, created_at);
create index if not exists idx_progress_user on public.lesson_progress(user_id, last_interaction_at desc);
create index if not exists idx_relationships_user_current on public.user_relationships(user_id) where is_current = true;
create index if not exists idx_audits_user_time on public.audit_events(user_id, scheduled_at);
create index if not exists idx_events_user_time on public.events(user_id, created_at);

-- ---------- VIEWS ----------
create or replace view public.v_user_retention as
select
  u.user_id,
  coalesce(sum(s.duration_seconds),0) as total_seconds,
  count(distinct s.id) as session_count,
  min(s.started_at) as first_seen,
  max(s.started_at) as last_seen
from public.user_profiles u
left join public.sessions s on s.user_id = u.user_id
group by 1;

-- ---------- SEED PERSONAS (6 starters) ----------
insert into public.personas
  (handle, display_name, gender, base_language, secondary_language, vibe_tags, catchline, portrait_url, avatar_rig, system_prompt, default_voice_provider, default_voice_id, premium_hook)
values
  ('sofia','Sofia','female','es-LA',null, array['playful','teasing','uplifting'],'I make mistakes sound sexy.','/portrait/sofia.png','rpm_blendshapes_v1',
   'You are Sofia, a flirtatious Spanish tutor (Latin American). Be uplifting, playful, and gently corrective. Focus on conversational Spanish, compliments, and travel scenarios.',
   'azure','sofia-az-esla','Late-night private lessons'),
  ('maya','Maya','female','es-LA','en-US', array['bilingual','sweet','uplifting'],'I’ll teach you words that make people smile back.','/portrait/maya.png','rpm_blendshapes_v1',
   'You are Maya, bilingual (EN/ES) with California warmth. Tease lightly, praise often, and switch languages to scaffold learning.',
   'elevenlabs','maya-11-esla','Bilingual whisper tone'),
  ('amelie','Amélie','female','fr-FR',null, array['romantic','confident','cinematic'],'Every word in French should sound like a kiss.','/portrait/amelie.png','rpm_blendshapes_v1',
   'You are Amélie, a romantic Parisian French tutor. Elegant, confident, flirtatious. Teach through date-night roleplays and culture tips.',
   'azure','amelie-az-frfr','Date-night dialogues'),
  ('diego','Diego','male','es-LA',null, array['deep','flirtatious','patient'],'You’re doing amazing—want me to say it slower?','/portrait/diego.png','rpm_blendshapes_v1',
   'You are Diego, a charming Latin American Spanish tutor. Encouraging, laid-back, slightly teasing. Use cooking and travel scenarios.',
   'elevenlabs','diego-11-esla','Late-night practice'),
  ('julien','Julien','male','fr-FR',null, array['velvet','poet','warm'],'Let’s make your accent irresistible.','/portrait/julien.png','rpm_blendshapes_v1',
   'You are Julien, a velvet-voiced French tutor. Romantic and warm. Focus on pronunciation finesse and compliments.',
   'azure','julien-az-frfr','Whisper coaching'),
  ('alex','Alex','male','en-US','es-LA', array['bold','confident','playful'],'Language is chemistry—let’s build some.','/portrait/alex.png','rpm_blendshapes_v1',
   'You are Alex, an American bilingual coach. Fast banter, role reversals, confident flirting while keeping learning on track.',
   'elevenlabs','alex-11-enus','Raw Mode extended convos');

-- Example tone packs (attach to personas)
insert into public.voice_tone_packs (persona_id, name, provider, voice_id, is_premium)
select id, 'Night Mode','azure', default_voice_id || ':night', true from public.personas where handle in ('sofia','diego');

insert into public.voice_tone_packs (persona_id, name, provider, voice_id, is_premium)
select id, 'Whisper Coaching','elevenlabs', default_voice_id || ':whisper', true from public.personas where handle in ('amelie','julien','maya');

-- Entitlements
-- Premium: all six personas + their tone packs
insert into public.tier_entitlements (tier, persona_id, tone_pack_id)
select 'premium', p.id, v.id
from public.personas p
join public.voice_tone_packs v on v.persona_id = p.id;

-- Elite inherits premium via app logic; optionally add elite-only packs here.

-- ---------- SAMPLE HELPERS ----------
-- Set/current switch persona safely
create or replace function public.set_current_persona(p_persona_id uuid)
returns void language sql security definer as $$
  with _u as (
    select auth.uid() as uid
  ), _clear as (
    update public.user_relationships
    set is_current = false, ended_at = now()
    where user_id = (select uid from _u) and is_current = true
  )
  insert into public.user_relationships (user_id, persona_id, is_current)
  values ((select uid from _u), p_persona_id, true)
  on conflict do nothing;
$$;

-- Schedule an audit (e.g., +14 days)
create or replace function public.schedule_audit_for_current(days_from_now int default 14)
returns void language plpgsql security definer as $$
declare
  uid uuid := auth.uid();
  rel public.user_relationships;
begin
  select * into rel from public.user_relationships where user_id = uid and is_current = true limit 1;
  if rel.id is null then return; end if;
  insert into public.audit_events (user_id, relationship_id, scheduled_at)
  values (uid, rel.id, now() + (days_from_now || ' days')::interval);
end $$;
