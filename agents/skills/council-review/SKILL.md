---
name: council-review
description: Run independent thermo-nuclear code-quality reviews with a two-member council (Opus and Fable; standard or deep depth), then verify and reconcile their findings. Use when the user asks for review with council, thermo-nuclear review with council, or a council re-review of a PR, branch, or working-tree change.
---

# Council Review

Run `thermo-nuclear-code-quality-review` yourself and have each council member independently run that same installed skill. It owns the review criteria, read-only boundary, approval bar, and output format; do not duplicate its checklist.

## Council

Two members in addition to your own review, at one of two depths:

| Depth | When | Opus | Fable |
|---|---|---|---|
| Standard (default) | Any council review not asked to go deep | `opus`, effort `high` | `fable`, effort `medium` |
| Deep | The user asks for a deep, thorough or xhigh review | `opus`, effort `high` | `fable`, effort `xhigh` |

If a Codex CLI is installed, a deep review may add it as a third member with `xhigh` reasoning; never assume it is there.

Members must not delegate. Do not use fast mode unless requested. Report unavailable members or missing skills instead of silently substituting or claiming a complete council review.

## Workflow

1. Establish the exact repository, base, and target, including whether uncommitted changes are in scope. Give every member the same scope, intended behavior, constraints, and available validation evidence.
2. Ask each member to run `thermo-nuclear-code-quality-review` independently. Do not share your findings or another member's conclusions before the first pass. Perform your own review alongside theirs.
3. Verify material findings against the diff and surrounding code. For every Blocker/Major that claims a runtime failure, try to disprove it first: find who triggers it, how often, and which existing defense (validation, auth, constraint, atomic write, status check, retry/sweeper, single owner) stops it. Keep it Blocker/Major only if it clears the underlying skill's Evidence Bar; otherwise move it to Unverified risks or reject it with a one-line reason. Member agreement does not raise a finding — every member ran the same prompt. Do not add new failure chains you cannot trigger. Challenge proposed remedies too: seek the leanest coherent design that removes complexity while preserving the required behavior.
4. Discuss important disagreements with the same members in their existing sessions. Provide evidence and counterexamples; convince or be convinced. Agreement is not proof. Stop when objections are resolved, remaining disagreement is explicit, or further discussion is unlikely to change the verdict.
5. Deliver one consolidated review in the underlying skill's format. Include the reviewed scope, material disagreements and rejected claims, and validation limitations. Own the final verdict rather than pasting three reviews.

### Running the members

Standard: run both members as Claude Code subagents straight away, in one message so they run in parallel. Use the Agent tool with `subagent_type: general-purpose`, the model and `effort` from the table, and tell each to read and follow `~/.claude/skills/thermo-nuclear-code-quality-review/SKILL.md`, stay read-only and not delegate.

Deep: try pi first, from the reviewed repository, with separate task-specific sessions:

```bash
pi -p --approve --session /tmp/council-review-<task>-fable.jsonl --model anthropic/claude-fable-5-2 --thinking xhigh "Run thermo-nuclear-code-quality-review independently. <scope and context>. Do not delegate."
pi -p --approve --session /tmp/council-review-<task>-opus.jsonl --model anthropic/claude-opus-5-5 --thinking high "Run thermo-nuclear-code-quality-review independently. <scope and context>. Do not delegate."
```

pi can exit 0 even when the API call failed, so check each member's output, not the exit code. If the output has no review, contains `"type":"error"`, or shows a 429/`rate_limit_error`, spend-limit, auth or connection error, rerun that member as a Claude Code subagent at the deep model and effort, without asking. If one member fails for a quota or spend reason, skip pi for the other and go straight to a subagent. In the consolidated review, say which members ran as subagents and why.

Reuse each member's session and model for follow-ups (the pi session, or SendMessage to the subagent). Temporary council prompts and session files are allowed; the reviewed code stays read-only.

For re-reviews, resolve the current target again, provide the changed evidence, and recheck previous findings rather than carrying them forward as facts. For multiple PRs, give a verdict per PR and check their interaction.
