-- q02. Отделения со средним переводом выше среднего по банку
--
-- Отделения, в которых средняя сумма перевода выше средней суммы перевода по
-- всему банку. Отделение перевода — отделение клиента-отправителя (владельца
-- счёта from_account_id). Учитываются только переводы (kind = 'transfer') со
-- статусом done за весь период данных. avg_transfer — средняя сумма перевода
-- отделения, округлённая до 2 знаков; turnover_share — доля отделения в общей
-- сумме таких переводов банка в процентах (0–100), округлённая до 2 знаков.
--
-- Колонки (строго в этом порядке): branch_code, avg_transfer, turnover_share
-- Сортировка: avg_transfer по убыванию, branch_code
--
-- Один оператор SELECT (или WITH … SELECT), без точки с запятой внутри.
-- Колонки — ровно с этими именами и в этом порядке, сортировка — как указано.
-- «Сегодня» — 2026-12-01. CURRENT_DATE, NOW() и CURRENT_TIMESTAMP запрещены:
-- даты пишите явно.
--

WITH branch_transfers AS (
    SELECT
        c.branch_id,
        SUM(o.amount) AS turnover,
        COUNT(*) AS transfer_count
    FROM public.operation AS o
    JOIN public.account AS a ON a.id = o.from_account_id
    JOIN public.client AS c ON c.id = a.client_id
    WHERE o.kind = 'transfer'
      AND o.status = 'done'
    GROUP BY c.branch_id
),
transfer_totals AS (
    SELECT
        branch_id,
        turnover,
        transfer_count,
        SUM(turnover) OVER () AS bank_turnover,
        SUM(transfer_count) OVER () AS bank_transfer_count
    FROM branch_transfers
)
SELECT
    b.code AS branch_code,
    ROUND(t.turnover / t.transfer_count, 2) AS avg_transfer,
    ROUND(100 * t.turnover / t.bank_turnover, 2) AS turnover_share
FROM transfer_totals AS t
JOIN public.branch AS b ON b.id = t.branch_id
WHERE t.turnover * t.bank_transfer_count > t.bank_turnover * t.transfer_count
ORDER BY avg_transfer DESC, branch_code;
