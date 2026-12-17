# Загрузка и кэширование наборов данных исследования

[English](https://crow16384.github.io/kstools/articles/ks-get-data-cache.md)
· **Русский**

При анализе безопасности исследования со множеством наборов данных может
понадобиться лишь `ADSL` и `ADAE`. Функция
[`ks_get_data()`](https://crow16384.github.io/kstools/reference/ks_get_data.md)
загружает нужные домены по имени. Если разные аналитические скрипты
читают одни файлы в рамках одной сессии R, включите кэширование в
памяти, чтобы повторно использовать результаты. Уже обработанные данные
можно сохранить как снимок во временный каталог сессии.

## Загрузка необходимых доменов

Примеры используют синтетические данные во временном каталоге.

\
[`library`](https://rdrr.io/r/base/library.html)`(`[`kstools`](https://crow16384.github.io/kstools/)`)`\
\
`study_dir`` ``<-`` `[`tempfile`](https://rdrr.io/r/base/tempfile.html)`(``"kstools-study-"``)`\
[`dir.create`](https://rdrr.io/r/base/files2.html)`(``study_dir``)`\
\
`adsl_source`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`\
`  USUBJID ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"STUDY-001"``, ``"STUDY-002"``, ``"STUDY-003"``)``,`\
`  TRT01A ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Study drug"``, ``"Placebo"``, ``"Study drug"``)``,`\
`  AGE ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``41L``, ``56L``, ``49L``)`\
`)`\
`adae_source`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`\
`  USUBJID ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"STUDY-001"``, ``"STUDY-003"``)``,`\
`  AEDECOD ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Headache"``, ``"Nausea"``)`\
`)`\
\
`adsl_file`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``study_dir``, ``"ADSL.rds"``)`\
[`saveRDS`](https://rdrr.io/r/base/readRDS.html)`(``adsl_source``, ``adsl_file``, compress ``=`` ``FALSE``)`\
[`saveRDS`](https://rdrr.io/r/base/readRDS.html)`(``adae_source``, `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``study_dir``, ``"adae.rds"``)``)`

\
`adsl`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``, path ``=`` ``study_dir``)`\
`adsl`\
`#> ``# A tibble: 3 × 3`\
`#>   USUBJID   TRT01A       AGE`\
`#>   ``<chr>``     ``<chr>``      ``<int>`\
`#> ``1`` STUDY-001 Study drug    41`\
`#> ``2`` STUDY-002 Placebo       56`\
`#> ``3`` STUDY-003 Study drug    49`\
\
`safety`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``ADSL``, ``"ADAE"``, path ``=`` ``study_dir``)`\
[`names`](https://rdrr.io/r/base/names.html)`(``safety``)`\
`#> [1] "adsl" "adae"`\
`safety``$``adae`\
`#> ``# A tibble: 2 × 2`\
`#>   USUBJID   AEDECOD `\
`#>   ``<chr>``     ``<chr>``   `\
`#> ``1`` STUDY-001 Headache`\
`#> ``2`` STUDY-003 Nausea`

Передавайте имена доменов без кавычек или в виде строк и без расширений.
Поиск файлов не учитывает регистр. При загрузке одного домена обычно
возвращается тиббл, а нескольких — список с именами доменов в нижнем
регистре. Если запросу соответствует несколько файлов выбранного
формата, по умолчанию функция сообщает о неоднозначности. Если каталог
содержит разные форматы, задайте `type` явно.

В режиме `type = "auto"` формат определяется по расширению файла первого
домена; остальные файлы в вызове должны иметь тот же формат.
Поддерживаются `"rds"`, `"xpt"`, `"xlsx"`, `"csv"` и `"csvks"`.
Выбирайте `"csvks"` явно для файлов KeyStat CSV с заданной длиной
символьных полей. Для XPT задайте `xpt_reader = "haven"` (по умолчанию)
или `xpt_reader = "internal"`. Внутреннее чтение файла с несколькими
членами возвращает для соответствующего домена именованный список
тибблов.

## Повторное использование файлов в разных анализах

Кэширование по умолчанию выключено. Включите его аргументом
`cache = TRUE`. Каждый файл кэшируется отдельно: данные из
многодоменного вызова можно повторно использовать в последующем запросе
одного домена.

\
`safety`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``, ``adae``, path ``=`` ``study_dir``, cache ``=`` ``TRUE``)`\
`demographics`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``ADSL``, path ``=`` ``study_dir``, cache ``=`` ``TRUE``)`\
[`identical`](https://rdrr.io/r/base/identical.html)`(``demographics``, ``safety``$``adsl``)`\
`#> [1] TRUE`

Это применение идеи виртуального прокси к чтению файлов. Набор читается
при первом запросе. При включённом кэшировании следующие вызовы могут
использовать уже разобранный результат. Каждый вызов возвращает готовые
запрошенные данные.

Для серии вызовов задайте каталог и включите кэширование в настройках
сессии:

\
[`options`](https://rdrr.io/r/base/options.html)`(``path.data ``=`` ``study_dir``, kstools.get_data.cache ``=`` ``TRUE``)`\
\
`ae`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adae``)`\
`ae`\
`#> ``# A tibble: 2 × 2`\
`#>   USUBJID   AEDECOD `\
`#>   ``<chr>``     ``<chr>``   `\
`#> ``1`` STUDY-001 Headache`\
`#> ``2`` STUDY-003 Nausea`

При каждом вызове имя файла определяется заново. Ключ кэша включает
абсолютный путь и способ чтения, поэтому `ADSL` и `adsl` используют одну
запись, если указывают на тот же файл. Срезы исследования из разных
каталогов кэшируются раздельно. Читатели XPT `haven` и `internal`, а
также режимы `csv` и `csvks` тоже имеют отдельные записи.

## Перечитывание после обновления поставки данных

Запись используется повторно, только если размер выбранного файла и
время его изменения совпадают с сохранёнными метаданными. Изменение
любого из них приводит к повторному чтению. Например, после добавления
участника в ADSL следующий вызов загрузит обновлённый файл.

\
`adsl_updated`` ``<-`` `[`rbind`](https://rdrr.io/r/base/cbind.html)`(`\
`  ``adsl_source``,`\
`  `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(``USUBJID ``=`` ``"STUDY-004"``, TRT01A ``=`` ``"Placebo"``, AGE ``=`` ``62L``)`\
`)`\
[`saveRDS`](https://rdrr.io/r/base/readRDS.html)`(``adsl_updated``, ``adsl_file``, compress ``=`` ``FALSE``)`\
\
[`nrow`](https://rdrr.io/r/base/nrow.html)`(`[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``)``)`\
`#> [1] 4`

Если при замене файла программа поставки сохранила время изменения и
размер, задайте `refresh = TRUE`, чтобы принудительно перечитать файл и
обновить запись. В кэш результат попадает только после успешного чтения
без предупреждений и при совпадении метаданных до и после чтения.

| Действие | Вызов |
|----|----|
| Повторно загрузить ADSL и обновить запись | `ks_get_data(adsl, cache = TRUE, refresh = TRUE)` |
| Прочитать файл без использования кэша | `ks_get_data(adsl, cache = FALSE)` |
| Очистить кэш наборов данных текущего процесса | [`ks_get_data_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_get_data.md) |

Очистка кэша только удаляет ссылки из кэша. Объекты, уже присвоенные в
скрипте (например, `safety$adsl`), сохраняют имеющиеся данные. Чтобы
использовать обновлённые данные, присвойте результат нового вызова.

## Ограничение памяти кэша файлов

Кэш локален для текущего процесса R; по умолчанию он занимает не более
**256 МиБ** (оценка размера объектов). Если новая запись превысит лимит,
сначала удаляются записи, к которым обращались давно. Набор данных,
превышающий лимит, возвращается вызывающему коду без сохранения в кэше.
Лимит относится только к кэшу: объекты в других частях скрипта также
занимают память.

\
[`options`](https://rdrr.io/r/base/options.html)`(``kstools.get_data.cache.max_bytes ``=`` ``128`` ``*`` ``1024``^``2``)`\
\
`# Освободить ссылки на закэшированные данные после завершения рабочего процесса.`\
[`ks_get_data_cache_clear`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``)`

## Сохранение обработанного объекта

Кэш чтения хранит импортированные данные в памяти. Снимок объекта,
напротив, записывает данные на диск и позволяет удалить переменную из
рабочего окружения.

\
`adsl_ready`` ``<-`` `[`subset`](https://rdrr.io/r/base/subset.html)`(`[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``, cache ``=`` ``FALSE``)``, ``AGE`` ``>=`` ``50``)`\
[`ks_cache_save`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)`(``adsl_ready``, ``"adsl-ready"``)`\
[`rm`](https://rdrr.io/r/base/rm.html)`(``adsl_ready``)`\
\
`# Список доступных снимков.`\
[`ks_cache_list`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)`(``)``$``key`\
`#> [1] "adsl-ready"`\
\
`adsl_ready`` ``<-`` `[`ks_cache_restore`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)`(``"adsl-ready"``)`\
`adsl_ready`\
`#> ``# A tibble: 2 × 3`\
`#>   USUBJID   TRT01A    AGE`\
`#>   ``<chr>``     ``<chr>``   ``<int>`\
`#> ``1`` STUDY-002 Placebo    56`\
`#> ``2`` STUDY-004 Placebo    62`\
[`ks_cache_remove`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)`(``"adsl-ready"``)`

Снимок не зависит от исходного файла и имени переменной. Восстановление
не удаляет снимок; удаление снимка не меняет объекты, уже
восстановленные в память. Чтобы заменить снимок, задайте
`overwrite = TRUE`. Вызов
[`ks_get_data_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_get_data.md)
очищает только кэш чтения файлов, а не снимки.

Снимки хранятся в незашифрованных файлах RDS во временном каталоге
сессии и недоступны после перезапуска R. Используйте этот кэш для
конфиденциальных данных только если временное хранилище соответствует
требованиям защиты.
