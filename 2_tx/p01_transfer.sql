-- p01. Процедура transfer(p_from_number TEXT, p_to_number TEXT, p_amount NUMERIC)
--
-- Перевод суммы p_amount со счёта с номером p_from_number на счёт с номером p_to_number.
--
-- Ошибки — RAISE EXCEPTION … USING ERRCODE = '<код>':
--   BA001 — сумма <= 0 или перевод на тот же счёт;
--   BA002 — счёт не найден или закрыт;
--   BA003 — недостаточно средств.
--
-- Требования:
--   - обе строки account блокируются SELECT … FOR UPDATE в порядке возрастания id
--     (сначала счёт с меньшим id, потом с большим — независимо от того, откуда
--     и куда перевод);
--   - статус и остаток проверяются уже после блокировки;
--   - успешный перевод уменьшает остаток отправителя, увеличивает остаток
--     получателя и добавляет в operation строку kind = 'transfer', status = 'done'
--     (created_at не передавайте — его ставит DEFAULT);
--   - при любой ошибке ничего не меняется;
--   - без COMMIT и ROLLBACK внутри: транзакцией управляет вызывающий.
--
-- Пример вызова: CALL transfer('40817810000000000001', '40817810000000000002', 100.00)
--

CREATE OR REPLACE PROCEDURE public.transfer(
    p_from_number TEXT,
    p_to_number TEXT,
    p_amount NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_from_id INT;
    v_to_id INT;
    v_sender public.account%ROWTYPE;
    v_recipient public.account%ROWTYPE;
    v_locked_account public.account%ROWTYPE;
BEGIN
    IF p_amount IS NULL
       OR p_amount <= 0
       OR p_amount IN ('NaN'::NUMERIC, 'Infinity'::NUMERIC)
       OR p_amount <> ROUND(p_amount, 2) THEN
        RAISE EXCEPTION 'Недопустимая сумма перевода %', p_amount
            USING ERRCODE = 'BA001';
    END IF;

    IF p_from_number = p_to_number THEN
        RAISE EXCEPTION 'Счёт отправителя и счёт получателя совпадают'
            USING ERRCODE = 'BA001';
    END IF;

    SELECT a.id INTO v_from_id
    FROM public.account AS a
    WHERE a.number = p_from_number::CHAR(20)
      AND CHAR_LENGTH(p_from_number) = 20;

    SELECT a.id INTO v_to_id
    FROM public.account AS a
    WHERE a.number = p_to_number::CHAR(20)
      AND CHAR_LENGTH(p_to_number) = 20;

    IF v_from_id IS NULL OR v_to_id IS NULL THEN
        RAISE EXCEPTION 'Счёт отправителя или получателя не найден'
            USING ERRCODE = 'BA002';
    END IF;

    FOR v_locked_account IN
        SELECT a.*
        FROM public.account AS a
        WHERE a.id IN (v_from_id, v_to_id)
        ORDER BY a.id
        FOR UPDATE
    LOOP
        IF v_locked_account.id = v_from_id THEN
            v_sender := v_locked_account;
        ELSE
            v_recipient := v_locked_account;
        END IF;
    END LOOP;

    IF v_sender.status IS DISTINCT FROM 'active'
       OR v_recipient.status IS DISTINCT FROM 'active'
       OR v_sender.number IS DISTINCT FROM p_from_number::CHAR(20)
       OR v_recipient.number IS DISTINCT FROM p_to_number::CHAR(20) THEN
        RAISE EXCEPTION 'Счёт отправителя или получателя не найден либо закрыт'
            USING ERRCODE = 'BA002';
    END IF;

    IF v_sender.balance < p_amount THEN
        RAISE EXCEPTION 'Недостаточно средств на счёте отправителя'
            USING ERRCODE = 'BA003';
    END IF;

    UPDATE public.account
    SET balance = balance - p_amount
    WHERE id = v_from_id;

    UPDATE public.account
    SET balance = balance + p_amount
    WHERE id = v_to_id;

    INSERT INTO public.operation (kind, from_account_id, to_account_id, amount, status)
    VALUES ('transfer', v_from_id, v_to_id, p_amount, 'done');
END;
$$;
