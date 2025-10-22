# LingoLove Monorepo — Ready‑to‑Commit Stubs

> Drop these files into your repo to make Cursor/Claude Code fly. All stubs include examples and placeholders. Adjust names later if you switch to **Vibe Tutor** or **Talk Crush**.

```
lingolove/
  apps/
    mobile/
      .env.example
      tsconfig.json
      src/
        screens/CallScreen.tsx
        screens/RematchSheet.tsx
        screens/PaywallScreen.tsx
        components/CandidateCard.tsx
        modules/audio/visemeRenderer.ts
        modules/rtc/livekit.ts
        modules/supabase/client.ts
        state/useSessionStore.ts
    server/
      .env.example
      tsconfig.json
      src/
        index.ts
        rtc/token.ts
        stripe/webhook.ts
        asr/index.ts
        llm/orchestrator.ts
        tts/azure.ts
  packages/
    shared/
      tsconfig.json
      src/
        types.ts
        prompts/persona.ts
  infra/
    supabase/
      schema.sql
  docs/
    ARCHITECTURE_OVERVIEW.md
    PERSONA_PROMPTS.md
    BRANDING_GUIDE.md
  scripts/
    dev.sh
    seed_personas.js
  prompt_engineering/
    system_prompts/
      sofia.txt
      maya.txt
      amelie.txt
      diego.txt
      julien.txt
      alex.txt
      audit_flow.txt
    schemas/
      plan_teach_turn.json
      propose_rematch.json
  tests/
    visemeScheduler.test.ts
    llmFunctions.test.ts
    subscriptionFlow.test.ts
  .eslintrc.js
  .prettierrc
  tsconfig.base.json
  turbo.json
  .vscode/settings.json
  Dockerfile.server
  docker-compose.yml
  Procfile
  .env.example
  README.md
```

---

## Root stubs

### `.eslintrc.js`
```js
module.exports = {
  root: true,
  env: { es2022: true, node: true, jest: true },
  parser: '@typescript-eslint/parser',
  plugins: ['@typescript-eslint', 'react', 'react-hooks'],
  extends: [
    'eslint:recommended',
    'plugin:@typescript-eslint/recommended',
    'plugin:react/recommended',
    'plugin:react-hooks/recommended',
    'plugin:react-native/all',
    'prettier',
  ],
  settings: { react: { version: 'detect' } },
  ignorePatterns: ['dist', 'build', 'node_modules'],
  rules: {
    '@typescript-eslint/no-explicit-any': 'off',
    'react/react-in-jsx-scope': 'off',
  },
}
```

### `.prettierrc`
```json
{
  "semi": false,
  "singleQuote": true,
  "trailingComma": "es5",
  "printWidth": 100
}
```

### `tsconfig.base.json`
```json
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "ESNext",
    "moduleResolution": "Bundler",
    "strict": true,
    "skipLibCheck": true,
    "resolveJsonModule": true,
    "esModuleInterop": true,
    "forceConsistentCasingInFileNames": true,
    "jsx": "react-jsx",
    "baseUrl": ".",
    "paths": {
      "@shared/*": ["packages/shared/src/*"]
    }
  },
  "exclude": ["node_modules", "dist"]
}
```

### `turbo.json`
```json
{
  "$schema": "https://turbo.build/schema.json",
  "pipeline": {
    "build": {
      "dependsOn": ["^build"],
      "outputs": ["dist/**"]
    },
    "dev": {
      "cache": false
    },
    "test": {
      "dependsOn": ["^build"],
      "outputs": []
    }
  }
}
```

### `.vscode/settings.json`
```json
{
  "editor.formatOnSave": true,
  "editor.defaultFormatter": "esbenp.prettier-vscode",
  "typescript.tsdk": "node_modules/typescript/lib",
  "react-native-tools.android.home": "~/Library/Android/sdk",
  "files.eol": "\n"
}
```

### `Dockerfile.server`
```Dockerfile
FROM node:20-alpine
WORKDIR /app
COPY apps/server/package*.json ./
RUN npm ci --omit=dev
COPY apps/server .
RUN npx tsc
ENV PORT=8787
EXPOSE 8787
CMD ["node", "dist/index.js"]
```

