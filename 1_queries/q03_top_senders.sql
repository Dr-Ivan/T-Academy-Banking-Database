-- q03. Топ-3 отправителя переводов в каждом отделении
--
-- Для каждого отделения — клиенты, занявшие первые три места по сумме
-- исходящих переводов за 2026 год (kind = 'transfer', status = 'done',
-- created_at в 2026 году; отделение — отделение клиента-отправителя).
-- total_sent — эта сумма, rank — место в отделении. Клиенты с одинаковой
-- суммой делят место, следующее место идёт сразу за ним (1, 2, 2, 3), поэтому
-- в отделении может быть больше трёх строк.
--
-- Колонки (строго в этом порядке): branch_code, client_id, total_sent, rank
-- Сортировка: branch_code, rank, client_id
--
-- Один оператор SELECT (или WITH … SELECT), без точки с запятой внутри.
-- Колонки — ровно с этими именами и в этом порядке, сортировка — как указано.
-- «Сегодня» — 2026-12-01. CURRENT_DATE, NOW() и CURRENT_TIMESTAMP запрещены:
-- даты пишите явно.
--

WITH sender_totals AS (
    SELECT
        a.client_id,
        SUM(o.amount) AS total_sent
    FROM public.operation AS o
    JOIN public.account AS a ON a.id = o.from_account_id
    WHERE o.kind = 'transfer'
      AND o.status = 'done'
      AND o.created_at >= TIMESTAMP '2026-01-01 00:00:00'
      AND o.created_at <  TIMESTAMP '2027-01-01 00:00:00'
    GROUP BY a.client_id
),
ranked_senders AS (
    SELECT
        c.branch_id,
        s.client_id,
        s.total_sent,
        DENSE_RANK() OVER (
            PARTITION BY c.branch_id
            ORDER BY s.total_sent DESC
        ) AS rank
    FROM sender_totals AS s
    JOIN public.client AS c ON c.id = s.client_id
)
SELECT
    b.code AS branch_code,
    r.client_id,
    r.total_sent,
    r.rank
FROM ranked_senders AS r
JOIN public.branch AS b ON b.id = r.branch_id
WHERE r.rank <= 3
ORDER BY branch_code, rank, client_id;
