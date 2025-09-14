
# Bloomsbury Digital Resources - Analytics Portfolio Project (Synthetic Data)

This project simulates the day-to-day analytics Bloomsbury Digital Resources (BDR).
It includes **sales reporting**, **usage reporting**, **gap analysis**, **forecast variance**, **campaign performance**, and **data integrity checks**.

## Contents (CSV)
- `accounts.csv` - institutional accounts (region, type, subject focus, renewal dates).
- `products.csv` – digital products & platforms with subject codes and list prices.
- `subscriptions.csv` – New/Renewal subscriptions with revenue.
- `opportunities.csv` – Salesforce-like opportunities with stages and forecast categories.
- `usage.csv` – COUNTER-style monthly usage (searches, item requests, investigations).
- `google_analytics.csv` – daily web engagement for product/education pages.
- `campaigns.csv` – marketing campaigns with spend, region, channel.
- `trials.csv` – trial accounts and conversion outcomes.
- `subject_codes.csv` – valid (and legacy) subject codes for data integrity tasks.

## SQL
- `bloomsbury_project.sql` – DDL (table schemas) and exemplar KPI queries:
  - Sales by product and quarter
  - Growth of customer base by type and region
  - Renewal vs New split
  - Forecast variance (actual vs Closed Won)
  - Usage at-risk (QoQ decline ≥30% or below-threshold)
  - Gap analysis (engaged regions but no active subs)
  - Campaign performance (trials, conversions, ROI proxy)
  - Salesforce clean-up checks (missing annotations, stage/date inconsistencies, subject mismatches)

## How to Use
1. Load CSVs into your database (e.g. MySQL).
2. Run `bloomsbury_project.sql` to create tables and execute KPI queries
3. Build dashboards (Tableau/PowerBI) for:
   - Sales by product/platform
   - Renewal vs new
   - At-risk accounts by usage trend
   - Trial-to-sale conversion and campaign ROI
   - Target institutions (gap analysis)

## Notes
- Dataset is synthetic 
- Some inconsistencies are deliberate to demonstrate **data integrity and clean-up** tasks