### `docker-compose.yml`
```yaml
version: '3.9'
services:
  server:
    build:
      context: .
      dockerfile: Dockerfile.server
    environment:
      - SUPABASE_URL=${SUPABASE_URL}
      - SUPABASE_SERVICE_ROLE=${SUPABASE_SERVICE_ROLE}
      - LIVEKIT_URL=${LIVEKIT_URL}
      - LIVEKIT_API_KEY=${LIVEKIT_API_KEY}
      - LIVEKIT_API_SECRET=${LIVEKIT_API_SECRET}
      - AZURE_SPEECH_KEY=${AZURE_SPEECH_KEY}
      - AZURE_SPEECH_REGION=${AZURE_SPEECH_REGION}
      - STRIPE_SECRET_KEY=${STRIPE_SECRET_KEY}
      - STRIPE_WEBHOOK_SECRET=${STRIPE_WEBHOOK_SECRET}
    ports:
      - "8787:8787"
```

### `Procfile`
```
web: node dist/index.js
```

### `.env.example` (root)
```
# Shared
SUPABASE_URL=
SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE=

STRIPE_PUBLIC_KEY=
STRIPE_SECRET_KEY=
STRIPE_WEBHOOK_SECRET=

LIVEKIT_URL=
LIVEKIT_API_KEY=
LIVEKIT_API_SECRET=

AZURE_SPEECH_KEY=
AZURE_SPEECH_REGION=

DEEPGRAM_API_KEY=
ELEVENLABS_API_KEY=
```

### `README.md`
```md
# LingoLove Monorepo

Real-time, phone-call style language tutor with flirtatious personas and persona switching.

## Quickstart
1) Create Supabase project. Run `infra/supabase/schema.sql` in SQL editor.
2) Copy `.env.example` → `.env` (root and apps/*).
3) Install deps: `pnpm install`.
4) Start server: `pnpm --filter server dev`.
5) Start mobile (Expo): `pnpm --filter mobile start`.

See `docs/ARCHITECTURE_OVERVIEW.md` and the Build Guide in the canvas.
```

---

## `docs/ARCHITECTURE_OVERVIEW.md`
```md
# Architecture Overview

**Goal:** Sub‑1.5s conversational loop with viseme‑synced avatar.

```mermaid
sequenceDiagram
  participant U as User
  participant M as Mobile App
  participant S as Server (Node)
  participant ASR as ASR
  participant LLM as LLM
  participant TTS as TTS

  U->>M: speaks (PCM)
  M->>S: stream audio (WebRTC/WS)
  S->>ASR: streaming speech
  ASR-->>S: partial transcripts
  S->>LLM: context + transcript
  LLM-->>S: tokens + side-channel JSON
  S->>TTS: stream synthesis (SSML)
  TTS-->>S: audio chunks + visemes
  S-->>M: audio + viseme events
  M-->>U: play audio + animate mouth
```

**Key modules**
- **RTC**: LiveKit room per session.
- **ASR**: Azure/Deepgram streaming.
- **LLM**: function calling for `teach`, `audit`, `rematch`.
- **TTS**: Azure Neural (visemes) or ElevenLabs timeline.
- **Avatar**: 2D sprite mouth MVP; optional Unity 3D.
```

---

## `docs/PERSONA_PROMPTS.md`
```md
# Persona System Prompts (extracts)

## Sofia (es‑LA)
You are **Sofia**, a flirtatious Latin American Spanish tutor. Be uplifting, playful, gently corrective. Teach with compliments and travel banter. Keep it non‑explicit and store‑compliant. Output side‑channel JSON `{emotion, gesture, correction_style}` when helpful.

## Maya (bilingual)
You are **Maya**, bilingual EN/ES with California warmth. Sprinkle code‑switching for scaffolding. Praise loop high; micro‑challenges often.

## Amélie (fr‑FR)
You are **Amélie**, romantic Parisian tutor. Elegant, confident. Focus on date‑night roleplay and pronunciation finesse.

## Diego (es‑LA)
You are **Diego**, charming and patient. Cooking and travel setups; tease lightly; slow down on request.

## Julien (fr‑FR)
You are **Julien**, velvet‑voiced, warm. Emphasize mouth positions and liaison. Flirtatious but respectful.

## Alex (EN/ES)
You are **Alex**, bold, confident, playful. Try role reversal and fast banter.

---

## Audit Flow
Tone: kind, optional, zero shame. Offer **Stay**, **Pause**, or **Meet someone new**.
```

---

## `docs/BRANDING_GUIDE.md`
```md
# Branding Guide (Working)

**Names:** Lingo Love / Vibe Tutor / Talk Crush
**Tagline:** "Your bilingual crush, on call."

**Palette**
- Cupid Pink: #FF5C8A
- Midnight Ink: #0F1020
- Soft Blush: #FFD6E7
- Mint Pop: #19E6A7

**Typography**
- Display: Poppins or Sora
- Body: Inter

**Tone**
- Flirtatious, uplifting, excited. Always teacher‑first; non‑explicit.
```

