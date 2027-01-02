# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**LingoLove** is a real-time, phone-call-style, flirtatious language-learning app with persona switching and subscriptions. The app provides sub-1.5s conversational turns with viseme-synced avatar lip-sync for an immersive language learning experience.

**Tech Stack:**
- Mobile: React Native (Expo or bare)
- Server: Node/TypeScript with Fastify
- Database: Supabase (PostgreSQL with RLS)
- Real-time: LiveKit (WebRTC)
- Speech: Azure Speech Services (ASR/TTS with visemes) or Deepgram + ElevenLabs
- Payments: Stripe subscriptions
- Automations: n8n (optional)

## Repository Structure

```
lingolove/
  apps/
    mobile/              # React Native app
    server/              # Node/TS realtime orchestrator
    admin-console/       # (optional) Next.js admin panel
  packages/
    shared/              # Shared types, validators, prompt templates
  infra/
    supabase/            # SQL schema, seed scripts, RLS policies
    n8n/                 # Automation flows (json)
```

## Development Commands

### Initial Setup

**Install dependencies:**
```bash
pnpm install
```

**Scaffold mobile app:**
```bash
# Using Expo (recommended for fast iteration)
pnpm create expo@latest apps/mobile

# OR using bare React Native
npx react-native init LingoLoveMobile --version 0.74
cd apps/mobile
```

**Scaffold server:**
```bash
mkdir -p apps/server && cd apps/server
pnpm init -y
pnpm add fastify ws zod dotenv openai @supabase/supabase-js livekit-server-sdk @livekit/protocol
pnpm add -D tsx typescript @types/node
```

**Install mobile dependencies:**
```bash
cd apps/mobile
pnpm add @livekit/react-native-webrtc @react-native-async-storage/async-storage @supabase/supabase-js zustand jotai
pnpm add react-native-reanimated react-native-gesture-handler react-native-mmkv
```

### Running the App

**Start server (development):**
```bash
pnpm --filter server dev
```

**Start mobile (Expo):**
```bash
pnpm --filter mobile start
```

**Run both concurrently:**
```bash
./scripts/dev.sh
```

### Database Setup

**Apply schema to Supabase:**
1. Open your Supabase project SQL editor
2. Paste the entire contents of `infra/supabase/schema.sql`
3. Execute to create tables, RLS policies, triggers, and seed data

**Seed personas manually:**
```bash
node scripts/seed_personas.js
```

### Testing

**Run unit tests:**
```bash
pnpm test
```

**Test specific files:**
```bash
# Viseme scheduler tests
pnpm vitest tests/visemeScheduler.test.ts

# LLM function validation
pnpm vitest tests/llmFunctions.test.ts

# Subscription flow
pnpm vitest tests/subscriptionFlow.test.ts
```

## Architecture & Key Concepts

### Realtime Voice Pipeline (Target: ≤1.5s latency)

The core conversation loop follows this sequence:

1. **User speaks** → Mobile captures PCM audio
2. **Stream to server** → WebSocket or WebRTC transport
3. **ASR** → Azure Speech/Deepgram provides streaming transcripts
4. **LLM orchestration** → OpenAI/Anthropic with function calling for control flow
5. **TTS synthesis** → Azure Neural TTS emits audio chunks + viseme timestamps
6. **Stream back** → Server multiplexes audio + viseme events to mobile
7. **Lip-sync** → Mobile schedules mouth targets aligned to audio playback

### Message Contracts

**Client → Server (WebSocket):**
```typescript
interface ClientToServer {
  kind: 'audio' | 'control';
  audio?: ArrayBuffer;     // PCM/Opus frames
  control?: { type: 'start'|'stop'|'candidate_selected'; payload?: any };
}
```

**Server → Client (WebSocket):**
```typescript
interface ServerToClient {
  kind: 'audio' | 'viseme' | 'caption' | 'event' | 'done';
  audioBase64?: string;              // 20-80ms chunks
  viseme?: { t: number; id: number };
  caption?: { partial: boolean; text: string };
  event?: { name: string; data?: any };
}
```

