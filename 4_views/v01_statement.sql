-- v01. Выписка по счетам: account_statement
--
-- Создайте обычное представление account_statement — выписку по счетам. В
-- выписку входят только проведённые (done) операции; по каждой операции строка
-- выписки есть у каждого затронутого счёта (у перевода — две: у отправителя и
-- у получателя). Столбцы, в таком порядке:
--
-- account_number — номер счёта; created_at — время операции; kind — тип
-- операции; signed_amount — сумма со знаком (входящая «+», исходящая «−»);
-- balance_after — остаток по счёту после этой операции (нарастающий итог по
-- signed_amount в порядке операций; порядок строго определён: по created_at, а
-- при равном времени — по id операции).
--
-- Представление должно быть обычным (CREATE VIEW).
-- Колонки (строго в этом порядке): account_number, created_at, kind,
-- signed_amount, balance_after
-- Файл может содержать несколько операторов (например, DROP … IF EXISTS перед
-- CREATE); важно, чтобы после него представление существовало.
-- CURRENT_DATE, NOW() и CURRENT_TIMESTAMP запрещены.
--

CREATE VIEW public.account_statement AS
WITH movements AS (
    SELECT
        o.to_account_id AS account_id,
        o.id AS operation_id,
        o.created_at,
        o.kind,
        o.amount AS signed_amount
    FROM public.operation AS o
    WHERE o.status = 'done'
      AND o.to_account_id IS NOT NULL

    UNION ALL

    SELECT
        o.from_account_id AS account_id,
        o.id AS operation_id,
        o.created_at,
        o.kind,
        -o.amount AS signed_amount
    FROM public.operation AS o
    WHERE o.status = 'done'
      AND o.from_account_id IS NOT NULL
)
SELECT
    a.number AS account_number,
    m.created_at,
    m.kind,
    m.signed_amount,
    SUM(m.signed_amount) OVER (
        PARTITION BY a.number
        ORDER BY m.created_at, m.operation_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS balance_after
FROM movements AS m
JOIN public.account AS a ON a.id = m.account_id;
