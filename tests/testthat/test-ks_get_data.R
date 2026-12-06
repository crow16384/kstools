test_that("ks_get_data returns a tibble for a single domain", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(USUBJID = c("01", "02"), AGE = c(30L, 40L)),
          file.path(tmp, "dm.rds"))

  out <- ks_get_data(dm, path = tmp)

  expect_s3_class(out, "tbl_df")
  expect_false(is.list(out) && !is.data.frame(out))
  expect_equal(nrow(out), 2L)
  expect_named(out, c("USUBJID", "AGE"))
})

test_that("ks_get_data returns a named list for multiple domains", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(x = 1:2), file.path(tmp, "dm.rds"))
  saveRDS(data.frame(y = 1:3), file.path(tmp, "ae.rds"))

  out <- ks_get_data(dm, ae, path = tmp)

  expect_type(out, "list")
  expect_named(out, c("dm", "ae"))
  expect_s3_class(out$dm, "tbl_df")
  expect_equal(nrow(out$dm), 2L)
  expect_equal(nrow(out$ae), 3L)
})

test_that("ks_get_data lookup is case-insensitive (stem)", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(x = 1:2), file.path(tmp, "dm.rds"))

  a <- ks_get_data(dm, path = tmp)
  b <- ks_get_data(DM, path = tmp)
  c1 <- ks_get_data("Dm", path = tmp)

  expect_identical(a, b)
  expect_identical(a, c1)
})

test_that("ks_get_data lookup is case-insensitive (extension)", {
  tmp <- withr::local_tempdir()
  file_rds <- file.path(tmp, "dm.RDS")
  saveRDS(data.frame(x = 1:2), file_rds)

  out <- ks_get_data(dm, path = tmp)
  expect_s3_class(out, "tbl_df")
  expect_equal(nrow(out), 2L)
})

test_that("ks_get_data errors by default on case-duplicate filenames", {
  tmp <- withr::local_tempdir()
  withr::local_options(kstools.get_data.case = NULL)
  withr::defer(ks_get_data_cache_clear())
  saveRDS(data.frame(tag = "lower"), file.path(tmp, "dm.rds"))
  expect_equal(ks_get_data(dm, path = tmp, cache = TRUE)$tag, "lower")

  saveRDS(data.frame(tag = "upper"), file.path(tmp, "DM.rds"))
  skip_if(length(list.files(tmp)) < 2L,
          "case-insensitive filesystem cannot hold both dm.rds and DM.rds")

  expect_error(ks_get_data(dm, path = tmp), "[Mm]ultiple files")
  expect_error(ks_get_data(dm, path = tmp, cache = TRUE), "[Mm]ultiple files")
})

test_that("ks_get_data resolves case-duplicates with `lower` / `upper`", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(tag = "lower"), file.path(tmp, "dm.rds"))
  saveRDS(data.frame(tag = "upper"), file.path(tmp, "DM.rds"))
  skip_if(length(list.files(tmp)) < 2L,
          "case-insensitive filesystem cannot hold both dm.rds and DM.rds")

  withr::local_options(kstools.get_data.case = "lower")
  expect_equal(ks_get_data(dm, path = tmp)$tag, "lower")

  withr::local_options(kstools.get_data.case = "upper")
  expect_equal(ks_get_data(dm, path = tmp)$tag, "upper")
})

test_that("ks_get_data `first` picks alphabetical first on ambiguity", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(tag = "lower"), file.path(tmp, "dm.rds"))
  saveRDS(data.frame(tag = "upper"), file.path(tmp, "DM.rds"))
  skip_if(length(list.files(tmp)) < 2L,
          "case-insensitive filesystem cannot hold both dm.rds and DM.rds")

  withr::local_options(kstools.get_data.case = "first")
  got <- ks_get_data(dm, path = tmp)$tag
  expected <- readRDS(file.path(tmp, sort(c("DM.rds", "dm.rds"))[1L]))$tag
  expect_equal(got, expected)
})

test_that("ks_get_data validates kstools.get_data.case", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(x = 1), file.path(tmp, "dm.rds"))

  withr::local_options(kstools.get_data.case = "nonsense")
  expect_error(ks_get_data(dm, path = tmp), "kstools.get_data.case")
})

