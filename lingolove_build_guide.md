# LingoLove — Build Guide (for Cursor / Claude Code)

This guide is a production‑ready plan to scaffold, implement, and ship **LingoLove**: a phone‑call‑style, flirtatious language‑tutor with real‑time voice, viseme‑driven lip‑sync, and persona switching.

> **Target stack**: React Native (expo or bare), LiveKit (WebRTC), Node/TypeScript API, Supabase (Auth + DB + Storage), Stripe (subscriptions), Azure Speech (ASR/TTS with visemes) *or* ElevenLabs/Deepgram equivalents, Unity (Ready Player Me) for 3D avatar (optional in MVP), n8n for backstage automations.

---

## 0) Repo layout
```
lingolove/
  apps/
    mobile/              # React Native app (Expo or bare)
    server/              # Node/TS RT orchestrator (WS/WebRTC signaling helpers)
    admin-console/       # (optional) Next.js admin for personas/content
  packages/
    shared/              # shared types, validators, prompt templates
  infra/
    supabase/            # SQL schema, seed scripts, RLS policies
    n8n/                 # flows (json)
  .env.example
  README.md
```

---

## 1) Prerequisites
- Node 20+, PNPM or Yarn
- Xcode + Android Studio for device builds (or Expo Go for fastest loop)
- Supabase project created
- Stripe account + test keys
- Azure Speech (or Deepgram + ElevenLabs pair)
- LiveKit cloud (or self‑host) keys

---

## 2) Environment variables
Create `.env` files in each app. Example root `.env.example`:
```
# Supabase
SUPABASE_URL=
SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE=

# Stripe
STRIPE_PUBLIC_KEY=
STRIPE_SECRET_KEY=
STRIPE_WEBHOOK_SECRET=

# Realtime providers
AZURE_SPEECH_KEY=
AZURE_SPEECH_REGION=
LIVEKIT_API_KEY=
LIVEKIT_API_SECRET=
LIVEKIT_URL=

# Optional alt providers
DEEPGRAM_API_KEY=
ELEVENLABS_API_KEY=
```

For mobile, expose only the **anon**/public keys (never service role). The server holds secrets.

---

## 3) Supabase setup
1. Open **SQL editor** and paste the schema from `infra/supabase/schema.sql` (see Section 14 for the full script).  
2. Confirm triggers + RLS policies created without error.  
3. Create a **service role key** for your server and a **anon key** for the app.
4. (Optional) Upload seed portraits to Supabase Storage (bucket `personas/`).

### Tables you’ll use most from the client
- `user_profiles` (read/update own)
- `user_relationships` (current persona)
- `sessions`, `messages` (thread per call)
- `memories`, `lesson_progress`, `pronunciation_scores`

---

## 4) Stripe subscriptions
1. Create products/prices: **Free**, **Premium ($14.99)**, **Elite ($29.99)**.
2. In **server** app, add a `/stripe/webhook` route.
3. Map events:
   - `customer.subscription.created/updated/deleted` → upsert into `public.subscriptions` and mirror tier into `public.user_profiles.subscription`.
4. On client, gate personas & tone packs by tier using `tier_entitlements`.

---

## 5) LiveKit (or Twilio/Agora) wiring
- Create a **room** per active session.  
- Server endpoint `/rtc/token` mints a join token for the user.  
- Mobile joins with **microphone track**; playback bot audio returns as remote track.  
- Keep a small **jitter buffer** (~150–250 ms) client‑side to align visemes.

---

## 6) Realtime ASR → LLM → TTS pipeline
**Server responsibilities (Node/TS):**
- Ingest streaming user audio (WebRTC or WebSocket).  
- Forward to ASR (Azure/Deepgram) → partial transcripts.  
- Send transcript + session context to LLM with **function calling** for control cues.  
- Stream LLM tokens to TTS **as they arrive** (barge‑in synthesis).  
- Request **viseme/phoneme timestamps** from TTS (Azure supports `VisemeReceived`).  
- Stream back: audio chunks + viseme events to mobile.

**Message contract (server → client):**
```ts
interface SynthPacket {
  kind: 'audio' | 'viseme' | 'end';
  audioBase64?: string;          // if kind === 'audio'
  viseme?: { t: number; id: number }; // if kind === 'viseme'
}
```

---

## 7) Lip‑sync on mobile
- Maintain `audioStart` time when first PCM frame is scheduled.  
- For each viseme `{t,id}` schedule mouth target at `audioStart + t`.  
- Tween between visemes (50–80 ms) to avoid chatter.  
- Map phoneme→viseme for 2D sprites or 3D blendshapes (ARKit‑style).

