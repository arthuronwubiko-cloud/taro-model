---
name: agent-debugging
description: Use when an AI agent or multi-agent workflow fails, loops infinitely, hallucinates tool calls, ignores instructions, or produces wrong outputs from traces and logs.
---
# Agent Debugging

Diagnose failed or degraded AI agent runs from execution traces, tool logs, prompts, and artifacts.

## Trigger Cues
- **User asks:** "why did the agent fail?", "agent is looping", "hallucinated tool call", "debug this trace", "multi-agent run went wrong"
- **Do NOT use when:** Debugging a Superpowers skill/session meta-issue (use `diagnosing-superpowers`) or designing a new agent (use `agent-design`).

## Workflow
1. **Pinpoint First Divergence**: Read trace chronologically (`prompt -> system/skills -> reasoning -> tool call -> tool output -> response`) and find the *first* step that went off-track.
2. **Classify Failure Mode**:
   - *Instruction Ambiguity*: Conflicting rules or buried constraints
   - *Context/Retrieval*: Missing file, truncated output, stale state, context overload
   - *Tool/Schema*: Bad args, ignored error, missing fallback
   - *Planning/Loop*: Infinite retries, unverified completion, bad decomposition
   - *External/Env*: Permissions, API 4xx/5xx, flaky tooling
3. **Fix at the Right Layer**: Tighten prompt/skill cues, tool schemas, or guardrails (loop limits, verification gates) and validate on a minimal reproducer.