test_that("ks_get_data does not touch .GlobalEnv", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(x = 1:2), file.path(tmp, "zz_kstest_dm.rds"))

  if (exists("zz_kstest_dm", envir = globalenv()))
    rm("zz_kstest_dm", envir = globalenv())

  out <- ks_get_data(zz_kstest_dm, path = tmp)

  expect_s3_class(out, "tbl_df")
  expect_false(exists("zz_kstest_dm", envir = globalenv(), inherits = FALSE))
})

test_that("ks_get_data errors on missing directory / file", {
  tmp <- withr::local_tempdir()
  saveRDS(data.frame(x = 1), file.path(tmp, "dm.rds"))

  expect_error(ks_get_data(dm, path = "/no/such/path"), "[Dd]irectory")
  expect_error(ks_get_data(xx, path = tmp), "xx")
})

test_that("plain CSV is read in both CSV modes with literal number signs", {
  tmp <- withr::local_tempdir()
  file <- file.path(tmp, "dm.csv")
  writeLines(c("#ID,NOTE", "1,A#1", "2,#B"), file)

  expected <- data.frame(X.ID = 1:2, NOTE = c("A#1", "#B"))
  expect_identical(read.csv3(file), expected)
  expect_identical(read.csv3(file, with_length = TRUE), expected)
  expect_identical(ks_get_data(dm, path = tmp, type = "csv"), tibble::as_tibble(expected))
  expect_identical(ks_get_data(dm, path = tmp, type = "csvks"), tibble::as_tibble(expected))
})

test_that("a dollar sign in a plain CSV header does not start KeyStat metadata", {
  tmp <- withr::local_tempdir()
  file <- file.path(tmp, "dm.csv")
  for (header in c("#ID$USD", "#ID$numeric")) {
    writeLines(c(header, "1", "2"), file)
    expected <- utils::read.csv(file)

    expect_identical(read.csv3(file), expected)
    expect_identical(read.csv3(file, with_length = TRUE), expected)
    expect_identical(ks_get_data(dm, path = tmp, type = "csv"), tibble::as_tibble(expected))
    expect_identical(ks_get_data(dm, path = tmp, type = "csvks"), tibble::as_tibble(expected))
  }
})

test_that("KeyStat CSV preserves declared types and labels", {
  tmp <- withr::local_tempdir()
  file <- file.path(tmp, "dm.csv")
  writeLines(c(
    "#USUBJID$character(7)$Subject identifier",
    "#AGE$numeric$Age in years",
    "USUBJID,AGE",
    "0000001,45"
  ), file)

  direct <- read.csv3(file, with_length = TRUE)
  domain <- ks_get_data(dm, path = tmp, type = "csvks")
  expect_identical(as.character(direct$USUBJID), "0000001")
  expect_identical(as.numeric(direct$AGE), 45)
  expect_identical(attr(direct$USUBJID, "label"), "Subject identifier")
  expect_identical(attr(direct$AGE, "label"), "Age in years")
  expect_identical(domain, tibble::as_tibble(direct))
})

test_that("ks_get_data caches individual files and keeps reader modes and paths separate", {
  withr::local_options(kstools.get_data.cache = NULL)
  withr::defer(ks_get_data_cache_clear())
  tmp <- withr::local_tempdir()
  other <- withr::local_tempdir()
  writeLines(c("x", "001"), file.path(tmp, "DM.csv"))
  writeLines(c("x", "2"), file.path(tmp, "ae.csv"))
  writeLines(c("x", "3"), file.path(other, "dm.csv"))

  reads <- 0L
  local_mocked_bindings(read.csv3 = function(file, with_length) {
    reads <<- reads + 1L
    utils::read.csv(file, colClasses = if (with_length) "character" else "integer")
  })

  ks_get_data(dm, path = tmp)
  ks_get_data(dm, path = tmp)
  expect_identical(reads, 2L)

  withr::local_options(kstools.get_data.cache = TRUE)
  domains <- ks_get_data(dm, ae, path = tmp)
  expect_named(domains, c("dm", "ae"))
  expect_identical(ks_get_data(DM, path = file.path(tmp, ".")), domains$dm)
  expect_identical(reads, 4L)

  expect_equal(ks_get_data(dm, path = other)$x, 3)
  expect_identical(ks_get_data(dm, path = tmp, type = "csvks")$x, "001")
  expect_identical(ks_get_data(dm, path = tmp, type = "csv"), domains$dm)
  expect_identical(reads, 6L)
})

