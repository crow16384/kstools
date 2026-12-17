# Loading and Caching Study Datasets

**English** ·
[Русский](https://crow16384.github.io/kstools/articles/ks-get-data-cache-ru.md)

In a clinical study with dozens of datasets, a safety analysis may need
just `ADSL` and `ADAE`. Use
[`ks_get_data()`](https://crow16384.github.io/kstools/reference/ks_get_data.md)
to load those domains by name. When several analyses read the same files
in one R session, enable the in-memory cache to reuse the results. To
set aside data you have already processed, save an object snapshot to
the session’s temporary directory instead.

## Load the domains you need

These examples use synthetic data saved to a temporary directory.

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

Pass domain names as bare names or strings, without file extensions.
File lookup ignores case. A single domain normally returns a tibble,
while multiple domains return a list keyed by lower-case domain names.
If several files match the requested domain and format selection, the
default is to report the ambiguity. Set `type` explicitly when a
directory contains multiple formats.

`type = "auto"` uses the extension of the file selected for the first
domain. The remaining domains in that call must use the same format.
Supported types are `"rds"`, `"xpt"`, `"xlsx"`, `"csv"`, and `"csvks"`.
Choose `"csvks"` explicitly for KeyStat CSV metadata with declared
character lengths. For XPT, use `xpt_reader = "haven"` (the default) or
`xpt_reader = "internal"`. A multi-member file read with the internal
reader returns a named list of tibbles for that domain.

## Reuse files across analyses

Caching is off by default. Enable it for a call with `cache = TRUE`.
Each requested file is cached separately, so a dataset from a
multi-domain call can also be reused in a later single-domain call.

\
`safety`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``, ``adae``, path ``=`` ``study_dir``, cache ``=`` ``TRUE``)`\
`demographics`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``ADSL``, path ``=`` ``study_dir``, cache ``=`` ``TRUE``)`\
[`identical`](https://rdrr.io/r/base/identical.html)`(``demographics``, ``safety``$``adsl``)`\
`#> [1] TRUE`

This is the Virtual Proxy idea applied to file loading. A dataset is
read when a call requests it. With caching enabled, later calls can
reuse the parsed result. Each call returns the requested data ready to
use.

For a workflow with several calls, set the path and enable caching as
session defaults.

\
[`options`](https://rdrr.io/r/base/options.html)`(`\
`  path.data ``=`` ``study_dir``,`\
`  kstools.get_data.cache ``=`` ``TRUE`\
`)`\
\
`ae`` ``<-`` `[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adae``)`\
`ae`\
`#> ``# A tibble: 2 × 2`\
`#>   USUBJID   AEDECOD `\
`#>   ``<chr>``     ``<chr>``   `\
`#> ``1`` STUDY-001 Headache`\
`#> ``2`` STUDY-003 Nausea`

Every call resolves the requested filename again. The cache uses the
resolved absolute path and reader, so `ADSL` and `adsl` share a cache
entry when they select the same file. Two study snapshots in different
directories have separate entries. The `haven` and internal XPT readers
also have separate entries, as do the `csv` and `csvks` modes.

## Reload data after a delivery changes

An entry is reused when the selected file still has the same size and
modification time. A change to either triggers a new read. For example,
a replacement ADSL with an extra subject is picked up on the next call.

\
`adsl_updated`` ``<-`` `[`rbind`](https://rdrr.io/r/base/cbind.html)`(`\
`  ``adsl_source``,`\
`  `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(``USUBJID ``=`` ``"STUDY-004"``, TRT01A ``=`` ``"Placebo"``, AGE ``=`` ``62L``)`\
`)`\
[`saveRDS`](https://rdrr.io/r/base/readRDS.html)`(``adsl_updated``, ``adsl_file``, compress ``=`` ``FALSE``)`\
\
[`nrow`](https://rdrr.io/r/base/nrow.html)`(`[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``)``)`\
`#> [1] 4`

If a delivery tool preserves the modification time and the replacement
file has the same size, use `refresh = TRUE` to force a read and update
the entry. The cache stores results only after a successful,
warning-free read with matching file metadata before and after the read.

| What you want to do | Call |
|----|----|
| Re-read ADSL and refresh its entry | `ks_get_data(adsl, cache = TRUE, refresh = TRUE)` |
| Read directly from disk and leave the cache alone | `ks_get_data(adsl, cache = FALSE)` |
| Clear every cached dataset in this R process | [`ks_get_data_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_get_data.md) |

Clearing the cache only drops its references. Objects already assigned
in your script, such as `safety$adsl`, still contain the data they held
when loaded. Assign the result of a new call to use the updated data.

## Limit the file-read cache’s memory use

The cache is local to the current R process and defaults to an estimated
**256 MiB** of stored data objects. When an insertion would exceed the
limit, the least recently used entries are evicted first. An individual
dataset larger than the limit is returned directly to the caller. The
limit applies to the cache. Data objects held elsewhere in the script
also use memory.

\
[`options`](https://rdrr.io/r/base/options.html)`(``kstools.get_data.cache.max_bytes ``=`` ``128`` ``*`` ``1024``^``2``)`\
\
`# Release the cached entries at the end of the workflow.`\
[`ks_get_data_cache_clear`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``)`

## Save a processed object for later in the session

The file-read cache holds imported datasets in memory so repeated calls
can reuse them. An object snapshot does the opposite: it writes an
object to disk so you can remove the variable without losing the result
of your work.

\
`adsl_ready`` ``<-`` `[`subset`](https://rdrr.io/r/base/subset.html)`(`[`ks_get_data`](https://crow16384.github.io/kstools/reference/ks_get_data.md)`(``adsl``, cache ``=`` ``FALSE``)``, ``AGE`` ``>=`` ``50``)`\
[`ks_cache_save`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)`(``adsl_ready``, ``"adsl-ready"``)`\
[`rm`](https://rdrr.io/r/base/rm.html)`(``adsl_ready``)`\
\
`# See which snapshots are available.`\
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

A snapshot is independent of its input files and the original variable
name. Restoring it does not consume it, and deleting the snapshot does
not remove any restored objects from memory. To replace a snapshot, save
with `overwrite = TRUE`.
[`ks_get_data_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_get_data.md)
only clears the file-read cache; it does not delete snapshots.

Snapshots are unencrypted RDS files in the session’s temporary
directory. They are not available after restarting R. Use this cache for
sensitive data only if temporary storage is approved for it.
