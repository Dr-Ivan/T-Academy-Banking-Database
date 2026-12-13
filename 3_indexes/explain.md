# Блок 3: индексы и EXPLAIN

Ответьте своими словами на каждый вопрос.

Планы вставляйте блоками кода (```), можно сокращать до значимых строк.

**1. Для каждого из запросов i01, i02, i03: план до и после создания индекса (кусок вывода EXPLAIN ANALYZE), какой индекс вы создали и почему колонки в нём именно в таком порядке.**

### i01

До создания индекса

```text
Gather Merge  (cost=9674.37..9674.83 rows=4 width=41) (actual time=29.176..32.721 rows=18 loops=1)
  Buffers: shared hit=5041
  ->  Sort  (cost=8674.34..8674.35 rows=2 width=41) (actual time=16.881..16.882 rows=6 loops=3)
        Sort Key: created_at
        ->  Parallel Seq Scan on operation  (cost=0.00..8674.33 rows=2 width=41) (actual time=6.294..16.801 rows=6 loops=3)
Execution Time: 32.751 ms
```

После создания индекса

```text
Sort  (cost=28.06..28.07 rows=6 width=41) (actual time=0.074..0.076 rows=18 loops=1)
  Sort Key: created_at
  Buffers: shared hit=18 read=3
  ->  Bitmap Heap Scan on operation  (cost=4.50..27.98 rows=6 width=41) (actual time=0.044..0.065 rows=18 loops=1)
        Heap Blocks: exact=18
        ->  Bitmap Index Scan on operation_sender_created_at_idx  (cost=0.00..4.50 rows=6 width=0) (actual time=0.034..0.035 rows=18 loops=1)
Execution Time: 0.092 ms
```

В индексе `operation_sender_created_at_idx` первым ключом идёт `from_account_id`, потому что запрос ищет операции одного счёта по равенству. Второй ключ `created_at` ограничивает поиск диапазоном дат внутри этого счёта. Планировщик выбрал bitmap-сканирование и обратился к 18 блокам таблицы. Отдельная сортировка осталась, потому что bitmap-сканирование читает строки в порядке блоков. Общая стоимость плана снизилась с `9674.83` до `28.07`, а число обращений к общим буферам с `5041` до `21`.

### i02

До создания индекса

```text
Aggregate  (cost=9674.44..9674.45 rows=1 width=32) (actual time=21.990..24.009 rows=1 loops=1)
  Buffers: shared hit=4969
  ->  Gather  (cost=1000.00..9674.43 rows=1 width=7) (actual time=20.949..23.998 rows=2 loops=1)
        ->  Parallel Seq Scan on operation  (cost=0.00..8674.33 rows=1 width=7) (actual time=11.144..11.594 rows=1 loops=3)
Execution Time: 24.027 ms
```

После создания индекса

```text
Aggregate  (cost=4.45..4.46 rows=1 width=32) (actual time=0.051..0.052 rows=1 loops=1)
  Buffers: shared hit=4
  ->  Index Only Scan using operation_sender_created_at_idx on operation  (cost=0.42..4.45 rows=1 width=7) (actual time=0.043..0.044 rows=2 loops=1)
        Heap Fetches: 0
Execution Time: 0.072 ms
```

Тот же индекс подходит для равенства по `from_account_id` и диапазона по `created_at` за ноябрь. `amount` добавлен через `INCLUDE`, чтобы вычислить `SUM(amount)` по значениям из индекса. После `VACUUM ANALYZE` план показал `Index Only Scan` и `Heap Fetches: 0`. Две подходящие операции были прочитаны из индекса, общая стоимость снизилась с `9674.45` до `4.46`, обращения к буферам с `4969` до `4`.

### i03

До создания индекса

```text
Gather Merge  (cost=8658.45..8862.63 rows=1750 width=40) (actual time=29.923..32.837 rows=2119 loops=1)
  Buffers: shared hit=5041
  ->  Sort  (cost=7658.42..7660.61 rows=875 width=40) (actual time=17.294..17.353 rows=706 loops=3)
        Sort Key: created_at
        ->  Parallel Seq Scan on operation  (cost=0.00..7615.67 rows=875 width=40) (actual time=0.240..16.941 rows=706 loops=3)
              Filter: (status = 'pending'::text)
Execution Time: 32.947 ms
```

После создания индекса

```text
Index Only Scan using operation_pending_created_at_idx on operation  (cost=0.28..93.95 rows=1711 width=40) (actual time=0.096..0.590 rows=2119 loops=1)
  Heap Fetches: 0
  Buffers: shared hit=1 read=19
Execution Time: 0.702 ms
```

Частичный индекс `operation_pending_created_at_idx` содержит только операции со статусом `pending`. Ключ `created_at` выдаёт очередь в нужном порядке и устраняет отдельную сортировку. Остальные колонки результата находятся в `INCLUDE`. Все 2119 строк получены через `Index Only Scan`, общая стоимость снизилась с `8862.63` до `93.95`, обращения к буферам с `5041` до `20`.


**2. i04: нужен ли этому запросу индекс? Если да — какой, если нет — почему; подтвердите планом.**

До создания индекса

```text
Finalize GroupAggregate  (cost=10708.34..15209.63 rows=34480 width=44) (actual time=37.210..39.044 rows=30 loops=1)
  Buffers: shared hit=5043
...
                    ->  Parallel Seq Scan on operation  (cost=0.00..8710.44 rows=14443 width=11) (actual time=15.762..19.575 rows=13670 loops=3)
Execution Time: 39.082 ms
```

После создания индекса

```text
GroupAggregate  (cost=8555.91..9406.11 rows=33934 width=44) (actual time=18.338..27.111 rows=30 loops=1)
  Buffers: shared hit=497
...
        ->  Bitmap Heap Scan on operation  (cost=20.66..5987.04 rows=34119 width=11) (actual time=1.080..11.581 rows=41010 loops=1)
              Rows Removed by Index Recheck: 8947
              Heap Blocks: lossy=489
              ->  Bitmap Index Scan on operation_transfer_created_at_brin_idx  (cost=0.00..12.13 rows=52119 width=0) (actual time=0.039..0.039 rows=4890 loops=1)
Execution Time: 27.400 ms
```

Для `i04` оставил частичный BRIN `operation_transfer_created_at_brin_idx` по `created_at` с условием `kind = 'transfer'`. При загрузке журнал записан по времени операции. Поэтому сводки BRIN по диапазонам блоков позволяют пропустить большую часть таблицы при поиске переводов за ноябрь. План перепроверил 489 блоков, отобрал 41010 переводов и агрегировал их в 30 дней. Сортировка и агрегация остались, при этом обращения к буферам снизились с `5043` до `497`, а общая стоимость с `15209.63` до `9406.11`.


**3. Почему на большой рабочей базе индексы создают с CONCURRENTLY и чем лишний индекс вредит записи?**

Обычное создание индекса блокирует запись в таблицу на время построения. `CREATE INDEX CONCURRENTLY` позволяет параллельно выполнять `INSERT`, `UPDATE` и `DELETE`. За это приходится платить дополнительной работой: PostgreSQL дважды сканирует таблицу и ждет завершения транзакций, которые могут влиять на построение.

Готовые индексы нужно поддерживать при изменении данных. Вставки добавляют записи в применимые индексы, часть обновлений требует новых индексных записей, а устаревшие записи приходится удалять при очистке. Лишний индекс занимает место и увеличивает объем работы при записи.