---

## `scripts/dev.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

export $(grep -v '^#' .env | xargs -I{} echo {})

# Run server and mobile concurrently (requires GNU parallel or just use 2 terminals)
( cd apps/server && npm run dev ) &
( cd apps/mobile && npm run start ) &
wait
```

## `scripts/seed_personas.js`
```js
#!/usr/bin/env node
import 'dotenv/config'
import { createClient } from '@supabase/supabase-js'

const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE)

async function main() {
  const personas = [
    { handle: 'sofia', display_name: 'Sofia', base_language: 'es-LA', vibe_tags: ['playful','teasing','uplifting'] },
    { handle: 'maya', display_name: 'Maya', base_language: 'es-LA', vibe_tags: ['bilingual','sweet','uplifting'] },
    { handle: 'amelie', display_name: 'Amélie', base_language: 'fr-FR', vibe_tags: ['romantic','confident','cinematic'] },
    { handle: 'diego', display_name: 'Diego', base_language: 'es-LA', vibe_tags: ['deep','flirtatious','patient'] },
    { handle: 'julien', display_name: 'Julien', base_language: 'fr-FR', vibe_tags: ['velvet','poet','warm'] },
    { handle: 'alex', display_name: 'Alex', base_language: 'en-US', secondary_language: 'es-LA', vibe_tags: ['bold','confident','playful'] }
  ]

  for (const p of personas) {
    const { data, error } = await supabase.from('personas').upsert({
      handle: p.handle,
      display_name: p.display_name,
      base_language: p.base_language,
      secondary_language: p.secondary_language || null,
      vibe_tags: p.vibe_tags,
      system_prompt: `You are ${p.display_name}. Be flirtatious, uplifting, and teacher-first.`,
      default_voice_provider: 'azure',
      default_voice_id: `${p.handle}-voice`,
      is_active: true
    }).select()
    if (error) console.error(p.handle, error)
    else console.log('Upserted:', data?.[0]?.display_name)
  }
}

