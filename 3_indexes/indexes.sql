-- Блок 3. Индексы
--
-- Индексы для медленных запросов i01–i04 из 3_indexes/slow_queries.sql.
--
-- Правила:
--   - только операторы CREATE INDEX (можно UNIQUE, CONCURRENTLY, INCLUDE, WHERE),
--     не больше 4 штук; DROP, ALTER, SET и другие операторы запрещены;
--   - каждый оператор выполняется отдельно, на базе со схемой и данными 0_db;
--   - создавайте только те индексы, которые нужны: лишний индекс замедляет запись;
--   - CURRENT_DATE, NOW() и CURRENT_TIMESTAMP запрещены.
--
-- Планы до и после и объяснение — в 3_indexes/explain.md.
--

CREATE INDEX operation_sender_created_at_idx
    ON public.operation (from_account_id, created_at)
    INCLUDE (amount);

CREATE INDEX operation_pending_created_at_idx
    ON public.operation (created_at)
    INCLUDE (id, kind, from_account_id, to_account_id, amount)
    WHERE status = 'pending';

CREATE INDEX operation_transfer_created_at_brin_idx
    ON public.operation USING BRIN (created_at)
    WHERE kind = 'transfer';
