#' Read CSV file with column types and lengths in comments
#'
#' Read a single CSV file into R. Optionally parses KeyStat-style comment
#' headers that encode column type, length (for character variables), and
#' labels.
#'
#' @param file Path to the source CSV file.
#' @param with_length If \code{TRUE}, strip lengths from character types
#'   declared in KeyStat metadata comments.
#'   Default is \code{FALSE}.
#' @details
#' File encoding should be UTF-8.
#' Readable comments in the CSV file:
#' \code{#NAME$character(length)|numeric$Label}.
#' Files without KeyStat comments are read as ordinary CSV with automatic
#' column type detection, including when \code{with_length = TRUE}.
#'
#' @return A data frame with column labels set from the comment metadata
#'   (when available).
#' @seealso \code{\link{ks_get_data}}
#' @export
read.csv3 <- function(file, with_length = FALSE) {
  classes <- list()
  labels  <- list()

  con <- file(file, "r", encoding = "UTF-8")
  on.exit(close(con))
  while (TRUE) {
    line <- readLines(con, n = 1)
    if (length(line) == 0 || !grepl("^#", line)) break
    if (!grepl("^#[^$,]+\\$[^$,]+(\\$|$)", line)) next
    line  <- sub("^#", "", line)
    sline <- strsplit(line, "\\$")
    vclass <- tolower(sline[[1]][2])
    if (with_length) {
      vclass <- gsub("\\(\\d+\\)", "", vclass)
    }
    classes <- append(classes, vclass)
    labels  <- append(labels, sline[[1]][3])
  }

  if (!length(classes)) {
    return(read.csv(file = file, fileEncoding = "UTF-8"))
  }

  data <- read.csv(file = file, header = TRUE, comment.char = "#",
                   fileEncoding = "UTF-8", colClasses = unlist(classes))

  mapply(function(name, label) {
    attr(data[, name], "label") <<- label
  }, names(data), unlist(labels))

  data
}


## Resolve a data file in `path` whose stem matches `stem` (case-insensitive)
## and whose extension is among `exts` (case-insensitive, without leading dot).
## Returns a list(path, ext) where `ext` is the matched extension lowercased.
## Ambiguity (more than one match) is handled via `strategy`.
.ks_resolve_domain_file <- function(stem, exts, path, strategy) {
  files <- list.files(path, full.names = FALSE, no.. = TRUE)
  if (!length(files))
    cli::cli_abort(c(
      "No file found for domain {.val {stem}} in: {.path {path}}.",
      "i" = "Directory is empty."
    ))

  file_stem <- tools::file_path_sans_ext(files)
  file_ext  <- tolower(tools::file_ext(files))

  ok <- tolower(file_stem) == tolower(stem) & file_ext %in% tolower(exts)
  cand <- files[ok]

  if (!length(cand))
    cli::cli_abort(c(
      "No file found for domain {.val {stem}} in: {.path {path}}.",
      "i" = "Looked for extensions: {.val {exts}} (case-insensitive)."
    ))

  if (length(cand) == 1L) {
    return(list(path = file.path(path, cand),
                ext  = tolower(tools::file_ext(cand))))
  }

  chosen <- switch(
    strategy,
    error = cli::cli_abort(c(
      "Multiple files match domain {.val {stem}} in: {.path {path}}.",
      "i" = "Found: {.file {cand}}.",
      "i" = paste0("Set {.code options(kstools.get_data.case = ",
                   "\"first\" | \"lower\" | \"upper\")} to resolve.")
    )),
    first = sort(cand)[1L],
    lower = {
      hit <- cand[tools::file_path_sans_ext(cand) == tolower(stem)]
      if (!length(hit))
        cli::cli_abort(c(
          "No all-lowercase file for domain {.val {stem}} in: {.path {path}}.",
          "i" = "Found: {.file {cand}}."
        ))
      hit[1L]
    },
    upper = {
      hit <- cand[tools::file_path_sans_ext(cand) == toupper(stem)]
      if (!length(hit))
        cli::cli_abort(c(
          "No all-uppercase file for domain {.val {stem}} in: {.path {path}}.",
          "i" = "Found: {.file {cand}}."
        ))
      hit[1L]
    }
  )

  list(path = file.path(path, chosen),
       ext  = tolower(tools::file_ext(chosen)))
}


.ks_data_cache <- new.env(parent = emptyenv())
.ks_data_cache$entries <- list()

.ks_trim_data_cache <- function(entries, max_bytes) {
  sizes <- vapply(entries, function(entry) entry$bytes, numeric(1L))
  entries[cumsum(sizes) <= max_bytes]
}

