# Reusing Analysis Results in an R Session

**English** ·
[Русский](https://crow16384.github.io/kstools/articles/session-cache-ru.md)

Several analysis scripts can share one initialization script without
rebuilding its results. Put the expensive work inside
[`ks_session_cache()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
and assign the returned object in the script. On a cache hit, the
assignment runs again, but the expression that builds the object does
not.

## Reuse a result after clearing variables

Here is a minimal `00-init.r` using synthetic subject-level data. The
example sources it into a dedicated environment so we can simulate
clearing workspace variables without touching the actual global
environment.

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
[`source`](https://rdrr.io/r/base/source.html)`(``init_file``, local ``=`` ``analysis``)``  ``# Prints "Building ADSL"`\
`#> Building ADSL`\
`analysis``$``adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  42`\
`#> 2 DEMO-002  56`\
\
[`rm`](https://rdrr.io/r/base/rm.html)`(``list ``=`` `[`ls`](https://rdrr.io/r/base/ls.html)`(``analysis``, all.names ``=`` ``TRUE``)``, envir ``=`` ``analysis``)`\
[`source`](https://rdrr.io/r/base/source.html)`(``init_file``, local ``=`` ``analysis``)``  ``# No build message`\
`analysis``$``adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  42`\
`#> 2 DEMO-002  56`

No object is attached to the search path and the cache does not assign
variables on its own. If initialization produces several related
objects, return a named list and assign its components explicitly where
needed.

## Refresh or clear an entry

Keys identify results, not variable names. Include the study and data
cut in keys if you work with several versions in the same R process. The
cache does not detect changes to the code or inputs.

\
`key`` ``<-`` ``"demo-study/cut-01/adsl"`\
\
`# Replace the cached result explicitly; assume a source correction for this cut.`\
`adsl`` ``<-`` `[`ks_session_cache`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)`(``key``, ``{`\
`  `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(``USUBJID ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"DEMO-001"``, ``"DEMO-002"``)``, AGE ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``43L``, ``56L``)``)`\
`}``, refresh ``=`` ``TRUE``)`\
`adsl`\
`#>    USUBJID AGE`\
`#> 1 DEMO-001  43`\
`#> 2 DEMO-002  56`\
\
[`ks_session_cache_clear`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)`(``key``)``  ``# The next source() rebuilds this entry`

Clearing an entry does not change any object you have already assigned.
[`ks_session_cache_clear()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
without a key clears all session-cache entries. A failed first build can
be retried; a failed refresh leaves the previous value available. Side
effects such as setting options are not replayed on a cache hit and are
not rolled back after an error.

## Choose the right cache

- Use
  [`ks_session_cache()`](https://crow16384.github.io/kstools/reference/ks_session_cache.md)
  for **computed results** you want to keep in memory in one R session.
  It does not automatically evict entries or share them with parallel R
  processes.
- Use `ks_get_data(cache = TRUE)` for **repeated dataset reads**. That
  cache checks for changes to input files and has a memory limit.
- Use
  [`ks_cache_save()`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)
  and
  [`ks_cache_restore()`](https://crow16384.github.io/kstools/reference/ks_cache_save.md)
  for an explicit **disk snapshot** when you do not want the cache to
  retain a copy in memory. The snapshot is an unencrypted RDS file in
  the session’s temporary directory.
