-- p02. Процедура accrue_interest(p_date DATE)
--
-- Начисление дневных процентов за дату p_date по всем активным вкладам
-- (kind = 'deposit', status = 'active').
--
-- Требования:
--   - сумма начисления: ROUND(balance * rate / 100 / 365, 2); если она 0 —
--     вклад пропускается;
--   - начисление увеличивает остаток вклада и добавляет в operation строку
--     kind = 'interest', status = 'done', to_account_id = вклад, interest_date = p_date;
--   - всё или ничего: при любой ошибке не меняется ни один счёт;
--   - повторный вызов на ту же дату ничего не начисляет и не падает с ошибкой;
--   - перед изменением вклады блокируются SELECT … ORDER BY id FOR UPDATE
--     (тот же порядок по id, что в transfer): процедура работает параллельно
--     с переводами без потери обновлений и без взаимных блокировок;
--   - без COMMIT и ROLLBACK внутри: транзакцией управляет вызывающий.
--
-- Пример вызова: CALL accrue_interest(DATE '2026-11-30')
--

CREATE OR REPLACE PROCEDURE public.accrue_interest(p_date DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_deposit_ids INT[];
BEGIN
    SELECT ARRAY(
        SELECT a.id
        FROM public.account AS a
        WHERE a.kind = 'deposit'
          AND a.status = 'active'
        ORDER BY a.id
        FOR UPDATE
    )
    INTO v_deposit_ids;

    WITH interest_amounts AS (
        SELECT
            a.id AS account_id,
            ROUND(a.balance * a.rate / 100 / 365, 2) AS amount
        FROM public.account AS a
        WHERE a.id = ANY(v_deposit_ids)
    ),
    posted_interest AS (
        INSERT INTO public.operation (kind, to_account_id, amount, status, interest_date)
        SELECT 'interest', account_id, amount, 'done', p_date
        FROM interest_amounts
        WHERE amount > 0
        ON CONFLICT (to_account_id, interest_date) WHERE kind = 'interest'
        DO NOTHING
        RETURNING to_account_id, amount
    )
    UPDATE public.account AS a
    SET balance = a.balance + p.amount
    FROM posted_interest AS p
    WHERE a.id = p.to_account_id;
END;
$$;
