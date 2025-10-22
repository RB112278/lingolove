#!/usr/bin/env bash
# Helper script to commit work at each stub/milestone
# Usage: ./scripts/commit-stub.sh "description of what was added"

set -euo pipefail

if [ $# -eq 0 ]; then
  echo "Error: Please provide a commit message"
  echo "Usage: ./scripts/commit-stub.sh \"your commit message\""
  exit 1
fi

DESCRIPTION="$1"

# Stage all changes
git add -A

# Check if there are changes to commit
if git diff --cached --quiet; then
  echo "No changes to commit"
  exit 0
fi

# Show what will be committed
echo "Changes to be committed:"
git diff --cached --name-status
echo ""

# Create commit
git commit -m "$(cat <<EOF
${DESCRIPTION}

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"

echo ""
echo "✓ Committed successfully!"
git log -1 --oneline
