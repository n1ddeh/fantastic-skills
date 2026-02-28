#!/usr/bin/env bash
# Finds the diff base for a Graphite stack branch.
# Walks backwards from HEAD collecting commits prefixed with the branch's
# Linear issue ID, then outputs the parent of the oldest such commit.
#
# Usage: diff-base.sh [ISSUE_ID]
#   If ISSUE_ID is omitted, extracts it from the current branch name.
#
# Output (one line):  <base_sha>
# Exit 1 if no issue ID found or no matching commits.

set -euo pipefail

ISSUE_ID="${1:-}"

if [[ -z "$ISSUE_ID" ]]; then
  BRANCH=$(git branch --show-current)
  ISSUE_ID=$(echo "$BRANCH" | grep -oE '[A-Z]+-[0-9]+' | head -1)
fi

if [[ -z "$ISSUE_ID" ]]; then
  echo "ERROR: No Linear issue ID found" >&2
  exit 1
fi

# Walk backwards from HEAD, stop at first commit not prefixed with the issue ID
OLDEST=""
while IFS= read -r line; do
  HASH=$(echo "$line" | cut -d' ' -f1)
  MSG=$(echo "$line" | cut -d' ' -f2-)
  if echo "$MSG" | grep -qE "^${ISSUE_ID}\b"; then
    OLDEST="$HASH"
  else
    break
  fi
done < <(git log --oneline)

if [[ -z "$OLDEST" ]]; then
  echo "ERROR: No commits found prefixed with $ISSUE_ID" >&2
  exit 1
fi

# Output the parent of the oldest matching commit
echo "${OLDEST}^"
