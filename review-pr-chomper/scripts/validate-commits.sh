#!/usr/bin/env bash
# Validates that commits belonging to this branch follow the format:
#   PROJ-123 Description of what was done
#
# Usage: validate-commits.sh [ISSUE_ID]
#   If ISSUE_ID is omitted, extracts it from the current branch name.
#
# Output:
#   PASS: All N commits follow the format
#   FAIL: <hash> <message>    (for each non-conforming commit)
# Exit 0 on pass, exit 1 on fail.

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

# Collect this branch's commits (contiguous run from HEAD prefixed with any issue ID)
COMMITS=()
while IFS= read -r line; do
  MSG=$(echo "$line" | cut -d' ' -f2-)
  if echo "$MSG" | grep -qE "^[A-Z]+-[0-9]+"; then
    COMMITS+=("$line")
  else
    break
  fi
done < <(git log --oneline)

if [[ ${#COMMITS[@]} -eq 0 ]]; then
  echo "FAIL: No commits found with issue ID prefix"
  exit 1
fi

FAILURES=()
for line in "${COMMITS[@]}"; do
  HASH=$(echo "$line" | cut -d' ' -f1)
  MSG=$(echo "$line" | cut -d' ' -f2-)
  # Must start with the specific issue ID, then a space, then a description
  if ! echo "$MSG" | grep -qE "^${ISSUE_ID} .+"; then
    FAILURES+=("$line")
  fi
done

if [[ ${#FAILURES[@]} -eq 0 ]]; then
  echo "PASS: All ${#COMMITS[@]} commits follow the format"
  exit 0
else
  echo "FAIL: ${#FAILURES[@]} commit(s) do not follow the format '${ISSUE_ID} <description>':"
  for f in "${FAILURES[@]}"; do
    echo "  $f"
  done
  exit 1
fi