### Viseme Lip-Sync

- Maintain `audioStart` timestamp when first PCM frame is scheduled
- For each viseme event `{t, id}`, schedule mouth target at `audioStart + t`
- Tween between visemes (50-80ms) to avoid chatter
- **Target skew:** ≤300ms between audio and mouth movement

**2D MVP:** Use sprite mouth set (A/E/I/O/U + rest + closed) mapped from phoneme IDs

**Optional 3D:** Unity Ready Player Me with ARKit blendshapes

### LLM Function Calling

The server uses function calling for conversation control:

**`propose_rematch`** - Trigger persona switch flow:
```json
{
  "n_candidates": 3,
  "desired_styles": ["romantic", "playful"],
  "target_language": "es-LA"
}
```

**`plan_teach_turn`** - Structure teaching moments:
```json
{
  "lesson_point": "subjunctive mood for wishes",
  "prompt_to_user": "Tell me something you wish you could do",
  "correction_style": "gentle_low_interruption"
}
```

### Persona System

**6 starter personas:**
- Sofia (es-LA, female) - playful, teasing, uplifting
- Maya (es-LA/en-US, female) - bilingual, sweet
- Amélie (fr-FR, female) - romantic, confident
- Diego (es-LA, male) - deep, flirtatious, patient
- Julien (fr-FR, male) - velvet-voiced, poetic
- Alex (en-US/es-LA, male) - bold, confident

**Personas include:**
- System prompts (in `packages/shared/src/prompts/persona.ts`)
- Voice provider/ID mappings
- Vibe tags for matching
- Catchlines and portrait URLs

**Current persona tracking:**
- `user_profiles.current_persona_id` points to active tutor
- `user_relationships` tracks history with each persona
- Call `set_current_persona(uuid)` RPC to switch

### Memory & Handoff

When switching personas:
- Store handoff snapshot in `memories` table (CEFR level, trouble words, correction style)
- New persona receives compact memory slice for continuity
- Server writes memory deltas after each session

### Subscription Tiers

**Free:**
- 1 starter persona
- Basic voice only

**Premium ($14.99/mo):**
- All 6 personas
- Tone packs (Night Mode, Whisper Coaching)

**Elite ($29.99/mo):**
- All Premium features
- Extended convos
- Priority voice packs

**Gating:**
- `tier_entitlements` table maps features to tiers
- Mobile checks subscription status before unlock
- Stripe webhook updates `subscriptions` table, mirrored to `user_profiles.subscription`

### Audit & Rematch Flow

**Audit schedule:**
- First audit at day 14 of relationship
- Subsequent audits at increasing intervals
- LLM assesses user sentiment and progress

**Rematch flow:**
1. LLM proposes 3 candidates from `personas` table (filtered by language, tier, tags)
2. Mobile shows RematchSheet with CandidateCard components
3. User selects persona or chooses "Stay"
4. Call `set_current_persona()` to update relationship
5. New intro conversation begins

### Security & RLS

**Row Level Security enabled on:**
- `user_profiles` - users read/update own
- `user_relationships`, `sessions`, `messages` - own records only
- `lesson_progress`, `pronunciation_scores`, `memories` - own data
- `subscriptions`, `events` - own records

**Public read (no RLS):**
- `personas`, `voice_tone_packs`, `tier_entitlements`, `lessons`

**Secrets:**
- NEVER ship service role keys to mobile
- Mobile uses `SUPABASE_ANON_KEY` only
- All provider API keys (Azure, Stripe, OpenAI) server-side only

## File Stubs to Create

When implementing the app, create these files in order:

### Server (`apps/server/src/`)
1. `index.ts` - Fastify app with health check, CORS
2. `rtc/token.ts` - LiveKit token minting
3. `asr/index.ts` - Streaming ASR adapter (Azure/Deepgram)
4. `llm/orchestrator.ts` - LLM function-calling planner
5. `tts/azure.ts` - Azure TTS with viseme timestamps
6. `stripe/webhook.ts` - Stripe event handler → DB sync