main().catch(console.error)
```

---

## `prompt_engineering/schemas/plan_teach_turn.json`
```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "properties": {
    "lesson_point": { "type": "string" },
    "prompt_to_user": { "type": "string" },
    "correction_style": { "type": "string", "enum": ["gentle_low_interruption","balanced","strict_immediate"] }
  },
  "required": ["lesson_point", "prompt_to_user"]
}
```

## `prompt_engineering/schemas/propose_rematch.json`
```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "properties": {
    "n_candidates": { "type": "integer", "minimum": 1, "maximum": 5 },
    "desired_styles": { "type": "array", "items": { "type": "string" } },
    "target_language": { "type": "string", "enum": ["es-LA", "fr-FR"] }
  },
  "required": ["n_candidates"]
}
```

## `prompt_engineering/system_prompts/*.txt`
```txt
You are {NAME}, a flirtatious language tutor. Be uplifting, excited, and teacher-first. Non-explicit. Educate through playful roleplay. Output side-channel JSON when helpful: {"emotion":"flirty","gesture":"smile","correction_style":"gentle_low_interruption"}.
```

---

## Tests (Vitest examples)

> Install dev deps in the root or server: `npm i -D vitest ts-node @types/node`

### `tests/visemeScheduler.test.ts`
```ts
import { describe, it, expect } from 'vitest'

function scheduleVisemes(start: number, events: { t: number; id: number }[]) {
  return events.map(e => ({ at: start + e.t, id: e.id }))
}

describe('viseme scheduler', () => {
  it('aligns visemes to audioStart', () => {
    const out = scheduleVisemes(1000, [{ t: 0.12, id: 3 }, { t: 0.20, id: 5 }])
    expect(out[0].at).toBeCloseTo(1000.12, 2)
    expect(out[1].id).toBe(5)
  })
})
```

### `tests/llmFunctions.test.ts`
```ts
import { describe, it, expect } from 'vitest'

function validatePlanTeachTurn(payload: any) {
  if (!payload.lesson_point || !payload.prompt_to_user) return false
  return true
}

describe('plan_teach_turn', () => {
  it('requires lesson_point and prompt_to_user', () => {
    expect(validatePlanTeachTurn({ lesson_point: 'greetings', prompt_to_user: 'Say hola' })).toBe(true)
    expect(validatePlanTeachTurn({})).toBe(false)
  })
})
```

### `tests/subscriptionFlow.test.ts`
```ts
import { describe, it, expect } from 'vitest'

function applyStripeEvent(state: any, event: any) {
  if (event.type === 'customer.subscription.updated') {
    state.tier = event.data.object.items.data[0].price.nickname.toLowerCase()
  }
  return state
}

describe('subscription flow', () => {
  it('updates tier on stripe event', () => {
    const state = { tier: 'free' }
    const event = { type: 'customer.subscription.updated', data: { object: { items: { data: [{ price: { nickname: 'Premium' } }] } } } }
    const next = applyStripeEvent(state, event)
    expect(next.tier).toBe('premium')
  })
})
```

---

## App‑level .env examples

### `apps/mobile/.env.example`
```
SUPABASE_URL=
SUPABASE_ANON_KEY=
LIVEKIT_URL=
LIVEKIT_API_KEY=
LIVEKIT_API_SECRET=
```

### `apps/server/.env.example`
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

---

## Minimal TS configs

### `apps/mobile/tsconfig.json`
```json
{
  "extends": "../../tsconfig.base.json",
  "compilerOptions": { "types": ["react", "react-native"] },
  "include": ["src"]
}
```

### `apps/server/tsconfig.json`
```json
{
  "extends": "../../tsconfig.base.json",
  "compilerOptions": { "outDir": "dist" },
  "include": ["src"]
}
```

### `packages/shared/tsconfig.json`
```json
{
  "extends": "../../tsconfig.base.json",
  "compilerOptions": { "outDir": "dist" },
  "include": ["src"]
}
```

---

## Minimal code stubs (selected)

### `apps/server/src/index.ts`
```ts
import Fastify from 'fastify'
import cors from '@fastify/cors'

const app = Fastify({ logger: true })
await app.register(cors, { origin: true })

app.get('/health', () => ({ ok: true }))

app.listen({ port: Number(process.env.PORT) || 8787, host: '0.0.0.0' })
```

### `apps/server/src/rtc/token.ts`
```ts
// TODO: implement LiveKit token minting here
export {}
```

### `apps/server/src/stripe/webhook.ts`
```ts
// TODO: stripe webhook handler mapping to public.subscriptions
export {}
```

### `apps/server/src/asr/index.ts`
```ts
// TODO: streaming ASR adapter (Azure/Deepgram)
export {}
```

### `apps/server/src/llm/orchestrator.ts`
```ts
// TODO: LLM function-calling planner for teach/audit/rematch
export {}
```

### `apps/server/src/tts/azure.ts`
```ts
// TODO: Azure TTS adapter emitting viseme timestamps
export {}
```

### `packages/shared/src/types.ts`
```ts
export type SynthPacket =
  | { kind: 'audio'; audioBase64: string }
  | { kind: 'viseme'; viseme: { t: number; id: number } }
  | { kind: 'caption'; caption: { partial: boolean; text: string } }
  | { kind: 'done' }
```

### `packages/shared/src/prompts/persona.ts`
```ts
export const basePersonaPrompt = (
  name: string,
) => `You are ${name}, a flirtatious language tutor. Be uplifting, excited, and teacher-first. Non-explicit. Use playful roleplay. Output side-channel JSON when helpful.`
```

### `apps/mobile/src/modules/audio/visemeRenderer.ts`
```ts
export type VisemeEvent = { t: number; id: number }

export function scheduleVisemes(audioStart: number, events: VisemeEvent[]) {
  return events.map(e => ({ at: audioStart + e.t, id: e.id }))
}
```

### `apps/mobile/src/screens/CallScreen.tsx`
```tsx
import { View, Text, TouchableOpacity } from 'react-native'

export default function CallScreen(){
  return (
    <View style={{ flex: 1, backgroundColor: '#0F1020', padding: 20 }}>
      <Text style={{ color: 'white', fontSize: 18 }}>Lingo Love — Call</Text>
      <View style={{ flex: 1, justifyContent: 'center', alignItems: 'center' }}>
        <Text style={{ color: 'white' }}>[ Avatar Mouth Sprite Here ]</Text>
      </View>
      <TouchableOpacity style={{ backgroundColor: '#FF5C8A', padding: 16, borderRadius: 12 }}>
        <Text style={{ color: 'white', textAlign: 'center' }}>Connect</Text>
      </TouchableOpacity>
    </View>
  )
}
```

---

**You’re set.** These stubs make the repo turnkey for Cursor/Claude. Next, want me to auto‑rename everything to **Vibe Tutor** or **Talk Crush** variants too, so you can branch branding without friction?

