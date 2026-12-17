.ks_session_values <- new.env(parent = emptyenv())
.ks_session_running <- new.env(parent = emptyenv())

.ks_session_check_key <- function(key) {
  if (!is.character(key) || length(key) != 1L || is.na(key) || !nzchar(key)) {
    cli::cli_abort("{.arg key} must be a single nonempty string.")
  }
}

#' Reuse a computed value within an R session
#'
#' Compute an R object on first use and return the cached value on subsequent
#' calls with the same key. Assign the result explicitly wherever it is needed;
#' the cache does not create variables in the caller's workspace. With the
#' default `source()` settings, assignments in a script go to `.GlobalEnv`, so
#' a separate environment is only needed when you want to isolate them.
#'
#' @param key A single nonempty string. Use distinct keys for different
#'   projects, inputs, or data versions. For `ks_session_cache_clear()`, use
#'   `NULL` to clear all entries.
#' @param code An expression evaluated in the calling environment only on a
#'   cache miss or when `refresh = TRUE`. Its value, including `NULL`, is cached.
#' @param refresh Whether to recompute and replace the cached value.
#' @return `ks_session_cache()` returns the computed or cached value.
#'   `ks_session_cache_clear()` returns `NULL` invisibly; clearing an absent
#'   key is a no-op.
#' @details Entries live in memory while the package namespace is loaded. They
#'   survive clearing the global environment, but not a fresh R session or
#'   unloading the namespace. This cache is not shared or synchronized across
#'   R processes. It is separate from the file-read cache in [ks_get_data()]
#'   and the disk-backed snapshots in [ks_cache_save()].
#'
#'   Changes to `code` or its inputs do not invalidate entries automatically.
#'   If computation fails, it can be retried; a failed refresh leaves the
#'   previous value intact. Re-entering or clearing a key while it is being
#'   computed is an error, as is clearing the entire cache during a computation.
#'   Other keys can be computed independently. Side effects of `code` are not
#'   replayed on a cache hit or rolled back on failure. Reference objects such
#'   as environments are returned as-is, not copied. There is no automatic
#'   eviction.
#' @examples
#' selected <- ks_session_cache("example/cars", subset(mtcars, cyl == 4))
#' rm(selected)
#' selected <- ks_session_cache("example/cars", subset(mtcars, cyl == 4))
#' ks_session_cache_clear("example/cars")
#' @export
ks_session_cache <- function(key, code, refresh = FALSE) {
  .ks_session_check_key(key)
  if (!isTRUE(refresh) && !isFALSE(refresh)) {
    cli::cli_abort("{.arg refresh} must be TRUE or FALSE.")
  }
  if (exists(key, envir = .ks_session_running, inherits = FALSE)) {
    cli::cli_abort("Session cache key {.val {key}} is already being computed.")
  }
  if (!refresh && exists(key, envir = .ks_session_values, inherits = FALSE)) {
    return(.ks_session_values[[key]])
  }

  on.exit({
    if (exists(key, envir = .ks_session_running, inherits = FALSE)) {
      rm(list = key, envir = .ks_session_running)
    }
  }, add = TRUE)
  .ks_session_running[[key]] <- TRUE
  value <- force(code)
  .ks_session_values[[key]] <- value
  value
}

#' @rdname ks_session_cache
#' @export
ks_session_cache_clear <- function(key = NULL) {
  if (is.null(key)) {
    if (length(.ks_session_running)) {
      cli::cli_abort("Cannot clear the session cache while a key is being computed.")
    }
    rm(list = ls(envir = .ks_session_values, all.names = TRUE), envir = .ks_session_values)
  } else {
    .ks_session_check_key(key)
    if (exists(key, envir = .ks_session_running, inherits = FALSE)) {
      cli::cli_abort("Cannot clear session cache key {.val {key}} while it is being computed.")
    }
    if (exists(key, envir = .ks_session_values, inherits = FALSE)) {
      rm(list = key, envir = .ks_session_values)
    }
  }
  invisible(NULL)
}
