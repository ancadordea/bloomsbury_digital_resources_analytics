-- DDL: Create tables

CREATE TABLE accounts (
  account_id TEXT PRIMARY KEY,
  account_name TEXT,
  account_type TEXT,
  region TEXT,
  country TEXT,
  subject_focus_code TEXT,
  existing_customer BOOLEAN,
  renewal_due_date DATE,
  sf_account_owner TEXT
);


CREATE TABLE products (
  product_id TEXT PRIMARY KEY,
  product_name TEXT,
  platform TEXT,
  subject_code TEXT,
  list_price_gbp NUMERIC
);


CREATE TABLE subscriptions (
  subscription_id TEXT PRIMARY KEY,
  account_id TEXT,
  product_id TEXT,
  start_date DATE,
  end_date DATE,
  status TEXT,
  new_vs_renewal TEXT,
  amount_gbp NUMERIC,
  currency TEXT
);


CREATE TABLE opportunities (
  opportunity_id TEXT PRIMARY KEY,
  account_id TEXT,
  product_id TEXT,
  created_date DATE,
  close_date DATE,
  stage TEXT,
  forecast_category TEXT,
  amount_gbp NUMERIC,
  is_new_business BOOLEAN,
  owner TEXT
);


CREATE TABLE usage (
  usage_id TEXT PRIMARY KEY,
  account_id TEXT,
  product_id TEXT,
  year_month TEXT, -- YYYY-MM
  searches INTEGER,
  item_requests INTEGER,
  investigations INTEGER
);


CREATE TABLE google_analytics (
  date DATE,
  page TEXT,
  sessions INTEGER,
  users INTEGER,
  region TEXT,
  source_medium TEXT
);


CREATE TABLE campaigns (
  campaign_id TEXT PRIMARY KEY,
  name TEXT,
  start_date DATE,
  end_date DATE,
  target_product_id TEXT,
  target_region TEXT,
  spend_gbp NUMERIC,
  channel TEXT
);


CREATE TABLE trials (
  trial_id TEXT PRIMARY KEY,
  account_id TEXT,
  product_id TEXT,
  start_date DATE,
  end_date DATE,
  converted_to_sale BOOLEAN,
  linked_opportunity_id TEXT
);


CREATE TABLE subject_codes (
  subject_code TEXT PRIMARY KEY,
  description TEXT
);

-- KPIs: Sales by product and quarter

-- Total sales by product and quarter (based on subscriptions 'amount_gbp')
WITH subs_q AS (
  SELECT
    s.product_id,
    strftime('%Y-Q%q', s.start_date) AS yr_qtr,
    SUM(s.amount_gbp) AS total_sales_gbp
  FROM subscriptions s
  WHERE s.status = 'Active'
  GROUP BY 1,2
)
SELECT p.product_name, yr_qtr, total_sales_gbp
FROM subs_q q
JOIN products p ON p.product_id = q.product_id
ORDER BY p.product_name, yr_qtr;

-- KPI: Growth of global customer base by type and region

SELECT a.region, a.account_type,
       COUNT(DISTINCT a.account_id) AS active_customers
FROM accounts a
JOIN subscriptions s ON s.account_id = a.account_id AND s.status='Active'
GROUP BY a.region, a.account_type
ORDER BY a.region, a.account_type;

-- KPI: Renewal vs New split

SELECT new_vs_renewal, COUNT(*) AS subs, SUM(amount_gbp) AS revenue_gbp
FROM subscriptions
GROUP BY new_vs_renewal;

-- KPI: Forecast variance (actual vs. opportunities Closed Won)

WITH actual AS (
  SELECT product_id, SUM(amount_gbp) AS actual_revenue
  FROM subscriptions
  WHERE status='Active'
  GROUP BY product_id
),
won AS (
  SELECT product_id, SUM(amount_gbp) AS won_revenue
  FROM opportunities
  WHERE stage='Closed Won'
  GROUP BY product_id
)
SELECT p.product_name, a.actual_revenue, w.won_revenue,
       (a.actual_revenue - COALESCE(w.won_revenue,0)) AS variance_gbp
