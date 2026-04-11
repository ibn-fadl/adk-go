#!/bin/bash
set -e

# Verify clean working directory
if [ -n "$(git status --porcelain)" ]; then
  echo "Error: Working directory is not clean. Commit or stash your changes before syncing."
  exit 1
fi

# Ensure we are on dist/vanity branch
git checkout dist/vanity

# Fetch latest from main (assuming main exists locally)
echo "Merging main into dist/vanity..."
# We use --no-commit and --no-ff as requested.
# If merge fails due to conflicts, we catch it.
set +e
git merge main --no-commit --no-ff
MERGE_STATUS=$?
set -e

if [ $MERGE_STATUS -ne 0 ]; then
  # Get list of conflicted files
  CONFLICTED_FILES=$(git diff --name-only --diff-filter=U)
  
  # Check if there are conflicts in files other than go.mod
  OTHER_CONFLICTS=$(echo "$CONFLICTED_FILES" | grep -v "^go.mod$" || true)
  
  if [ -n "$OTHER_CONFLICTS" ]; then
    echo "Error: Merge conflicts detected in the following files:"
    echo "$OTHER_CONFLICTS"
    echo "Please resolve conflicts manually, then finish the sync."
    exit 1
  fi
  
  echo "Only go.mod conflict detected (or no other conflicts). Proceeding with identity lock."
fi

# Identity Lock: Force first line of go.mod back to module go.ibnfadl.com/adk
# Using sed with compatible syntax for Darwin/BSD
sed -i '' '1s|^module .*|module go.ibnfadl.com/adk|' go.mod

# Global Source Identity Lock: Replace upstream module path with vanity path in all .go files
find . -name "*.go" -exec sed -i '' 's|google.golang.org/adk|go.ibnfadl.com/adk|g' {} +

# Dependency Sync
go mod tidy

# Stage everything
git add .

# Check if there are changes to commit (merge might be empty if already up to date)
if git diff --cached --quiet; then
  echo "Already up to date."
else
  # Auto-Commit
  git commit -m "chore: sync with main and preserve vanity identity"
  echo "Sync completed successfully."
fi
