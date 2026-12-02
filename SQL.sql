-- Task 1  
-- Вывести список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, 
-- средний чек за период с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период; информацию в разрезе месяцев

WITH checks AS (
    SELECT ID_client
         , Id_check
         , date_new
         , SUM(Sum_payment) AS check_sum
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new < '2016-06-01'
    GROUP BY ID_client
           , Id_check
           , date_new
),

monthly AS (
    SELECT ID_client
         , DATE_FORMAT(date_new, '%Y-%m') AS month
         , AVG(check_sum) AS AOV
         , SUM(check_sum) AS avg_monthly_spend
         , COUNT(*) AS total_transactions
    FROM checks
    GROUP BY ID_client
           , DATE_FORMAT(date_new, '%Y-%m')
),

active_customers AS (
    SELECT ID_client
    FROM monthly
    GROUP BY ID_client
    HAVING COUNT(*) = 12
)

SELECT m.ID_client
     , m.month
     , ROUND(m.AOV, 2) AS AOV
     , ROUND(m.avg_monthly_spend, 2) AS avg_monthly_spend
     , m.total_transactions
FROM monthly AS m
JOIN active_customers AS a
  ON m.ID_client = a.ID_client
ORDER BY m.ID_client
       , m.month;


-- -------------------------------------------------------------------------------------
-- Task 2 
-- средняя сумма чека в месяц;
-- среднее количество операций в месяц;
-- среднее количество клиентов, которые совершали операции;
-- долю от общего количества операций за год и долю в месяц от общей суммы операций;
-- вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

WITH checks AS (
    SELECT t.ID_client
         , t.Id_check
         , t.date_new
         , SUM(t.Sum_payment) AS check_sum
    FROM transactions AS t
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new < '2016-06-01'
    GROUP BY t.ID_client
           , t.Id_check
           , t.date_new
),

monthly AS (
    SELECT DATE_FORMAT(date_new, '%Y-%m') AS month
         , COUNT(*) AS total_transactions
         , SUM(check_sum) AS total_sum
         , AVG(check_sum) AS avg_check
         , COUNT(DISTINCT ID_client) AS active_customers
    FROM checks
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
),

gender_monthly AS (
    SELECT DATE_FORMAT(ch.date_new, '%Y-%m') AS month
         , COALESCE(c.Gender, 'NA') AS gender
         , COUNT(DISTINCT ch.ID_client) AS customers
         , SUM(ch.check_sum) AS total_sum
    FROM checks AS ch
    LEFT JOIN customers AS c
      ON ch.ID_client = c.Id_client
    GROUP BY DATE_FORMAT(ch.date_new, '%Y-%m')
           , COALESCE(c.Gender, 'NA')
),

gender_shares AS (
    SELECT month
         , SUM(CASE WHEN gender = 'M' THEN customers ELSE 0 END) AS male_customers
         , SUM(CASE WHEN gender = 'F' THEN customers ELSE 0 END) AS female_customers
         , SUM(CASE WHEN gender = 'NA' THEN customers ELSE 0 END) AS na_customers
         , SUM(CASE WHEN gender = 'M' THEN total_sum ELSE 0 END) AS male_sum
         , SUM(CASE WHEN gender = 'F' THEN total_sum ELSE 0 END) AS female_sum
         , SUM(CASE WHEN gender = 'NA' THEN total_sum ELSE 0 END) AS na_sum
    FROM gender_monthly
    GROUP BY month
)

SELECT m.month
     , ROUND(m.avg_check, 2) AS avg_check
     , ROUND(AVG(m.total_transactions) OVER (), 2) AS avg_transactions_per_month
     , ROUND(AVG(m.active_customers) OVER (), 2) AS avg_active_customers_per_month
     , ROUND(m.total_transactions / SUM(m.total_transactions) OVER () * 100, 2) AS transactions_share
     , ROUND(m.total_sum / SUM(m.total_sum) OVER () * 100, 2) AS monthly_sum_share
     , ROUND(g.male_customers / m.active_customers * 100, 2) AS male_customers_share
     , ROUND(g.female_customers / m.active_customers * 100, 2) AS female_customers_share
     , ROUND(g.na_customers / m.active_customers * 100, 2) AS na_customers_share
     , ROUND(g.male_sum / m.total_sum * 100, 2) AS male_spending_share
     , ROUND(g.female_sum / m.total_sum * 100, 2) AS female_spending_share
     , ROUND(g.na_sum / m.total_sum * 100, 2) AS na_spending_share
FROM monthly AS m
LEFT JOIN gender_shares AS g
  ON m.month = g.month
ORDER BY m.month;


-- -------------------------------------------------------------------------------------
-- Task 3
-- Возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, 
-- с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.

WITH checks AS (
    SELECT t.ID_client
         , t.Id_check
         , t.date_new
         , SUM(t.Sum_payment) AS check_sum
    FROM transactions AS t
    WHERE t.date_new >= '2015-06-01'
		AND t.date_new < '2016-06-01'
    GROUP BY t.ID_client
           , t.Id_check
           , t.date_new
),

customer_age AS (
    SELECT c.Id_client
         , CASE
               WHEN c.Age IS NULL THEN 'NA'
               ELSE CONCAT(
                   FLOOR(c.Age / 10) * 10
                   , '-'
                   , FLOOR(c.Age / 10) * 10 + 9
               )
           END AS age_group
         , CASE
               WHEN c.Age IS NULL THEN 999
               ELSE FLOOR(c.Age / 10) * 10
           END AS age_sort
    FROM customers AS c
),

transactions_age AS (
    SELECT ch.ID_client
         , ch.date_new
         , ch.check_sum
         , COALESCE(ca.age_group, 'NA') AS age_group
         , COALESCE(ca.age_sort, 999) AS age_sort
    FROM checks AS ch
    LEFT JOIN customer_age AS ca
      ON ch.ID_client = ca.Id_client
),

yearly AS (
    SELECT age_group
         , age_sort
         , SUM(check_sum) AS year_sum
         , COUNT(*) AS year_transactions
    FROM transactions_age
    GROUP BY age_group
           , age_sort
),

quarterly AS (
    SELECT age_group
         , age_sort
         , FLOOR(DATEDIFF(date_new, '2015-06-01') / 3) AS quarter_num
         , SUM(check_sum) AS quarter_sum
         , COUNT(*) AS quarter_transactions
    FROM transactions_age
    GROUP BY age_group
           , age_sort
           , FLOOR(DATEDIFF(date_new, '2015-06-01') / 3)
),

quarterly_avg AS (
    SELECT age_group
         , age_sort
         , AVG(quarter_sum) AS avg_quarter_sum
         , AVG(quarter_transactions) AS avg_quarter_transactions
    FROM quarterly
    GROUP BY age_group
           , age_sort
),

yearly_totals AS (
    SELECT SUM(year_sum) AS total_year_sum
         , SUM(year_transactions) AS total_year_transactions
    FROM yearly
)

SELECT y.age_group
     , y.year_sum
     , y.year_transactions
     , ROUND(q.avg_quarter_sum, 2) AS avg_quarter_sum
     , ROUND(q.avg_quarter_transactions, 2) AS avg_quarter_transactions
     , ROUND(y.year_sum / yt.total_year_sum * 100, 2) AS year_spending_share
     , ROUND(y.year_transactions / yt.total_year_transactions * 100, 2) AS year_transactions_share
FROM yearly AS y
LEFT JOIN quarterly_avg AS q
	ON y.age_group = q.age_group
CROSS JOIN yearly_totals AS yt
ORDER BY y.age_sort;