# Git Workflow for LingoLove

This guide explains how to save your progress at each development stub/milestone.

## Quick Start

The repository is already initialized with Git. You can commit changes at any time using the helper scripts.

## Committing at Each Stub

### Windows (Recommended)
```bash
scripts\commit-stub.bat "Add server index.ts with Fastify setup"
```

### Mac/Linux
```bash
./scripts/commit-stub.sh "Add server index.ts with Fastify setup"
```

## Recommended Commit Points

Follow these milestones to create logical commits as you build:

### 1. Project Structure
```bash
scripts\commit-stub.bat "Scaffold monorepo structure (apps, packages, infra)"
```

### 2. Configuration Files
```bash
scripts\commit-stub.bat "Add TypeScript configs, ESLint, Prettier, Turbo"
```

### 3. Shared Package
```bash
scripts\commit-stub.bat "Add shared types and persona prompts"
```

### 4. Database Setup
```bash
scripts\commit-stub.bat "Create Supabase schema and seed scripts"
```

### 5. Server - Core Setup
```bash
scripts\commit-stub.bat "Add server index.ts with Fastify and health check"
```

### 6. Server - RTC
```bash
scripts\commit-stub.bat "Add LiveKit token minting endpoint"
```

### 7. Server - ASR
```bash
scripts\commit-stub.bat "Add streaming ASR adapter (Azure/Deepgram)"
```

### 8. Server - LLM
```bash
scripts\commit-stub.bat "Add LLM orchestrator with function calling"
```

### 9. Server - TTS
```bash
scripts\commit-stub.bat "Add Azure TTS adapter with viseme timestamps"
```

### 10. Server - Stripe
```bash
scripts\commit-stub.bat "Add Stripe webhook handler and subscription sync"
```

### 11. Mobile - Core Setup
```bash
scripts\commit-stub.bat "Initialize React Native app with Expo"
```

### 12. Mobile - Supabase
```bash
scripts\commit-stub.bat "Add Supabase client and auth helpers"
```

### 13. Mobile - LiveKit
```bash
scripts\commit-stub.bat "Add LiveKit room connection and audio handling"
```

### 14. Mobile - Viseme Renderer
```bash
scripts\commit-stub.bat "Add viseme scheduler and mouth animation"
```

### 15. Mobile - Session State
```bash
scripts\commit-stub.bat "Add Zustand store for session management"
```

### 16. Mobile - Call Screen
```bash
scripts\commit-stub.bat "Add CallScreen with connect/disconnect UI"
```

### 17. Mobile - Rematch Flow
```bash
scripts\commit-stub.bat "Add RematchSheet and CandidateCard components"
```

### 18. Mobile - Paywall
```bash
scripts\commit-stub.bat "Add PaywallScreen with Stripe integration"
```

### 19. Tests
```bash
scripts\commit-stub.bat "Add unit tests for viseme scheduler and LLM functions"
```

### 20. Final MVP
```bash
scripts\commit-stub.bat "Complete MVP: end-to-end call flow working"
```

## Manual Git Commands

If you prefer to commit manually:

### Stage and commit
```bash
git add .
git commit -m "Your commit message"
```

### View commit history
```bash
git log --oneline
```

### View status
```bash
git status
```

### Create a branch for experimentation
```bash
git checkout -b feature/new-persona-system
```

### Return to main branch
```bash
git checkout master
```

## Best Practices

1. **Commit frequently** - Save after each working stub
2. **Write descriptive messages** - Explain what was added/changed
3. **Test before committing** - Make sure code runs without errors
4. **Keep commits focused** - One feature/component per commit
5. **Review changes** - Use `git status` and `git diff` before committing

## Remote Repository (Optional)

To backup your work to GitHub/GitLab:

### 1. Create a new repository on GitHub
- Go to github.com and create a new repo (don't initialize with README)

### 2. Add remote and push
```bash
git remote add origin https://github.com/yourusername/lingolove.git
git branch -M main
git push -u origin main
```

### 3. Push future changes
```bash
git push
```

## Automated Commits (Advanced)

If you want to auto-commit after running certain commands, you can create Git hooks:

### Post-build hook (`.git/hooks/post-commit`)
```bash
#!/bin/sh
# Automatically tag commits with build status
echo "Build successful at $(date)" >> build.log
```

Make it executable:
```bash
chmod +x .git/hooks/post-commit
```

## Troubleshooting

### Undo last commit (keep changes)
```bash
git reset --soft HEAD~1
```

### Discard all uncommitted changes
```bash
git reset --hard HEAD
```

### View what changed in last commit
```bash
git show
```

### Commit with different author
```bash
git commit --author="Your Name <your@email.com>" -m "Message"
```
