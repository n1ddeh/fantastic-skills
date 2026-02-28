#!/usr/bin/env bash
# Fetches unresolved review threads for a PR using GitHub GraphQL API.
# Usage: fetch_pr_comments.sh <owner> <repo> <pr_number>
#
# Returns JSON with unresolved review threads including comment details.
# Requires: gh CLI authenticated with repo scope.

set -euo pipefail

OWNER="${1:?Usage: fetch_pr_comments.sh <owner> <repo> <pr_number>}"
REPO="${2:?Usage: fetch_pr_comments.sh <owner> <repo> <pr_number>}"
PR_NUMBER="${3:?Usage: fetch_pr_comments.sh <owner> <repo> <pr_number>}"

gh api graphql -f query="
{
  repository(owner: \"${OWNER}\", name: \"${REPO}\") {
    pullRequest(number: ${PR_NUMBER}) {
      body
      headRefName
      reviewThreads(first: 100) {
        nodes {
          isResolved
          comments(first: 20) {
            nodes {
              id
              databaseId
              body
              author { login }
              path
              line
              diffHunk
              createdAt
            }
          }
        }
      }
    }
  }
}"