**Fallback MVP:** if 3D is deferred, use a **2D Live2D** or even a simple **sprite mouth** set (A/E/I/O/U + rest).

---

## 8) Persona & memory
- On login, fetch `user_profiles.current_persona_id`; if null, call RPC `set_current_persona(<starter>)`.  
- Store **handoff snapshot** when switching tutors (CEFR level, trouble words, correction style).  
- LLM receives a compact memory slice each turn; server writes deltas to `memories`.

---

## 9) Rematch (break‑up → new match)
- Cron (or n8n) schedules audits: call `schedule_audit_for_current(14)` at relationship start; after each audit, compute `next_audit_at` with longer intervals.  
- On **audit scene**, LLM proposes 3 candidates from `personas` table filtered by language, tags, premium access.  
- User selects new persona → call RPC `set_current_persona()` and create a new `user_relationships` row.

---

## 10) n8n backstage automations
- **Stripe sync**: webhook → Supabase `subscriptions`.  
- **Reactivation**: if no sessions in 5 days, send “your AI misses you” email/DM.  
- **Content drops**: nightly task to import new persona assets and tone packs.  
- **A/B**: rotate catchlines/voice packs; write results to `events`.

---

## 11) Security & compliance
- RLS policies restrict users to their rows (already in schema).  
- Never ship secrets in the app bundle.  
- Disclose synthetic voices/avatars.  
- Apple/Google store safe‑content guidelines (flirtatious but non‑explicit).

---

## 12) Developer workflows (Cursor / Claude Code)
**Scaffold commands**
```bash
# root
pnpm dlx turbo@latest

# mobile app
pnpm create expo@latest apps/mobile
# or: npx react-native init LingoLoveMobile --version 0.74

# server
mkdir -p apps/server && cd apps/server && pnpm init -y && pnpm add fastify ws zod dotenv openai @supabase/supabase-js livekit-server-sdk @livekit/protocol && pnpm add -D tsx typescript @types/node

# shared types
mkdir -p packages/shared && pnpm -w add -D typescript
```

**Mobile deps**
```bash
cd apps/mobile
pnpm add @livekit/react-native-webrtc @react-native-async-storage/async-storage @supabase/supabase-js zustand jotai
# optional ui
pnpm add react-native-reanimated react-native-gesture-handler react-native-mmkv
```

**Run**
```bash
# server
pnpm --filter server dev
# mobile (expo)
pnpm --filter mobile start
```

---

## 13) Minimal server skeleton (pseudo‑TypeScript)
```ts
// apps/server/src/index.ts
import Fastify from 'fastify'
import { LiveKitServer } from 'livekit-server-sdk'
import { z } from 'zod'

const app = Fastify({ logger: true })

app.post('/rtc/token', async (req, res) => {
  // mint LiveKit token for room
})

app.post('/synth', async (req, res) => {
  // accept text + persona → stream TTS with visemes back (Server‑Sent Events or WS)
})

app.post('/stripe/webhook', async (req, res) => { /* handle subs */ })

app.listen({ port: 8787 })
```

---

## 14) Supabase schema
Use the full SQL previously delivered. Place it at `infra/supabase/schema.sql` and run in the SQL editor. (It creates enums, tables, RLS, triggers, seed personas, tone packs, and helpers.)

---

## 15) Acceptance criteria (MVP)
- User can **start a call**, speak, receive **flirtatious reply** within ≤1.5s median.
- Avatar mouth matches speech (viseme‑sync) with ≤300ms skew.
- Switch persona via **Rematch** flow; memory handoff preserved.
- Subscription paywall unlocks 6 starter personas + night/whisper tone packs.
- Analytics events fire: `call_started`, `paywall_view`, `tier_upgrade`, `rematch_accept`.

---

## 16) Testing checklist
- Latency budget per turn logged (ASR, LLM, TTS, network).  
- Profanity/safety filters tuned to store policy.  
- Offline/poor network fallback (text‑only coaching).  
- iOS CallKit/Android ConnectionService UI verified.  
- Stripe test mode: upgrade/downgrade/cancel flows.

---

## 17) Ship plan
- Closed beta (TestFlight/Internal App Sharing).  
- TikTok/Shorts teasers using pre‑rendered micro‑lessons.  
- Week‑2 upsell: “Unlock your other 5 lovers.”  

---

## 18) Nice‑to‑have (post‑MVP)
- Emotional prosody control (SSML) sliders.  
- Conversation “imperfections” (hesitations, overlapping speech) for realism.  
- In‑app lesson authoring.  

---

**Done.** Open Cursor/Claude Code on this repo, paste the prompt from the second .md file, and let it scaffold + fill in the code following this guide.

