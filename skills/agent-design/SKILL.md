---
name: agent-design
description: Use when designing an AI feature or automation and deciding between a deterministic workflow vs. an autonomous agent, or writing a single-process agent spec. Don't use for debugging failed runs (use agent-debugging).
---
# Agent Design

Evaluate whether a task needs a deterministic workflow or an autonomous agent, and write minimal, testable single-process agent specs.

## Trigger Cues
- **User asks:** "should this be an agent or workflow?", "design an AI agent", "agent spec", "multi-agent vs single-agent", "automation architecture"
- **Complexity Red Flag:** If steps are predictable upfront, DO NOT build an autonomous agent—use a deterministic workflow.

## 1. Agent vs. Workflow Gate
- **Deterministic Workflow** when steps/branches are known upfront, latency/cost/auditability must be tight, and code + targeted LLM calls suffice.
- **Autonomous Agent** only when the path depends dynamically on intermediate observations and requires flexible tool use/recovery.
- **Single-Process First**: Exhaust a single-process loop before adding multi-agent orchestration.

## 2. Single-Process Agent Spec
1. **Goal & Done Criteria** (observable)
2. **Inputs & On-Demand Context**
3. **Minimal Tool Surface** (well-typed read/write/verify tools)
4. **Control Loop & Guardrails** (max steps/budget, destructive-action gates, verification before completion)
5. **Escalation Rules** (when to stop and ask vs. retry)
6. **Eval Plan** (5–10 happy, edge, and adversarial cases)