test_that("ks_get_data refreshes changed files and supports bypass and clearing", {
  withr::local_options(kstools.get_data.cache = TRUE)
  withr::defer(ks_get_data_cache_clear())
  tmp <- withr::local_tempdir()
  file <- file.path(tmp, "dm.csv")
  writeLines(c("#x$integer$Label", "x", "1"), file)

  read_csv <- read.csv3
  reads <- 0L
  local_mocked_bindings(read.csv3 = function(...) {
    reads <<- reads + 1L
    read_csv(...)
  })

  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 1L)
  writeLines(c("#x$integer$Label", "x", "22"), file)
  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 22L)
  Sys.setFileTime(file, file.info(file)$mtime - 60)
  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 22L)
  expect_identical(reads, 3L)

  ks_get_data(dm, path = tmp, cache = FALSE)
  ks_get_data(dm, path = tmp)
  expect_identical(reads, 4L)
  ks_get_data(dm, path = tmp, refresh = TRUE)
  ks_get_data(dm, path = tmp)
  expect_identical(reads, 5L)

  ks_get_data_cache_clear()
  ks_get_data(dm, path = tmp)
  expect_identical(reads, 6L)
  unlink(file)
  expect_error(ks_get_data(dm, path = tmp), "No file found")
})

test_that("ks_get_data skips cache writes after warnings, errors and file changes during reads", {
  withr::local_options(kstools.get_data.cache = TRUE)
  withr::defer(ks_get_data_cache_clear())
  tmp <- withr::local_tempdir()
  writeLines(c("#x$integer$Label", "x", "1"), file.path(tmp, "dm.csv"))

  read_csv <- read.csv3
  reads <- 0L
  local_mocked_bindings(read.csv3 = function(file, with_length) {
    reads <<- reads + 1L
    value <- read_csv(file, with_length)
    if (reads == 1L) warning("reader warning")
    if (reads == 2L) stop("reader error")
    if (reads == 3L) writeLines(c("#x$integer$Label", "x", "444"), file)
    value
  })

  expect_warning(ks_get_data(dm, path = tmp), "reader warning")
  expect_error(ks_get_data(dm, path = tmp), "reader error")
  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 1L)
  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 444L)
  expect_identical(as.integer(ks_get_data(dm, path = tmp)$x), 444L)
  expect_identical(reads, 4L)
})

test_that("ks_get_data evicts the least recently used dataset and skips oversized data", {
  small <- tibble::tibble(x = 1L)
  withr::local_options(
    kstools.get_data.cache = TRUE,
    kstools.get_data.cache.max_bytes = 2 * as.numeric(utils::object.size(small))
  )
  withr::defer(ks_get_data_cache_clear())
  tmp <- withr::local_tempdir()
  file.create(file.path(tmp, paste0(c("dm", "ae", "lb", "vs"), ".csv")))

  reads <- character()
  local_mocked_bindings(read.csv3 = function(file, with_length) {
    domain <- basename(file)
    reads <<- c(reads, domain)
    if (domain == "vs.csv") tibble::tibble(x = rep(1L, 4096L)) else small
  })

  ks_get_data(dm, ae, path = tmp)
  ks_get_data(dm, path = tmp)
  ks_get_data(lb, path = tmp)
  ks_get_data(dm, path = tmp)
  ks_get_data(ae, path = tmp)
  expect_equal(nrow(ks_get_data(vs, path = tmp)), 4096L)
  ks_get_data(vs, path = tmp)
  expect_identical(reads, c("dm.csv", "ae.csv", "lb.csv", "ae.csv", "vs.csv", "vs.csv"))
})

test_that("ks_get_data keeps internal and haven XPT results separate", {
  skip_if_not_installed("haven")
  withr::local_options(kstools.get_data.cache = TRUE)
  withr::defer(ks_get_data_cache_clear())
  tmp <- withr::local_tempdir()
  haven::write_xpt(data.frame(x = 1), file.path(tmp, "dm.xpt"))

  members <- list(first = tibble::tibble(x = 2), second = tibble::tibble(x = 3))
  reads <- 0L
  local_mocked_bindings(ks_read_xpt = function(file) {
    reads <<- reads + 1L
    members
  })

  haven_data <- ks_get_data(dm, path = tmp, xpt_reader = "haven")
  expect_equal(as.numeric(haven_data$x), 1)
  expect_identical(ks_get_data(dm, path = tmp, xpt_reader = "internal"), members)
  expect_identical(ks_get_data(DM, path = tmp, xpt_reader = "internal"), members)
  expect_identical(reads, 1L)
  expect_identical(ks_get_data(DM, path = tmp, xpt_reader = "haven"), haven_data)
})
