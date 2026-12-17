# Reuse a computed value within an R session

Compute an R object on first use and return the cached value on
subsequent calls with the same key. Assign the result explicitly
wherever it is needed.

## Usage

``` r
ks_session_cache(key, code, refresh = FALSE)

ks_session_cache_clear(key = NULL)
```

## Arguments

- key:

  A single nonempty string. Use distinct keys for different projects,
  inputs, or data versions. For `ks_session_cache_clear()`, use `NULL`
  to clear all entries.

- code:

  An expression evaluated in the calling environment only on a cache
  miss or when `refresh = TRUE`. Its value, including `NULL`, is cached.

- refresh:

  Whether to recompute and replace the cached value.

## Value

`ks_session_cache()` returns the computed or cached value.
`ks_session_cache_clear()` returns `NULL` invisibly; clearing an absent
key is a no-op.

## Details

Entries live in memory while the package namespace is loaded. They
survive clearing the global environment, but not a fresh R session or
unloading the namespace. This cache is not shared or synchronized across
R processes. It is separate from the file-read cache in
[`ks_get_data()`](https://crow16384.github.io/kstools/reference/ks_get_data.md)
and the disk-backed snapshots in
[`ks_cache_save()`](https://crow16384.github.io/kstools/reference/ks_cache_save.md).

Changes to `code` or its inputs do not invalidate entries automatically.
If computation fails, it can be retried; a failed refresh leaves the
previous value intact. Re-entering or clearing a key while it is being
computed is an error, as is clearing the entire cache during a
computation. Other keys can be computed independently. Side effects of
`code` are not replayed on a cache hit or rolled back on failure.
Reference objects such as environments are returned as-is, not copied.
There is no automatic eviction.

## Examples

``` r
selected <- ks_session_cache("example/cars", subset(mtcars, cyl == 4))
rm(selected)
selected <- ks_session_cache("example/cars", subset(mtcars, cyl == 4))
ks_session_cache_clear("example/cars")
```
