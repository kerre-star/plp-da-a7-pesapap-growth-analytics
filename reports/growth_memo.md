# Growth Memo: Simplified Sign-up Screen
**To:** Head of Growth | **From:** Data Analytics | **Data:** Jan–13 Jun 2026, 3,000 users

## Result
Group B (simplified sign-up) converted **13.8%** (215 of 1,557) vs **10.5%** (151 of 1,443) for group A: **+3.3 pp, a 32% relative lift**.
Chi-square test p = 0.005; 95% CI for the difference **+1.0 to +5.7 pp**. We reject "no difference" at the 5% level.

## Impact
At the central estimate, rollout adds about **33 conversions per 1,000 new sign-ups** (range 10–57). At roughly 750 sign-ups a month (3,000 over 4 months) that is **~25 extra conversions a month** (range ~8–43).
Illustratively, valid GMV averages **KES 4,034 per active user** over the period (KES 10.96M across 2,716 active users), so if a converted user behaves like an average active user, 25 extra conversions is about **KES 100k extra GMV per month**. This is a rough estimate, not revenue: we hold no fee data.
Context: 90.5% of users ever transact, 54.6% within 30 days, and 55–59% of a cohort stays active in months 1–3.

## Recommendation
**Roll out the simplified screen**, ideally as a staged rollout (e.g. 50% then 100% of new sign-ups) while monitoring conversion and 30-day activation, with the old screen held back for 10% as a control for two to four weeks.

## Caveats
- **Data quality:** 31% of transactions (3,737; KES 5.0M) are dated before the user's signup date. They were excluded from all KPIs; the cause must be confirmed with engineering. Raw GMV would be ~46% higher than the KES 10.96M reported.
- **"Converted" is not defined** in the data, and we cannot tell whether converters go on to transact. Confirm it is a meaningful step (e.g. first transaction) before sizing value.
- **Group sizes are slightly uneven** (48/52, sample-ratio p ≈ 0.04); county and channel mix are balanced, but check the assignment logic.
- Single experiment, short window: the lift may fade (novelty effect) and the CI is wide (+1 to +6 pp). Retention beyond one to three months is not measured; Jan and Jun are partial months.
- GMV per user is not revenue or profit.