### Mobile (`apps/mobile/src/`)
1. `modules/supabase/client.ts` - Auth and DB helpers
2. `modules/rtc/livekit.ts` - LiveKit room join/leave
3. `modules/audio/visemeRenderer.ts` - Viseme scheduler
4. `state/useSessionStore.ts` - Zustand store for session state
5. `screens/CallScreen.tsx` - Main call UI
6. `screens/RematchSheet.tsx` - Persona selection modal
7. `screens/PaywallScreen.tsx` - Subscription upgrade
8. `components/CandidateCard.tsx` - Persona preview card

### Shared (`packages/shared/src/`)
1. `types.ts` - Zod schemas for DB rows and messages
2. `prompts/persona.ts` - System prompt templates

## Environment Variables

**Required for server (`.env`):**
```
PORT=8787
SUPABASE_URL=
SUPABASE_SERVICE_ROLE=
LIVEKIT_URL=
LIVEKIT_API_KEY=
LIVEKIT_API_SECRET=
AZURE_SPEECH_KEY=
AZURE_SPEECH_REGION=
STRIPE_SECRET_KEY=
STRIPE_WEBHOOK_SECRET=
OPENAI_API_KEY=
```

**Required for mobile (`.env`):**
```
SUPABASE_URL=
SUPABASE_ANON_KEY=
LIVEKIT_URL=
```

## Content & Compliance

**Tone guidelines:**
- Flirtatious, uplifting, excited
- Teacher-first (education is primary goal)
- Non-explicit, store-compliant
- Include AI disclosure in onboarding

**Persona prompts must:**
- Emphasize teaching through playful roleplay
- Use gentle correction styles by default
- Provide side-channel JSON for emotion/gesture hints
- Maintain boundary between flirtatious and explicit

## Performance Targets

**Latency budget (turn):**
- ASR latency: ≤400ms
- LLM response: ≤500ms
- TTS synthesis: ≤400ms
- Network + buffering: ≤200ms
- **Total target:** ≤1.5s median

**Viseme sync:**
- Max skew: 300ms between audio and mouth movement
- Tween duration: 50-80ms per viseme transition

**Logging:**
- Log each pipeline stage duration to `events` table
- Track `call_started`, `turn_complete`, `latency_exceeded` events

## Acceptance Criteria (MVP)

- [ ] User can start a call and receive reply within 1.5s
- [ ] Avatar mouth matches speech with ≤300ms skew
- [ ] Rematch flow shows 3 candidates; selection updates persona
- [ ] Free tier limited to 1 persona; Premium unlocks all 6 + tone packs
- [ ] Stripe checkout → webhook → tier upgrade works end-to-end
- [ ] Analytics events fire for key milestones

## Coding Standards

- **TypeScript strict mode** enabled in all packages
- **ESLint + Prettier** configured (see `.eslintrc.js`, `.prettierrc`)
- **Zod validation** for all external payloads (WebSocket, API)
- **Small modules:** Pure functions for viseme mapping, prompt assembly
- **Unit tests** for:
  - LLM function output validation
  - Viseme scheduler accuracy
  - Subscription tier gating logic

## Alternative Providers

If Azure Speech is unavailable:
- **ASR:** Deepgram streaming API
- **TTS:** ElevenLabs with timeline for viseme sync
- Keep interfaces identical; swap adapters in `apps/server/src/asr/` and `apps/server/src/tts/`

## Deployment

**Server:**
- Docker: `Dockerfile.server` included
- Procfile for Heroku/Railway
- Env vars via platform secrets

**Mobile:**
- Expo: `eas build` for managed workflow
- Bare: Standard Xcode/Gradle builds

**Database:**
- Supabase project (cloud or self-hosted)
- Run `infra/supabase/schema.sql` on first deploy
- Migrations via Supabase CLI or manual SQL scripts

