# PesaPap Growth Analytics

SQL, KPIs and an A/B test for **PesaPap**, a Kenyan digital-payments start-up. The Head of Growth needs a KPI scorecard, SQL answers to specific questions and a recommendation on rolling out a simplified onboarding screen.

**Headline recommendation:** roll out the simplified sign-up screen (staged, with a small holdout). Group B converted at 13.8% vs 10.5% (+3.3 pp, +32% relative, chi-square p = 0.005, 95% CI +1.0 to +5.7 pp). See `reports/growth_memo.md`.

**Key data finding:** 31% of transactions (3,737 of 12,000; KES 5.0M) occur before the user's signup date. They are excluded from all KPIs via the `valid_txns` view.

## Tables (SQLite `pesapap.db`)
| Table | Columns | Primary key | Foreign key |
|---|---|---|---|
| `users` | user_id, signup_date, county, acquisition_channel | `user_id` | none |
| `transactions` | txn_id, user_id, txn_date, product, amount (KES) | `txn_id` | `user_id` → `users.user_id` |
| `experiment` | user_id, group (A/B), converted (0/1) | `user_id` | `user_id` → `users.user_id` |

View `valid_txns` = transactions joined to users with `txn_date >= signup_date`.

## Repository
- `generate_data.py`: dataset generator (seed 77), unchanged
- `sql/queries.sql`: validation query plus questions a–h (plus an experiment summary), each preceded by its business question; g and h use a CTE, CASE WHEN and LAG
- `pesapap_analysis.ipynb`: builds `pesapap.db`, runs every query with `pd.read_sql`, KPI scorecard and dictionary, RFM, cohorts, experiment analysis
- `reports/growth_memo.md`: one-page memo

## How to run
```bash
pip install -r requirements.txt jupyter
python generate_data.py          # creates users.csv, transactions.csv, experiment.csv
jupyter notebook pesapap_analysis.ipynb   # Kernel > Restart & Run All
```
CSVs and `pesapap.db` are git-ignored and recreated on run.
