---
name: activity-chart
description: Use when the user asks to chart, plot, graph, or visualize activity logs, git commits, session history, metrics, or time-series data. Don't use for architectural diagrams or knowledge graphs (use activity-recap-graph).
---
# Activity Chart

Turn past activity data into clear, concise visual charts.

## Trigger Cues
- **User asks:** "chart", "plot", "graph", "visualize", "show trends over time", "commit frequency", "activity breakdown"
- **Inputs present:** `git log`, CSV/JSON metrics, `VERIFICATION-LOG.md`, server/CI logs, time-series data
- **Do NOT use when:** User wants a relationship/knowledge graph or session summary (use `activity-recap-graph`) or a full UI dashboard (use `web-app-development`).

## Workflow
1. **Normalize Data**: Extract timestamps, categories, and numeric values. Pick an appropriate granularity (hourly/daily/weekly) so labels stay legible.
2. **Match Chart to Question**:
   - *Trend over time* -> Line or bar chart
   - *Category comparison* -> Horizontal bar chart (sorted descending)
   - *Activity density* -> Calendar/matrix heatmap
3. **Generate**: Write a clean Python (`matplotlib`/`seaborn`) script saving a PNG, or a self-contained HTML artifact for interactive exploration. Include title, subtitle (date range + sample size), labeled axes with units, and muted accessible colors.
4. **Deliver**: Show the chart plus 2–3 crisp bullet takeaways (peaks, trends, anomalies).