.ks_data_file_signature <- function(path) {
  info <- file.info(path, extra_cols = FALSE)
  if (is.na(info$size) || is.na(info$mtime) || !isFALSE(info$isdir) ||
      file.access(path, mode = 4L) != 0L) {
    return(NULL)
  }

  list(
    path = normalizePath(path, winslash = "/", mustWork = FALSE),
    size = info$size,
    mtime = info$mtime
  )
}

.ks_read_cached_data <- function(path, reader_id, read_data, refresh, max_bytes) {
  before <- .ks_data_file_signature(path)
  if (is.null(before)) {
    return(read_data(path))
  }

  key <- paste0(reader_id, ":", before$path)
  entries <- .ks_data_cache$entries
  entry <- entries[[key]]
  entries[[key]] <- NULL

  if (!refresh && !is.null(entry) && identical(entry$signature, before)) {
    .ks_data_cache$entries <- c(stats::setNames(list(entry), key), entries)
    return(entry$data)
  }

  .ks_data_cache$entries <- entries
  warned <- FALSE
  value <- withCallingHandlers(
    read_data(path),
    warning = function(w) warned <<- TRUE
  )

  if (!warned && identical(before, .ks_data_file_signature(path))) {
    bytes <- as.numeric(utils::object.size(value))
    if (bytes <= max_bytes) {
      entry <- list(signature = before, bytes = bytes, data = value)
      entries <- .ks_data_cache$entries
      entries[[key]] <- NULL
      .ks_data_cache$entries <- .ks_trim_data_cache(
        c(stats::setNames(list(entry), key), entries), max_bytes
      )
    }
  }

  value
}


