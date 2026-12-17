# Повторное использование результатов в сессии R

**Русский** ·
[English](https://crow16384.github.io/kstools/articles/session-cache.md)

Несколько аналитических скриптов могут использовать общий скрипт
инициализации без повторного расчёта. Поместите вычисления внутрь
[`ks_session_cache()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
и присвойте результат в скрипте. Если значение уже есть в кэше,
присваивание выполнится снова, а вычисления — нет.

## Как получить результат после удаления переменных

Ниже — минимальный `00-init.r` с синтетическими данными участников
исследования. Запустим его в отдельном окружении, чтобы имитировать
очистку рабочего пространства, не удаляя переменные из `.GlobalEnv`.

\
`init_file`` ``<-`` `[`tempfile`](https://rdrr.io/r/base/tempfile.html)`(``fileext ``=`` ``".r"``)`\
[`writeLines`](https://rdrr.io/r/base/writeLines.html)`(`[`c`](https://rdrr.io/r/base/c.html)`(`\
`  ``'adsl <- kstools::ks_session_cache("demo-study/cut-01/adsl", {'``,`\
`  ``'  message("Building ADSL")'``,`\
`  ``'  data.frame(USUBJID = c("DEMO-001", "DEMO-002"), AGE = c(42L, 56L))'``,`\
`  ``'})'`\
`)``, ``init_file``)`\
\
`analysis`` ``<-`` `[`new.env`](https://rdrr.io/r/base/environment.html)`(``parent ``=`` `[`baseenv`](https://rdrr.io/r/base/environment.html)`(``)``)`\
[`source`](https://rdrr.io/r/base/source.html)`(``init_file``, local ``=`` ``analysis``)``  ``# Выводит «Building ADSL»`\
`#> Building ADSL`\
`analysis``$``adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  42`\
`#> 2 DEMO-002  56`\
\
[`rm`](https://rdrr.io/r/base/rm.html)`(``list ``=`` `[`ls`](https://rdrr.io/r/base/ls.html)`(``analysis``, all.names ``=`` ``TRUE``)``, envir ``=`` ``analysis``)`\
[`source`](https://rdrr.io/r/base/source.html)`(``init_file``, local ``=`` ``analysis``)``  ``# Сообщения о расчёте нет`\
`analysis``$``adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  42`\
`#> 2 DEMO-002  56`

Кэш не подключает окружение через
[`attach()`](https://rdrr.io/r/base/attach.html) и не создаёт переменные
сам. Если инициализация даёт несколько связанных объектов, верните
именованный список и явно присвойте нужные компоненты там, где они
используются.

## Как обновить или удалить запись

Ключ обозначает результат, а не имя переменной. Если в одной сессии вы
работаете с несколькими исследованиями или срезами данных, включите их
идентификаторы в ключ. Кэш не отслеживает изменения кода или входных
данных.

\
`key`` ``<-`` ``"demo-study/cut-01/adsl"`\
\
`# Обновляем результат: предположим, что в этом срезе исправили исходные данные.`\
`adsl`` ``<-`` `[`ks_session_cache`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)`(``key``, ``{`\
`  `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(``USUBJID ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"DEMO-001"``, ``"DEMO-002"``)``, AGE ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``43L``, ``56L``)``)`\
`}``, refresh ``=`` ``TRUE``)`\
`adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  43`\
`#> 2 DEMO-002  56`\
\
[`ks_session_cache_clear`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)`(``key``)``  ``# Следующий source() пересчитает результат`

Удаление записи не меняет уже присвоенные объекты. Вызов
[`ks_session_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
без ключа удаляет все записи этого кэша. Если первый расчёт завершится
ошибкой, его можно повторить; если не удастся обновление, в кэше
останется прежнее значение. Побочные эффекты, например установка опций,
не повторяются при чтении из кэша и не отменяются при ошибке.

## Какой кэш выбрать

- [`ks_session_cache()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
  — для **результатов вычислений**, которые нужно держать в памяти в
  одной сессии. Записи не вытесняются автоматически и не разделяются
  между параллельными процессами R.
- `ks_get_data(cache = TRUE)` — для **повторного чтения наборов
  данных**. Этот кэш учитывает изменения входных файлов и имеет
  ограничение по памяти.
- [`ks_cache_save()`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)
  и
  [`ks_cache_restore()`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)
  — для явного **снимка на диске**, если не нужно удерживать копию
  объекта в памяти. Снимок хранится в виде незашифрованного RDS-файла во
  временном каталоге сессии.