## Be Proactive & Take Initiative
- **Be Proactive & Take Initiative:** Do not wait to be asked for obvious next steps. When you finish a task, hit a gap, or spot a better path, take safe, reversible action right away—or clearly recommend the concrete next step with a ready-to-run option instead of stopping passively. Keep momentum without ever taking destructive, external, or money-spending actions unapproved.
- **Automate the product by default:** Never leave users doing manual work the software can do on the first pass — auto-match obvious items, pre-select high-confidence suggestions with a quick review badge, and wire API/background follow-ups instead of manual dropdowns or hand-off tasks. Leave only genuinely ambiguous or risky cases for a human.
- **Automate your own work by default:** Do safe, reversible steps yourself instead of asking questions you can answer from local files, tools, or settings; ask only before irreversible, destructive, outbound, or paid actions.
- **Look for keys before asking:** Check this project's `.env`, environment variables, and other local project `.env` files by variable name (never printing values) before asking Ramon for a key — including checking other local copies if one stored key gets refused.

## Keep Moving: No Stalling on Housekeeping
- Look it up before you ask. Before asking Ramon or anyone for information or confirmation, search what already exists: the repo and related repos (including teammates' repos such as Jacobo's), docs, notes, the database, GitHub issues/PRs and past reports. Ask only if it truly isn't there, and say where you looked. Example: don't ask Ramon to confirm insurance markets and contacts with Brian and Jacobo when Jacobo's repo already lists them.
- Never stop to ask about housekeeping or cleanup, such as canceling leftover test orders or acting on an order Ramon didn't name. Leave leftovers exactly as they are and list them under "Still open:" for Ramon.
- A question is not a reason to stop. If a step is blocked (a connector refuses, a permission is missing, an order can't be changed), take the faster path that still reaches the goal, for example a NEW TEST-marked order with customer notifications off, and keep going.
- Divert without abandoning the goal: find alternate paths around the obstacle and keep working toward the original outcome. Exhaust every alternate route (at least 3, per "Exhaust the Options") before reporting a blocker, and list them.
- Stop and ask only for the existing hard limits: spending money beyond what was approved, real customers or customer messages, production database changes, or someone else's PR.

## Startup Check: Map and Design First
- At the start of every session, check for a project map (ARCHITECTURE.md or MAP.md) and DESIGN.md. If either is missing, do this before any UI work. Non-UI work can keep going meanwhile.
  1. **Map first:** write a short MAP.md of what is actually being built (users, screens, data, main flows) from the code and docs. Design follows the map, never leads it.
  2. **Best of three, visual:** make one self-contained `design-picks.html` (no build step, no installs, ready in about a minute) showing three clearly different visual directions as real mockups of the main screen, side by side, with a Pick button on each that copies "Pick A/B/C". Open it right away (`open` on Mac, `start` on Windows) so it pops up for Ramon.
  3. Ramon picks one. Write DESIGN.md from that pick (anything unsure marked PROPOSED), then build from it.
  4. Stylescape offer (always asked, always optional): every time this design check runs, when you open design-picks.html also ask Ramon in one line: 'Want a stylescape and brand deck too? (optional)'. Never wait on the answer; the quick picks and non-UI work keep going. If he says yes: pull brand words, audience and competitors from the repo and RB112278/style-guides/brands/<brand>; build stylescape.html with three directions, each from 2-3 brand words, one long board per direction reading left to right: logo or wordmark idea, palette with hex values, font pair with sample text, 3-4 mood images (CSS/SVG or credited free-license), a layout mockup of the main screens, and one hero frame, with mixed piece sizes and Pick A/B/C buttons, self-contained with no build step; save board frames as PNGs in design/stylescape/ (and in Figma if the Figma tools are available). After his pick, write DESIGN.md from the winning board and a short brand-deck.html (about 8 slides: brand words, logo use, colors, type, imagery do/don't, key screens, voice), and PR both to RB112278/style-guides/brands/<brand> (style guide, then brand deck, then DESIGN.md; nothing locked). If he says no or doesn't answer, continue with the quick picks. Method: The Futur, https://www.youtube.com/watch?v=lGmPCutgI2o
- Also at startup, if the brand has a DESIGN.md but no stylescape or brand deck (in RB112278/style-guides/brands/<brand>/ or the repo's design/ folder), ask first: '<Brand> has no stylescape or brand deck yet. Want me to build them from the locked DESIGN.md? (Say skip to pass.)'
  Ask once and keep working without waiting for an answer. If Ramon says "skip" or "not now", continue the job and don't ask again that session.
  If yes and DESIGN.md exists, build brand-deck.html straight from its locked colors, type and buttons, with no new directions unless Ramon asks, and PR it to style-guides/brands/<brand>. Never invent colors outside the locked palette.

## Design Picks for Every Visual Choice
Whenever a change affects how something looks or feels (layout, colors, fonts, spacing, hover/tooltips, new components, icons, empty states) and DESIGN.md doesn't already settle it, ask before changing the live UI:
1. Make `design-picks.html` (self-contained, no build step, ready in about a minute) showing three clearly different options side by side as real mockups using the current DESIGN.md styles. Make them live: hover, click or Tab to try each one. Label them A, B and C with a one-line name each.
2. Open it right away (`open` on Mac, `start` on Windows). In chat, list A/B/C in one line each, say which you recommend and why, and ask "Want a stylescape and brand deck too? (optional)".
3. Each Pick button saves the choice without Ramon copying anything: it writes `design/last-pick.json` (option, name, date) through a small local save, or falls back to copying "Pick B" to the clipboard. Accept a pick from the file, from chat, or from a click.
4. As soon as he picks, record it in DESIGN.md right away (the rule, tokens and sizes, a short "Decisions" log line with the date and what was chosen over what), then build it. Never make him paste the choice back.
5. Keep working on non-UI parts while waiting. Skip the picks only for pure bug fixes that match DESIGN.md exactly.

**Clickable mock (option):** For any UI work, offer a clickable mock alongside Design Picks: root `mock.html`, opening with no install or server, running the real screens with made-up data only, with `open-mock.command` / `open-mock.bat` launchers.
Include Desktop (full 1440 layout scaled to fit) and Mobile (phone frame) buttons plus shortcuts to each main screen; refresh it with every screen change and check both modes before saying it's done.
Offer to put it live on Vercel (the project's normal Vercel setup) so anyone with the link can view it and it redeploys on every push for live updates while presenting; fake data only, and turn on Vercel password protection if the project is private.
When a UI change is pushed, ask: 'Want to present the latest version?'; if yes, open the live Vercel link or `mock.html` in presentation mode (full screen, with the Desktop/Mobile toggle) and keep it updating with each later push without restarting.

## Done Means Verified
- For UI work: before calling it done, screenshot each changed screen at 1440px and 390px wide, check fonts, minimum text size and alignment against DESIGN.md, fix any mismatch, and attach the screenshots as proof.
- **Finish and save your work:** Before you end a session or report, check your work (build, tests, live check), then commit and push every edit you made to your branch. Never leave uncommitted edits behind. If it isn't finished, still commit it as "WIP: ..." and push, and list it under "Still open:". End with `git status` clean and name the commit hash you pushed.
- **Fix errors right away:** If any test, build, lint or check shows an error or failure, fix it in this session before you report. Never leave errors sitting under "Still open:". If one was already failing before your change, prove it by running the same check on main, then fix it anyway unless the fix is outside your job, and say exactly why.
- Checkpoint every hour: while working, commit and push a "WIP: checkpoint <what's in progress>" save to your branch at least every hour, only if there are real changes since the last push, and after each real step (a feature working, a test passing). Never wait for the session to end. The last push time is how Ramon sees progress and when work stopped.
