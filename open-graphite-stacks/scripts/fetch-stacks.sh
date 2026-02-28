#!/usr/bin/env zsh
# Fetches all open PRs by @me across all repos where the user has open PRs,
# enriches with review thread counts, groups into stacks, and outputs pre-grouped JSON.
#
# Auto-discovers repos via GitHub search API (no hardcoded repo list).
#
# Output format:
# {
#   "my-backend": {
#     "stacks": [
#       [
#         { "number": 101, "title": "...", "isDraft": false, "reviewDecision": "APPROVED",
#           "totalThreads": 5, "resolvedThreads": 2 },
#         { "number": 102, ... }
#       ]
#     ],
#     "standalone": [
#       { "number": 115, "title": "...", ... }
#     ]
#   },
#   "my-frontend": { ... }
# }
#
# Stacks are ordered trunk-to-tip (index 0 is closest to trunk).
# Standalone PRs are those whose baseRefName is a trunk branch with no upstack PRs.

set -euo pipefail

# Step 1: Discover all repos where the authenticated user has open PRs
REPOS_JSON=$(gh api -X GET "search/issues" \
  -f q="is:pr is:open author:@me" \
  -f per_page=100 \
  --jq '[.items[].repository_url] | map(split("/") | .[-2:] | join("/")) | unique')

REPOS=($(echo "$REPOS_JSON" | jq -r '.[]'))

if [ ${#REPOS[@]} -eq 0 ]; then
  echo '{}'
  exit 0
fi

# Step 2: Fetch open PRs from all discovered repos in parallel
for repo_full in "${REPOS[@]}"; do
  repo_name=$(echo "$repo_full" | cut -d'/' -f2)
  gh pr list --repo "$repo_full" --state open --author @me \
    --json number,headRefName,baseRefName,title,isDraft,reviewDecision \
    --limit 100 > "/tmp/stacks_${repo_name}.json" &
done
wait

# Step 3: Build a single batched GraphQL query for all PRs across all repos
QUERY="{"
ALIAS_MAP=""
alias_idx=0

for repo_full in "${REPOS[@]}"; do
  owner=$(echo "$repo_full" | cut -d'/' -f1)
  repo_name=$(echo "$repo_full" | cut -d'/' -f2)
  pr_file="/tmp/stacks_${repo_name}.json"
  count=$(jq length "$pr_file")
  for ((i=0; i<count; i++)); do
    number=$(jq -r ".[$i].number" "$pr_file")
    alias="pr_${alias_idx}"
    ALIAS_MAP="${ALIAS_MAP}${alias}:${repo_name}:${number}\n"
    QUERY="${QUERY} ${alias}: repository(owner: \"${owner}\", name: \"${repo_name}\") { pullRequest(number: ${number}) { reviewThreads(first: 100) { totalCount nodes { isResolved } } } }"
    alias_idx=$((alias_idx + 1))
  done
done
QUERY="${QUERY} }"

# Step 4: Execute the single batched GraphQL query (skip if no PRs)
if [ "$alias_idx" -gt 0 ]; then
  GQL_RESULT=$(gh api graphql -f "query=${QUERY}")
else
  GQL_RESULT='{"data":{}}'
fi

# Step 5: Build jq args dynamically — one --argjson per repo
JQ_ARGS=()
REPO_NAMES=()
for repo_full in "${REPOS[@]}"; do
  repo_name=$(echo "$repo_full" | cut -d'/' -f2)
  REPO_NAMES+=("$repo_name")
  JQ_ARGS+=(--argjson "$repo_name" "$(cat /tmp/stacks_${repo_name}.json)")
done

# Step 6: Enrich PRs with thread counts, group into stacks, and output
jq -n \
  "${JQ_ARGS[@]}" \
  --argjson gql "$GQL_RESULT" \
  --arg alias_map "$(echo "$ALIAS_MAP")" \
  --arg repo_list "$(printf '%s\n' "${REPO_NAMES[@]}")" \
  '
  # Parse alias map into lookup
  ($alias_map | split("\n") | map(select(. != "")) | map(split(":")) |
    map({key: .[0], value: {repo: .[1], number: (.[2] | tonumber)}}) | from_entries
  ) as $amap |

  # Build thread count lookup
  ([$gql.data | to_entries[] | . as $entry |
    $amap[$entry.key] as $info |
    {
      key: "\($info.repo):\($info.number)",
      value: {
        totalThreads: $entry.value.pullRequest.reviewThreads.totalCount,
        resolvedThreads: ([$entry.value.pullRequest.reviewThreads.nodes[] | select(.isResolved == true)] | length)
      }
    }
  ] | from_entries) as $threads |

  # Enrich PRs with thread counts
  def enrich(repo):
    map(. + ($threads["\(repo):\(.number)"] // {totalThreads: 0, resolvedThreads: 0}));

  # Check if a branch name is a trunk branch
  def is_trunk:
    . == "develop" or . == "main" or . == "master" or startswith("release/");

  # Group PRs into stacks using base-branch chain traversal
  def group_stacks:
    . as $prs |
    # Build lookup: headRefName -> PR
    ($prs | map({key: .headRefName, value: .}) | from_entries) as $by_head |
    # Build lookup: baseRefName -> [PRs] (for upstack traversal)
    (reduce $prs[] as $pr ({}; .[$pr.baseRefName] += [$pr])) as $by_base |

    # Walk upstack from a given branch name, collecting ordered PRs
    def walk_up(branch):
      ($by_base[branch] // []) as $children |
      if ($children | length) == 0 then []
      else
        # For each child, add it then recurse from its head
        [($children[] | . , (walk_up(.headRefName)[]))]
      end;

    # Find all root PRs (baseRefName is trunk)
    [$prs[] | select(.baseRefName | is_trunk)] as $roots |

    # For each root, build a stack by walking upstack
    [$roots[] | . as $root |
      [$root] + walk_up($root.headRefName)
    ] as $all_stacks |

    # Separate standalone (length 1) from multi-PR stacks
    {
      stacks: [$all_stacks[] | select(length > 1)] | sort_by(.[0].number),
      standalone: [$all_stacks[] | select(length == 1) | .[0]] | sort_by(.number)
    };

  # Strip branch names from output (not needed for display)
  def clean:
    map(del(.headRefName, .baseRefName));

  # Parse repo list
  ($repo_list | split("\n") | map(select(. != ""))) as $repos |

  # Build output object dynamically for each repo
  reduce $repos[] as $repo ({}; . + {
    ($repo): (env[$repo] // $ARGS.named[$repo] // []) | enrich($repo) | group_stacks |
      .stacks = [.stacks[] | clean] | .standalone = (.standalone | clean)
  })
  '

# Cleanup
for repo_full in "${REPOS[@]}"; do
  repo_name=$(echo "$repo_full" | cut -d'/' -f2)
  rm -f "/tmp/stacks_${repo_name}.json"
done
