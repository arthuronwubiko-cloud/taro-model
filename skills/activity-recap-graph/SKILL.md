---
name: activity-recap-graph
description: Use when ending a work session or summarizing complex multi-step work, decisions, file changes, and outcomes into a knowledge graph and RECAP.md for quick revision.
---
# Activity Recap Graph

Distill a coding session or investigation into a structured Mermaid knowledge graph and `RECAP.md` for rapid future context recovery.

## Trigger Cues
- **User asks:** "recap this session", "build a knowledge graph", "write RECAP.md", "summarize what we did", "handoff notes"
- **Timing cues:** End of a multi-step debugging/feature session or before pausing work
- **Do NOT use when:** User wants numeric/time-series plots (use `activity-chart`).

## Workflow
1. **Extract Entities**: Modified/created files, key decisions (and rejected options), root causes found, and verified commands/tests.
2. **Build Knowledge Graph**: Use a concise Mermaid `flowchart LR` or `graph TD` connecting `Goal/Issue -> Decision/Fix -> File/Symbol -> Verification`. Quote labels with `()` or `[]`.
3. **Write `RECAP.md`**:
   - **TL;DR** (3–5 bullets)
   - **Knowledge Graph** (Mermaid)
   - **Key Files & Symbols**
   - **Next Session Starting Point** (open questions / exact next command)