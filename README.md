# fantastic-skills

A collection of Claude Code skills for PR workflows, code review, and project management — with personality.

## What's Inside

| Skill | What it does |
|---|---|
| **review-pr-chomper** | Deep code review with a skeptic agent. Chomper is a ruthless but fair shark reviewer. |
| **summarize-changes** | Generates structured PR summaries from diffs |
| **open-graphite-stacks** | Discovers your open Graphite stacks across all repos |
| **review-graphite-stack-chomper** | Reviews an entire Graphite stack in parallel |
| **resolve-pr-feedback-bubbles** | Auto-resolves PR review comments. Bubbles drafts replies. |
| **create-linear-ticket** | Creates Linear tickets with configurable defaults |

## Quick Start

1. Clone this repo
2. Copy `config.example.yaml` to `config.yaml` and fill in your values
3. Copy or symlink the skills you want into `~/.claude/skills/`:
   ```bash
   ln -s $(pwd)/review-pr-chomper ~/.claude/skills/review-pr-chomper
   ln -s $(pwd)/summarize-changes ~/.claude/skills/summarize-changes
   # ... etc
   ```
4. Start using them in Claude Code — they trigger on natural language

## Dependencies

- **Required:** [GitHub CLI](https://cli.github.com/) (`gh`) — authenticated
- **For stack skills:** [Graphite CLI](https://graphite.dev/) (`gt`)
- **For Linear integration:** Linear MCP server configured in Claude Code

## Meet the Crew

<table>
<tr>
<td width="256">
<img width="256" height="256" alt="chomper_profile" src="https://github.com/user-attachments/assets/294d9733-904c-4efe-80c9-c8b71326a5e0" />
</td>
<td>
<strong>Chomper</strong> — A code reviewer who happens to be a shark. Once a senior engineer who watched a null pointer take down production on New Year's Eve. Can't help himself with ocean puns. Reviews your code with severity levels (Bug, Warning, Suggestion) and runs a Skeptic Agent to filter out false positives.
</td>
</tr>
<tr>
<td width="256">
<img width="256" height="256" alt="bubbles_profile" src="https://github.com/user-attachments/assets/77cf34c7-6309-46a6-95f6-c2a6da4081d8" />
</td>
<td>
<strong>Bubbles</strong> — A friendly whale who resolves PR review comments. Evaluates each comment for merit before acting, drafts thoughtful replies, and pushes back respectfully when a suggestion would make things worse.
</td>
</tr>
</table>

## Configuration

Copy `config.example.yaml` to `config.yaml` and customize. See the file for detailed comments on each option.

Key settings:
- **user.email** — for Linear ticket assignment
- **linear.*** — team, labels, and defaults for ticket creation
- **commits.issue_id_pattern** — regex for issue IDs in branch names (default: `[A-Z]+-[0-9]+`)
