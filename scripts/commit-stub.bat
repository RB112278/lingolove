@echo off
REM Helper script to commit work at each stub/milestone
REM Usage: scripts\commit-stub.bat "description of what was added"

if "%~1"=="" (
  echo Error: Please provide a commit message
  echo Usage: scripts\commit-stub.bat "your commit message"
  exit /b 1
)

set "DESCRIPTION=%~1"

REM Stage all changes
git add -A

REM Check if there are changes to commit
git diff --cached --quiet
if %ERRORLEVEL% EQU 0 (
  echo No changes to commit
  exit /b 0
)

REM Show what will be committed
echo Changes to be committed:
git diff --cached --name-status
echo.

REM Create commit
git commit -m "%DESCRIPTION%

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"

echo.
echo ✓ Committed successfully!
git log -1 --oneline
