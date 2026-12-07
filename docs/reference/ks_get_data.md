# Load domain files and return them

Reads one or more data files from `path` and returns them as
[`tibble`](https://tibble.tidyverse.org/reference/tibble.html)s. A
single-domain call returns a tibble; a multi-domain call returns a named
list of tibbles (names are the lowercased domain names).

## Usage

``` r
ks_get_data(
  ...,
  path = getOption("path.data", "."),
  type = c("auto", "rds", "xpt", "xlsx", "csv", "csvks"),
  xpt_reader = getOption("kstools.xpt.reader", "haven"),
  cache = getOption("kstools.get_data.cache", FALSE),
  refresh = FALSE
)

ks_get_data_cache_clear()
```

## Arguments

- ...:

  Unquoted (or quoted) domain names, e.g. `dm, ae, lb`.

- path:

  Directory containing the data files. Defaults to
  `getOption("path.data", ".")`.

- type:

  File type: `"auto"` (detect from extension), `"rds"`, `"xpt"`,
  `"xlsx"`, `"csv"`, or `"csvks"` (CSV with KeyStat comment metadata).

- xpt_reader:

  Reader to use for `.xpt` files: `"haven"` (default) or `"internal"`
  (use
  [`ks_read_xpt`](https://crow16384.github.io/kstools/reference/ks_read_xpt.md)).
  Defaults to `getOption("kstools.xpt.reader", "haven")`.

- cache:

  Whether to use the in-memory cache. Defaults to
  `getOption("kstools.get_data.cache", FALSE)`. With `FALSE`, the call
  reads from disk and leaves existing cache entries alone.

- refresh:

  Whether to reread the requested files when caching is enabled.
  Eligible results replace their cache entries.

## Value

`ks_get_data()` returns a tibble for a single domain or a named list for
multiple domains, keyed by lowercased domain names. With the internal
XPT reader, each multi-member file returns a named list of tibbles.
`ks_get_data_cache_clear()` returns `NULL` invisibly.

## Details

Supported formats: `.rds` (R native), `.xpt` (SAS XPORT), `.xlsx`
(Microsoft Excel), `.csv` (plain CSV), `.csv` with KeyStat comments
(`type = "csvks"`). Files without KeyStat metadata are read as plain CSV
in either CSV mode.

Domain names can be passed as bare names (`dm, ae`) or as quoted strings
(`"dm", "ae"`); both forms are accepted. Lookup against the directory is
**case-insensitive** for both stem and extension, so `ks_get_data(dm)`
and `ks_get_data(DM)` match any of `dm.xpt`, `DM.XPT`, `Dm.Xpt`, etc.

When `type = "auto"` (default), the function scans the directory for
files matching the requested domains and determines the format from the
extension of the first match. All requested domains must use the same
format.

The default search path is read from `getOption("path.data", ".")`. Set
this option in `.Rprofile` to avoid repeating the path in every call:

    options(path.data = "/my/project/data")

For `.xpt` (SAS XPORT) files, the reader is selected by the `xpt_reader`
argument (default from option `kstools.xpt.reader`, fallback `"haven"`):

- `"haven"`:

  (default) use
  [`haven::read_xpt()`](https://haven.tidyverse.org/reference/read_xpt.html).

- `"internal"`:

  use the package-internal
  [`ks_read_xpt()`](https://crow16384.github.io/kstools/reference/ks_read_xpt.md)
  parser. This avoids the “ignored N trailing byte(s) after row parsing”
  warning emitted by haven on some XPORT files. For multi-member XPORT
  files, the domain slot will contain a named list of tibbles (one per
  member).

When two or more files in `path` share the same stem but differ only in
case (e.g. both `dm.xpt` and `DM.xpt` exist), the resolution strategy is
controlled by the global option `kstools.get_data.case`:

- `"error"`:

  (default) abort with a message listing the candidates.

- `"first"`:

  pick the first match in alphabetical order.

- `"lower"`:

  require a candidate whose file stem `file_path_sans_ext` equals the
  domain in full lowercase (extension is always matched
  case-insensitively); otherwise abort.

- `"upper"`:

  require a candidate whose file stem equals the domain in full
  uppercase (extension case-insensitive); otherwise abort.

With `cache = TRUE`, successfully read datasets are cached in memory for
the current R process. Each entry is keyed by the resolved absolute file
path and reader. File selection runs on every call, and a change in size
or modification time triggers a new read. Use `refresh = TRUE` if a file
may have changed while keeping both metadata values. Reads that warn,
fail, or encounter a change in file metadata during reading do not
populate the cache.

The option `kstools.get_data.cache.max_bytes` controls the cache size in
bytes, estimated from the sizes of the stored data objects. It defaults
to 256 MiB. The least recently used entries are evicted first. A dataset
larger than the limit is returned without caching it. Use
`ks_get_data_cache_clear()` to remove all entries.

## See also

[`ks_batch_load`](https://crow16384.github.io/kstools/reference/ks_batch_load.md),
[`read.csv3`](https://crow16384.github.io/kstools/reference/read.csv3.md)

## Examples

``` r
if (FALSE) { # \dontrun{
## Load a single domain
options(path.data = "/project/data")
dm <- ks_get_data(dm)

## Case-insensitive lookup: works whether folder has dm.xpt or DM.XPT
dm <- ks_get_data(DM)

## Load multiple domains: returns a named list
dat <- ks_get_data(dm, ae, lb, path = "/project/data/xpt")
head(dat$dm)

## Force a specific file type
dm <- ks_get_data(dm, path = "/project/data", type = "xpt")

## Resolve case-duplicate filenames
options(kstools.get_data.case = "lower")  # prefer dm.xpt over DM.xpt
dm <- ks_get_data(dm, path = "/project/data")

## Quoted strings are also accepted
dat <- ks_get_data("dm", "ae", path = "/project/data")

## Use the internal XPT reader to avoid haven's trailing-byte warning
options(kstools.xpt.reader = "internal")
dm <- ks_get_data(dm, type = "xpt")

## Or override per call without changing the global option
dm <- ks_get_data(dm, type = "xpt", xpt_reader = "internal")

## Reuse previously read datasets in this R process
options(kstools.get_data.cache = TRUE)
dat <- ks_get_data(dm, ae)
dm <- ks_get_data(DM)
dm <- ks_get_data(dm, refresh = TRUE)
ks_get_data_cache_clear()
} # }
```