#' Load domain files and return them
#'
#' Reads one or more data files from \code{path} and returns them as
#' \code{\link[dplyr]{tibble}}s. A single-domain call returns a tibble; a
#' multi-domain call returns a named list of tibbles (names are the
#' lowercased domain names).
#'
#' Supported formats: \code{.rds} (R native), \code{.xpt} (SAS XPORT),
#' \code{.xlsx} (Microsoft Excel), \code{.csv} (plain CSV),
#' \code{.csv} with KeyStat comments (\code{type = "csvks"}).
#' Files without KeyStat metadata are read as plain CSV in either CSV mode.
#'
#' @details
#' Domain names can be passed as bare names (\code{dm, ae}) or as quoted
#' strings (\code{"dm", "ae"}); both forms are accepted. Lookup against the
#' directory is \strong{case-insensitive} for both stem and extension, so
#' \code{ks_get_data(dm)} and \code{ks_get_data(DM)} match any of
#' \code{dm.xpt}, \code{DM.XPT}, \code{Dm.Xpt}, etc.
#'
#' When \code{type = "auto"} (default), the function scans the directory for
#' files matching the requested domains and determines the format from the
#' extension of the first match. All requested domains must use the same
#' format.
#'
#' The default search path is read from
#' \code{getOption("path.data", ".")}. Set this option in
#' \code{.Rprofile} to avoid repeating the path in every call:
#' \preformatted{options(path.data = "/my/project/data")}
#'
#' For \code{.xpt} (SAS XPORT) files, the reader is selected by the
#' \code{xpt_reader} argument (default from option
#' \code{kstools.xpt.reader}, fallback \code{"haven"}):
#' \describe{
#'   \item{\code{"haven"}}{(default) use \code{haven::read_xpt()}.}
#'   \item{\code{"internal"}}{use the package-internal
#'     \code{\link{ks_read_xpt}()} parser. This avoids the
#'     \dQuote{ignored N trailing byte(s) after row parsing} warning emitted
#'     by \pkg{haven} on some XPORT files. For multi-member XPORT files,
#'     the domain slot will contain a named list of tibbles (one per
#'     member).}
#' }
#'
#' When two or more files in \code{path} share the same stem but differ only
#' in case (e.g. both \code{dm.xpt} and \code{DM.xpt} exist), the resolution
#' strategy is controlled by the global option \code{kstools.get_data.case}:
#' \describe{
#'   \item{\code{"error"}}{(default) abort with a message listing the
#'     candidates.}
#'   \item{\code{"first"}}{pick the first match in alphabetical order.}
#'   \item{\code{"lower"}}{require a candidate whose file stem
#'     \code{file_path_sans_ext} equals the domain in full lowercase
#'     (extension is always matched case-insensitively); otherwise abort.}
#'   \item{\code{"upper"}}{require a candidate whose file stem equals the
#'     domain in full uppercase (extension case-insensitive); otherwise abort.}
#' }
#'
#' With \code{cache = TRUE}, successfully read datasets are cached in memory
#' for the current R process. Each entry is keyed by the resolved absolute
#' file path and reader. File selection runs on every call, and a change in
#' size or modification time triggers a new read. Use \code{refresh = TRUE}
#' if a file may have changed while keeping both metadata values.
#' Reads that warn, fail, or encounter a change in file metadata during
#' reading do not populate the cache.
#'
#' The option \code{kstools.get_data.cache.max_bytes} controls the cache size
#' in bytes, estimated from the sizes of the stored data objects. It defaults
#' to 256 MiB. The least recently used entries are evicted first. A dataset
#' larger than the limit is returned without caching it. Use
#' \code{ks_get_data_cache_clear()} to remove all entries.
#'
#' @param ... Unquoted (or quoted) domain names, e.g. \code{dm, ae, lb}.
#' @param path Directory containing the data files.
#'   Defaults to \code{getOption("path.data", ".")}.
#' @param type File type: \code{"auto"} (detect from extension), \code{"rds"},
#'   \code{"xpt"}, \code{"xlsx"}, \code{"csv"}, or \code{"csvks"}
#'   (CSV with KeyStat comment metadata).
#' @param xpt_reader Reader to use for \code{.xpt} files: \code{"haven"}
#'   (default) or \code{"internal"} (use \code{\link{ks_read_xpt}}).
#'   Defaults to \code{getOption("kstools.xpt.reader", "haven")}.
#' @param cache Whether to use the in-memory cache. Defaults to
#'   \code{getOption("kstools.get_data.cache", FALSE)}. With \code{FALSE},
#'   the call reads from disk and leaves existing cache entries alone.
#' @param refresh Whether to reread the requested files when caching is
#'   enabled. Eligible results replace their cache entries.
#' @return \code{ks_get_data()} returns a tibble for a single domain or a
#'   named list for multiple domains, keyed by lowercased domain names.
#'   With the internal XPT reader, each multi-member file returns a named
#'   list of tibbles. \code{ks_get_data_cache_clear()} returns
#'   \code{NULL} invisibly.
#' @seealso \code{\link{ks_batch_load}}, \code{\link{read.csv3}}
#' @examples
#' \dontrun{
#' ## Load a single domain
#' options(path.data = "/project/data")
#' dm <- ks_get_data(dm)
#'
#' ## Case-insensitive lookup: works whether folder has dm.xpt or DM.XPT
#' dm <- ks_get_data(DM)
#'
#' ## Load multiple domains: returns a named list
#' dat <- ks_get_data(dm, ae, lb, path = "/project/data/xpt")
#' head(dat$dm)
#'
#' ## Force a specific file type
#' dm <- ks_get_data(dm, path = "/project/data", type = "xpt")
#'
#' ## Resolve case-duplicate filenames
#' options(kstools.get_data.case = "lower")  # prefer dm.xpt over DM.xpt
#' dm <- ks_get_data(dm, path = "/project/data")
#'
#' ## Quoted strings are also accepted
#' dat <- ks_get_data("dm", "ae", path = "/project/data")
#'
#' ## Use the internal XPT reader to avoid haven's trailing-byte warning
#' options(kstools.xpt.reader = "internal")
#' dm <- ks_get_data(dm, type = "xpt")
#'
#' ## Or override per call without changing the global option
#' dm <- ks_get_data(dm, type = "xpt", xpt_reader = "internal")
#'
#' ## Reuse previously read datasets in this R process
#' options(kstools.get_data.cache = TRUE)
#' dat <- ks_get_data(dm, ae)
#' dm <- ks_get_data(DM)
#' dm <- ks_get_data(dm, refresh = TRUE)
#' ks_get_data_cache_clear()
#' }
#' @name ks_get_data
#' @importFrom cli cli_abort
#' @importFrom rlang ensyms as_name
#' @importFrom utils read.csv
#' @export
ks_get_data <- function(...,
                        path = getOption("path.data", "."),
                        type = c("auto", "rds", "xpt", "xlsx",
                                 "csv", "csvks"),
                        xpt_reader = getOption("kstools.xpt.reader", "haven"),
                        cache = getOption("kstools.get_data.cache", FALSE),
                        refresh = FALSE) {

  type <- match.arg(type)

  if (!isTRUE(cache) && !isFALSE(cache))
    cli::cli_abort("{.arg cache} must be TRUE or FALSE.")
  if (!isTRUE(refresh) && !isFALSE(refresh))
    cli::cli_abort("{.arg refresh} must be TRUE or FALSE.")

  if (!is.character(xpt_reader) || length(xpt_reader) != 1L ||
      !xpt_reader %in% c("haven", "internal"))
    cli::cli_abort(c(
      "Invalid {.arg xpt_reader}: {.val {xpt_reader}}.",
      "i" = "Must be one of: {.val {c(\"haven\", \"internal\")}}."
    ))

  if (!dir.exists(path))
    cli::cli_abort("Directory not found: {.path {path}}.")

  nm_vec <- unname(vapply(rlang::ensyms(...), rlang::as_name, character(1L)))
  if (!length(nm_vec))
    cli::cli_abort("At least one domain name is required.")

  strategy <- getOption("kstools.get_data.case", "error")
  allowed  <- c("error", "first", "lower", "upper")
  if (!is.character(strategy) || length(strategy) != 1L ||
      !strategy %in% allowed)
    cli::cli_abort(c(
      "Invalid {.code kstools.get_data.case}: {.val {strategy}}.",
      "i" = "Must be one of: {.val {allowed}}."
    ))

  ## Candidate extensions for auto-detection; otherwise a single extension.
  auto_exts <- c("rds", "xpt", "xlsx", "csv")
  exts_for_lookup <- if (type == "auto") {
    auto_exts
  } else if (type == "csvks") {
    "csv"
  } else {
    type
  }

  ## Resolve the first domain — this also fixes the file type for auto.
  first_res <- .ks_resolve_domain_file(nm_vec[1L], exts_for_lookup,
                                       path, strategy)

  effective_type <- if (type == "auto") first_res$ext else type

  ## Select reader function based on the effective type.
  read_fn <- switch(
    effective_type,
    rds  = readRDS,
    xpt  = if (xpt_reader == "internal") {
      ks_read_xpt
    } else {
      if (!requireNamespace("haven", quietly = TRUE))
        cli::cli_abort("Package {.pkg haven} is required for XPT loading.")
      function(f) withCallingHandlers(
        haven::read_xpt(f),
        warning = function(w) {
          if (grepl("trailing byte", conditionMessage(w), fixed = TRUE))
            invokeRestart("muffleWarning")
        }
      )
    },
    xlsx = {
      if (!requireNamespace("openxlsx2", quietly = TRUE))
        cli::cli_abort("Package {.pkg openxlsx2} is required for XLSX loading.")
      openxlsx2::read_xlsx
    },
    csv   = function(f) read.csv3(f, with_length = FALSE),
    csvks = function(f) read.csv3(f, with_length = TRUE)
  )

  ## Single extension to use for remaining domains (lowercased).
  one_ext <- if (effective_type == "csvks") "csv" else effective_type

  ## Wrap a reader's output: tibbles are normalised; lists (multi-member
  ## XPORT from ks_read_xpt) are returned as-is so the caller can inspect
  ## individual members.
  finalise <- function(x) {
    if (is.data.frame(x)) dplyr::as_tibble(x) else x
  }

  read_data <- function(file) finalise(read_fn(file))
  load_data <- read_data
  if (cache) {
    max_bytes <- getOption("kstools.get_data.cache.max_bytes", 256 * 1024^2)
    if (!is.numeric(max_bytes) || length(max_bytes) != 1L ||
        !is.finite(max_bytes) || max_bytes < 0) {
      cli::cli_abort(
        "{.code kstools.get_data.cache.max_bytes} must be a finite, non-negative number of bytes."
      )
    }

    .ks_data_cache$entries <- .ks_trim_data_cache(.ks_data_cache$entries, max_bytes)
    reader_id <- if (effective_type == "xpt") paste0("xpt-", xpt_reader) else effective_type
    load_data <- function(file) {
      .ks_read_cached_data(file, reader_id, read_data, refresh, max_bytes)
    }
  }

  out <- vector("list", length(nm_vec))
  names(out) <- tolower(nm_vec)
  out[[1L]] <- load_data(first_res$path)

  if (length(nm_vec) > 1L) {
    for (i in seq.int(2L, length(nm_vec))) {
      res <- .ks_resolve_domain_file(nm_vec[i], one_ext, path, strategy)
      out[[i]] <- load_data(res$path)
    }
  }

  if (length(out) == 1L) out[[1L]] else out
}

#' @rdname ks_get_data
#' @export
ks_get_data_cache_clear <- function() {
  .ks_data_cache$entries <- list()
  invisible(NULL)
}
