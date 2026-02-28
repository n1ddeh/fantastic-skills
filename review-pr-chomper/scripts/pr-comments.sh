#!/usr/bin/env bash
# Fetches unresolved PR review comments in a compact format.
# Requires: gh CLI authenticated
#
# Usage: pr-comments.sh
#   Detects the PR for the current branch automatically.
#
# Output (one block per unresolved thread):
#   ---
#   @author | file:line | comment_id:123
#   > comment body (first 500 chars)
#
# Exit 0 with output, exit 1 if no PR or no unresolved comments.

set -euo pipefail

# Get PR number for current branch
PR_NUMBER=$(gh pr view --json number --jq '.number' 2>/dev/null) || {
  echo "NO_PR"
  exit 0
}

# Get repo owner/name
REPO=$(gh repo view --json nameWithOwner --jq '.nameWithOwner')
OWNER=$(echo "$REPO" | cut -d'/' -f1)
NAME=$(echo "$REPO" | cut -d'/' -f2)

# Fetch unresolved review threads via GraphQL
RESPONSE=$(gh api graphql -f query="
{
  repository(owner: \"${OWNER}\", name: \"${NAME}\") {
    pullRequest(number: ${PR_NUMBER}) {
      reviewThreads(first: 100) {
        nodes {
          isResolved
          comments(first: 1) {
            nodes {
              databaseId
              body
              author { login }
              path
              line
            }
          }
        }
      }
    }
  }
}")

# Parse and format — unresolved threads first, then resolved (for dedup)
echo "$RESPONSE" | python3 -c "
import json, sys
data = json.load(sys.stdin)
threads = data['data']['repository']['pullRequest']['reviewThreads']['nodes']
unresolved = 0
resolved = 0

for t in threads:
    if t['isResolved']:
        continue
    c = t['comments']['nodes'][0]
    author = c['author']['login'] if c.get('author') else 'unknown'
    path = c.get('path', '?')
    line = c.get('line', '?')
    db_id = c.get('databaseId', '?')
    body = c.get('body', '').replace('\n', '\n> ')[:500]
    unresolved += 1
    print(f'---')
    print(f'@{author} | {path}:{line} | comment_id:{db_id}')
    print(f'> {body}')
    print()

if unresolved == 0:
    print('NO_COMMENTS')
else:
    print(f'TOTAL: {unresolved} unresolved thread(s)')

# Resolved comments (for deduplication only)
for t in threads:
    if not t['isResolved']:
        continue
    c = t['comments']['nodes'][0]
    author = c['author']['login'] if c.get('author') else 'unknown'
    path = c.get('path', '?')
    line = c.get('line', '?')
    body = c.get('body', '').replace('\n', '\n> ')[:500]
    resolved += 1
    if resolved == 1:
        print()
        print('=== RESOLVED (for dedup only) ===')
    print(f'---')
    print(f'@{author} | {path}:{line} | resolved')
    print(f'> {body}')
    print()

if resolved > 0:
    print(f'TOTAL: {resolved} resolved thread(s)')
"
