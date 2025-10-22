# Creator Prompt — LingoLove (Cursor / Claude Code)

> Paste this into Cursor or Claude Code, then run it in the workspace root. It will scaffold and implement the app following the Build Guide.

## Role & Objectives
You are a senior AI/mobile engineer pair‑programming with me. Build **LingoLove**: a real‑time, phone‑call‑style, flirtatious language‑learning app with persona switching and subscriptions. Prioritize low latency, clean architecture, and production‑grade code. Use the **Build Guide** in this repo as the source of truth.

## Global Constraints
- Stack: React Native (Expo or bare), Node/TypeScript server, Supabase, LiveKit, Azure Speech (or Deepgram+ElevenLabs), Stripe. Unity avatar optional; provide a 2D viseme MVP first.
- Performance: ≤1.5s turn latency (ASR→LLM→TTS), ≤300ms mouth skew.
- Security: All secrets server‑side; mobile uses Supabase anon/public keys only. RLS enforced.
- Content: Flirtatious but non‑explicit; store‑compliant. Clear AI disclosure.

## Deliverables
1. **apps/mobile** (React Native)
   - Call screen with: connect/disconnect, waveform, captions, avatar mouth (2D sprite mouth set).
   - Rematch sheet with 3 candidate cards; apply `set_current_persona()` RPC.
   - Paywall screen (Free/Premium/Elite) → Stripe checkout → postback gating.
   - Session transcript view; XP bar + lesson recap.

2. **apps/server** (Node/TS)
   - `/rtc/token` — mint LiveKit token.
   - `/realtime` (WebSocket) — bidirectional stream: user PCM in, synth packets out.
   - `/stripe/webhook` — map subscription events to DB.
   - LLM orchestrator with function‑calling for `audit`, `rematch_offer`, `teach`.
   - TTS adapter (Azure first) emitting **viseme timestamps**.

3. **infra/supabase**
   - `schema.sql` (use provided; don’t modify RLS without comment).
   - Seed personas + tone packs; storage upload script for portraits.

4. **packages/shared**
   - Zod types for DB rows and WS message contracts.  
   - Prompt templates for each persona system prompt.

5. **Docs**
   - Update root `README.md` with run instructions, env var config, and troubleshooting.

## Implementation Steps (in order)
1. **Scaffold repo** structure exactly as in the Build Guide.
2. **Supabase client**: auth, profile fetch, RPC helpers.
3. **LiveKit integration**: mobile join/leave, mic publish, remote audio subscribe.
4. **Server WS** `/realtime`: accept Opus/PCM stream; forward to ASR; stream LLM→TTS; multiplex back audio + visemes.
5. **Mobile viseme renderer**: mouth sprites `M0..M6`; scheduler aligned to first audio frame time.
6. **LLM planner**: minimal state machine (flirt/teach/audit/rematch_offer/new_intro). Unit tests for JSON function outputs.
7. **Rematch flow**: candidate fetch from `personas`, choice writes to `user_relationships`.
8. **Stripe**: test checkout → webhook → `subscriptions` table → mirror to `user_profiles.subscription`.
9. **Analytics**: simple `events` insert helper; fire key checkpoints.

## File Stubs
Create these starter files (fill them with working code):
```
apps/server/src/index.ts
apps/server/src/asr/index.ts
apps/server/src/llm/orchestrator.ts
apps/server/src/tts/azure.ts
apps/server/src/rtc/token.ts
apps/server/src/stripe/webhook.ts

apps/mobile/src/app/App.tsx
apps/mobile/src/modules/rtc/livekit.ts
apps/mobile/src/modules/supabase/client.ts
apps/mobile/src/modules/audio/visemeRenderer.ts
apps/mobile/src/screens/CallScreen.tsx
apps/mobile/src/screens/RematchSheet.tsx
apps/mobile/src/screens/PaywallScreen.tsx
apps/mobile/src/components/CandidateCard.tsx
apps/mobile/src/state/useSessionStore.ts

packages/shared/src/types.ts
packages/shared/src/prompts/persona.ts
infra/supabase/schema.sql
```

## Message Contracts
```ts
// WS client → server (audio)
interface ClientToServer {
  kind: 'audio' | 'control';
  audio?: ArrayBuffer; // PCM/Opus frames
  control?: { type: 'start'|'stop'|'candidate_selected'; payload?: any };
}

// WS server → client (synthesis)
interface ServerToClient {
  kind: 'audio' | 'viseme' | 'caption' | 'event' | 'done';
  audioBase64?: string;              // 20–80ms chunks
  viseme?: { t: number; id: number };
  caption?: { partial: boolean; text: string };
  event?: { name: string; data?: any };
}
```

## LLM Function Schemas
```ts
// propose_rematch
{
  name: 'propose_rematch',
  parameters: {
    type: 'object',
    properties: {
      n_candidates: { type: 'integer' },
      desired_styles: { type: 'array', items: { type: 'string' } },
      target_language: { type: 'string', enum: ['es-LA','fr-FR'] }
    },
    required: ['n_candidates']
  }
}

// plan_teach_turn
{
  name: 'plan_teach_turn',
  parameters: {
    type: 'object',
    properties: {
      lesson_point: { type: 'string' },
      prompt_to_user: { type: 'string' },
      correction_style: { type: 'string' }
    },
    required: ['lesson_point','prompt_to_user']
  }
}
```

## Acceptance Tests
- Start a session → speak → assistant reply ≤1.5s.
- Viseme mouth switches match audio with ≤300ms skew (log to console).
- Rematch sheet shows 3 candidates; selecting updates current persona and starts new intro.
- Free tier sees only 1 persona; Premium/Elite unlocks 6 + tone packs.

## Coding Standards
- TypeScript strict mode. ESLint + Prettier.
- Zod validate all external payloads.
- Small modules; pure functions for mapping phoneme→viseme.
- Unit tests for LLM function outputs and viseme scheduler.

## Prompts / System Messages
- Personas must be **flirtatious, uplifting, excited**; non‑explicit; teacher first.
- Audit/Rematch language is gentle and optional.
- Include JSON side‑channel: `{ emotion, gesture, correction_style }`.

## Final Notes
- If Azure Speech isn’t available, use Deepgram (ASR) + ElevenLabs (visemes) adapters with the same interfaces.
- If Unity avatar is deferred, keep 2D mouth sprites (A/E/I/O/U + rest + closed) and ship.
- Keep all secrets server‑side; mobile only receives pre‑signed URLs and public data.

