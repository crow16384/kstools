# Save and restore objects during an R session

Save a snapshot of an R object to disk, remove the original variable if
desired, and restore the object later in the same R session.

## Usage

``` r
ks_cache_save(x, key, overwrite = FALSE)

ks_cache_restore(key)

ks_cache_list()

ks_cache_remove(key)
```

## Arguments

- x:

  An R object to save, such as a data frame, list, or vector.

- key:

  A single non-reserved key starting with a lowercase ASCII letter or
  digit and containing only lowercase ASCII letters, digits, hyphens, or
  underscores.

- overwrite:

  Whether to replace an existing entry with the same key.

## Value

`ks_cache_save()` returns the saved file path invisibly.
`ks_cache_restore()` returns the saved object, without assigning it or
removing the entry. `ks_cache_list()` returns a data frame with columns
`key`, `bytes` (on-disk size), and `modified` (file modification time).
`ks_cache_remove()` deletes one entry and returns `NULL` invisibly.

## Details

Entries are stored as RDS files in the current R session's temporary
directory. They are not available after restarting R. This cache does
not keep a copy in memory and does not evict entries automatically. It
is separate from the in-memory file-read cache used by
[`ks_get_data()`](https://crow16384.github.io/kstools/reference/ks_get_data.md).

An unknown key is an error when restoring or removing an entry. An
existing key is an error when saving unless `overwrite = TRUE`. If the
filesystem cannot replace the file by renaming, the existing entry is
left intact. Concurrent writes to the same cache are not supported.

RDS files are not encrypted. Do not cache sensitive data unless the
session's temporary storage is approved for it. Connections and external
pointers are not portable snapshots. Each restored object must still fit
in memory.

## Examples

``` r
selected <- subset(mtcars, cyl == 4)
ks_cache_save(selected, "example-cars")
rm(selected)

selected <- ks_cache_restore("example-cars")
ks_cache_list()
#>            key bytes            modified
#> 1 example-cars   608 2026-12-17 20:44:54
ks_cache_remove("example-cars")
```