FROM products p
LEFT JOIN actual a ON a.product_id = p.product_id
LEFT JOIN won w ON w.product_id = p.product_id
ORDER BY p.product_name;

-- KPI: Usage at-risk accounts (>=30% decline QoQ or below threshold)

WITH monthly AS (
  SELECT account_id, product_id, year_month,
         SUM(item_requests) AS item_requests
  FROM usage
  GROUP BY 1,2,3
),
with_lag AS (
  SELECT m.*,
         LAG(item_requests) OVER (PARTITION BY account_id, product_id ORDER BY year_month) AS prev_requests
  FROM monthly m
),
qoq AS (
  SELECT account_id, product_id, year_month, item_requests, prev_requests,
         CASE WHEN prev_requests IS NULL THEN NULL
              ELSE (item_requests - prev_requests) * 1.0 / NULLIF(prev_requests,0) END AS qoq_change
  FROM with_lag
)
SELECT a.account_name, p.product_name, q.year_month, q.item_requests, q.prev_requests, q.qoq_change
FROM qoq q
JOIN accounts a ON a.account_id = q.account_id
JOIN products p ON p.product_id = q.product_id
WHERE (qoq_change <= -0.30 OR item_requests < 50)
ORDER BY q.year_month DESC, a.account_name;

-- KPI: Gap analysis: targets with subject fit + engagement but no active subscription

WITH engaged AS (
  SELECT region, COUNT(*) AS engaged_days
  FROM google_analytics
  WHERE page LIKE '/product/%'
  GROUP BY region
),
has_sub AS (
  SELECT DISTINCT a.account_id
  FROM accounts a
  JOIN subscriptions s ON s.account_id = a.account_id AND s.status='Active'
),
targets AS (
  SELECT a.account_id, a.account_name, a.region, a.subject_focus_code
  FROM accounts a
  WHERE a.account_id NOT IN (SELECT account_id FROM has_sub)
)
SELECT t.account_name, t.region, t.subject_focus_code, COALESCE(e.engaged_days,0) AS regional_engagement_days
FROM targets t
LEFT JOIN engaged e ON e.region = t.region
ORDER BY regional_engagement_days DESC;

-- Campaign performance: trials, conversions, and ROI

WITH trial_counts AS (
  SELECT t.product_id, COUNT(*) AS trials, SUM(CASE WHEN converted_to_sale THEN 1 ELSE 0 END) AS conversions
  FROM trials t
  GROUP BY t.product_id
),
campaign_spend AS (
  SELECT target_product_id AS product_id, SUM(spend_gbp) AS spend
  FROM campaigns
  GROUP BY 1
)
SELECT p.product_name, COALESCE(tc.trials,0) AS trials, COALESCE(tc.conversions,0) AS conversions,
       ROUND(CASE WHEN COALESCE(tc.trials,0)=0 THEN 0 ELSE (1.0*tc.conversions)/NULLIF(tc.trials,0) END, 3) AS trial_conversion_rate,
       cs.spend AS campaign_spend_gbp
FROM products p
LEFT JOIN trial_counts tc ON tc.product_id = p.product_id
LEFT JOIN campaign_spend cs ON cs.product_id = p.product_id
ORDER BY p.product_name;

-- Data integrity checks for Salesforce clean-up

-- 1) Opportunities missing new/renewal annotation
SELECT opportunity_id, account_id, product_id, stage, is_new_business
FROM opportunities
WHERE is_new_business IS NULL;

-- 2) Stages that are inconsistent with presence/absence of close_date (example rule)
SELECT opportunity_id, stage, close_date
FROM opportunities
WHERE (stage IN ('Closed Won','Closed Lost') AND close_date IS NULL);

-- 3) Subject code mismatches between account focus and product (for review)
SELECT a.account_name, a.subject_focus_code, p.product_name, p.subject_code
FROM subscriptions s
JOIN accounts a ON a.account_id = s.account_id
JOIN products p ON p.product_id = s.product_id
WHERE a.subject_focus_code <> p.subject_code;
