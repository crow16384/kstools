.ks_cache_dir <- function() {
  file.path(tempdir(), "kstools-object-cache")
}

.ks_cache_valid_key <- function(key) {
  grepl("\\A[a-z0-9][a-z0-9_-]*\\z", key, perl = TRUE, useBytes = TRUE) &
    !grepl("\\A(?:con|prn|aux|nul|com[0-9]|lpt[0-9])\\z", key, perl = TRUE)
}

.ks_cache_path <- function(key, dir) {
  if (!is.character(key) || length(key) != 1L || is.na(key) ||
      !.ks_cache_valid_key(key)) {
    cli::cli_abort(paste(
      "{.arg key} must be a non-reserved string starting with a lowercase",
      "ASCII letter or digit and containing only those characters, hyphens, or underscores."
    ))
  }
  file.path(dir, paste0(key, ".rds"))
}

.ks_cache_require_entry <- function(path, key) {
  if (!file.exists(path) || dir.exists(path)) {
    cli::cli_abort("No cache entry for key {.val {key}} in {.path {dirname(path)}}.")
  }
}

.ks_cache_write_rds <- function(x, path) {
  saveRDS(x, path)
}

#' Save and restore objects during an R session
#'
#' Save a snapshot of an R object to disk, remove the original variable if
#' desired, and restore the object later in the same R session.
#'
#' @param x An R object to save, such as a data frame, list, or vector.
#' @param key A single non-reserved key starting with a lowercase ASCII letter
#'   or digit and containing only lowercase ASCII letters, digits, hyphens,
#'   or underscores.
#' @param overwrite Whether to replace an existing entry with the same key.
#' @return `ks_cache_save()` returns the saved file path invisibly.
#'   `ks_cache_restore()` returns the saved object, without assigning it or
#'   removing the entry. `ks_cache_list()` returns a data frame with columns
#'   `key`, `bytes` (on-disk size), and `modified` (file modification time).
#'   `ks_cache_remove()` deletes one entry and returns `NULL` invisibly.
#' @details Entries are stored as RDS files in the current R session's temporary
#'   directory. They are not available after restarting R. This cache does not
#'   keep a copy in memory and does not evict entries automatically. It is
#'   separate from the in-memory file-read cache used by [ks_get_data()].
#'
#'   An unknown key is an error when restoring or removing an entry. An
#'   existing key is an error when saving unless `overwrite = TRUE`. If the
#'   filesystem cannot replace the file by renaming, the existing entry is
#'   left intact. Concurrent writes to the same cache are not supported.
#'
#'   RDS files are not encrypted. Do not cache sensitive data unless the
#'   session's temporary storage is approved for it. Connections and external
#'   pointers are not portable snapshots. Each restored object must still fit
#'   in memory.
#' @examples
#' selected <- subset(mtcars, cyl == 4)
#' ks_cache_save(selected, "example-cars")
#' rm(selected)
#'
#' selected <- ks_cache_restore("example-cars")
#' ks_cache_list()
#' ks_cache_remove("example-cars")
#' @export
ks_cache_save <- function(x, key, overwrite = FALSE) {
  dir <- .ks_cache_dir()
  path <- .ks_cache_path(key, dir)
  if (!isTRUE(overwrite) && !isFALSE(overwrite)) {
    cli::cli_abort("{.arg overwrite} must be TRUE or FALSE.")
  }
  if (!overwrite && file.exists(path)) {
    cli::cli_abort("Cache entry {.val {key}} already exists. Use {.code overwrite = TRUE} to replace it.")
  }
  force(x)
  if (!dir.exists(dir) && !dir.create(dir, mode = "0700", showWarnings = FALSE)) {
    cli::cli_abort("Cannot create cache directory {.path {dir}}.")
  }

  tmp <- tempfile(".write-", tmpdir = dir)
  on.exit(unlink(tmp), add = TRUE)
  write_failed <- function(cnd) {
    cli::cli_abort("Cannot write cache entry {.val {key}}.", parent = cnd)
  }
  tryCatch(.ks_cache_write_rds(x, tmp), error = write_failed, warning = write_failed)
  if (!suppressWarnings(file.rename(tmp, path))) {
    cli::cli_abort("Cannot move cache entry {.val {key}} into place at {.path {path}}.")
  }
  invisible(path)
}

#' @rdname ks_cache_save
#' @export
ks_cache_restore <- function(key) {
  path <- .ks_cache_path(key, .ks_cache_dir())
  .ks_cache_require_entry(path, key)
  read_failed <- function(cnd) {
    cli::cli_abort("Cannot read cache entry {.val {key}} at {.path {path}}.", parent = cnd)
  }
  tryCatch(readRDS(path), error = read_failed, warning = read_failed)
}

#' @rdname ks_cache_save
#' @export
ks_cache_list <- function() {
  files <- list.files(.ks_cache_dir(), pattern = "[.]rds$", full.names = TRUE)
  keys <- sub("[.]rds$", "", basename(files))
  info <- file.info(files, extra_cols = FALSE)
  keep <- .ks_cache_valid_key(keys) & !is.na(info$isdir) & !info$isdir
  data.frame(key = keys[keep], bytes = info$size[keep], modified = info$mtime[keep])
}

#' @rdname ks_cache_save
#' @export
ks_cache_remove <- function(key) {
  path <- .ks_cache_path(key, .ks_cache_dir())
  .ks_cache_require_entry(path, key)
  if (!suppressWarnings(file.remove(path))) {
    cli::cli_abort("Cannot remove cache entry {.val {key}} at {.path {path}}.")
  }
  invisible(NULL)
}
