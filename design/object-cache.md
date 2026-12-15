# Design: disk-backed snapshots of user objects

## Goal

Save the current value of an R object under a user-chosen key, let the user
remove their variable, and restore the object later without rerunning the
analysis. This is a manual checkpoint, not memoization, a backup, or an
extension of `ks_get_data(cache = TRUE)`. That existing cache keeps input
file reads in memory and invalidates them when their source files change.
A user snapshot should not depend on the input files or the source variable
name after it is saved.

## API

```r
ks_cache_save(x, key, overwrite = FALSE)
ks_cache_restore(key)
ks_cache_list()
ks_cache_remove(key)
```

Entries live in a dedicated subdirectory under `tempdir()`. The cache is for
one R session only and must not be relied on after exit. There is no custom
cache directory or persistent storage option.

```r
adsl_ready <- subset(adsl, !is.na(AGE))
ks_cache_save(adsl_ready, key = "adsl-ready")
rm(adsl_ready)
# Optionally call gc(); other references can still keep the data in memory.
adsl_ready <- ks_cache_restore("adsl-ready")
ks_cache_list()
ks_cache_remove("adsl-ready")  # Does not remove the restored variable.
```

## Behavior and implementation

- **Store one object per key.** Use base R `saveRDS()` / `readRDS()` with
  default gzip compression and one `<key>.rds` file per entry. Return the
  saved path invisibly. Restore returns the value (including a valid `NULL`)
  without assigning into the caller's environment or consuming the entry.
  Removing or replacing an R variable has no effect on a saved snapshot.
- **Validate names.** Require a nonempty scalar key using lowercase ASCII
  letters, digits, hyphens and underscores, starting with a letter or digit.
  Reject platform-reserved filenames (e.g. `con` on Windows). Keys are not
  paths. A missing key on restore or remove is an error naming the key and
  directory. An unreadable or corrupt entry gets a separate error.
- **Protect existing snapshots.** Refuse duplicate keys by default. Write to
  a temporary file in the same directory, then rename it into place after a
  successful serialization. Clean up the temporary file on failure. When
  `overwrite = TRUE`, fail rather than deleting the old file first if the
  filesystem cannot replace it by rename. Start with one writer per directory;
  simultaneous writers to the same directory are not supported in v1.
- **Make entries discoverable.** List keys, on-disk bytes and modification
  times from file metadata without opening the objects. An unused directory
  returns an empty listing. Create the directory on save, not on reads. Remove
  only the requested key; no bulk delete, TTL, or automatic eviction in v1.
- **Set expectations.** Target ordinary serializable R objects such as data
  frames, tibbles, lists and vectors. RDS retains R classes and attributes,
  but restoring custom objects may require the original package and compatible
  versions. Live connections and external pointers are not portable snapshots.
  The cache does not retain a RAM copy, but each restored object must still fit
  in memory. RDS is not encrypted: use access-controlled storage, avoid
  committing cached study data, and only restore files from trusted locations.
  Do not cache sensitive data if the session's temporary storage is not approved.

## Alternatives

| Approach | Fit |
| --- | --- |
| Direct `saveRDS()` / `readRDS()` | Enough for occasional saves to a known path. The proposed helpers add key-based discovery, safe defaults, and cleanup. |
| Disk key-value package such as `cachem` | Useful for automatic pruning and bounded caches. Here, intentional snapshots should stay available until explicitly removed, so a dependency and eviction policy add little to v1. |
| Parquet / Arrow | Better for selective column reads or sharing tabular data across languages, but not a general R object round trip. Revisit if objects do not fit in RAM. |
| `targets` or similar workflow tools | Better for reproducible recomputation based on code and input changes. More setup than an interactive save/remove/restore workflow. |

## Acceptance checks for v1

1. Save a labelled data frame with dates, factors and missing values, remove
   the variable, and verify an identical restored value. Also round-trip `NULL`.
2. Restore repeatedly and under a different variable name without changing the
   saved entry. Verify the cache resolves to the current process's temporary
   directory.
3. Check duplicate keys, explicit replacement, failed writes preserving the old
   snapshot, invalid names, missing entries and corrupt files.
4. Verify listing needs no deserialization, and removing one key leaves the
   other entries and in-memory objects untouched.
