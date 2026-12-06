test_that("XPT round-trip preserves numerics, strings, labels, formats, dates, datetimes", {
  skip_on_cran()
  df <- data.frame(
    ID  = 1:3,
    X   = c(1.5, 2.5, NA_real_),
    S   = c("a", "bb", "ccc"),
    D   = as.Date(c("2020-01-01", "2021-06-15", "2024-12-31")),
    TS  = as.POSIXct(
      c("2020-01-01 12:00:00", "2021-06-15 03:30:45", "2024-12-31 23:59:59"),
      tz = "UTC"
    ),
    stringsAsFactors = FALSE
  )
  attr(df$X, "label")     <- "A measurement"
  attr(df$S, "label")     <- "A string"
  attr(df$X, "format.sas") <- "F8.2"

  tmp <- tempfile(fileext = ".xpt")
  on.exit(unlink(tmp), add = TRUE)

  ks_write_xpt(df, tmp,
               version = 5L,
               dataset_name = "TEST",
               dataset_label = "Smoke test")
  expect_true(file.exists(tmp))
  expect_gt(file.size(tmp), 240L)

  back <- suppressWarnings(ks_read_xpt(tmp, warn = FALSE))

  expect_s3_class(back, "tbl_df")
  expect_equal(nrow(back), 3L)
  expect_equal(ncol(back), 5L)
  expect_equal(as.numeric(back$ID), c(1, 2, 3))
  expect_equal(as.numeric(back$X), c(1.5, 2.5, NA_real_))
  expect_equal(as.character(back$S), c("a", "bb", "ccc"))
  expect_s3_class(back$D, "Date")
  expect_equal(as.numeric(back$D), as.numeric(df$D))
  expect_s3_class(back$TS, "POSIXct")
  expect_equal(as.numeric(back$TS), as.numeric(df$TS), tolerance = 1e-6)

  # Labels and formats round-tripped
  labs <- ks_xpt_labels(back)
  fmts <- ks_xpt_formats(back)
  expect_equal(unname(labs[["X"]]), "A measurement")
  expect_equal(unname(labs[["S"]]), "A string")
  expect_equal(unname(fmts[["X"]]), "F8.2")
  expect_equal(unname(fmts[["D"]]), "DATE9.")
  expect_equal(unname(fmts[["TS"]]), "DATETIME20.")
})

test_that("convert_dates = FALSE returns raw SAS day numbers", {
  skip_on_cran()
  df <- data.frame(D = as.Date("2020-01-01"))
  tmp <- tempfile(fileext = ".xpt")
  on.exit(unlink(tmp), add = TRUE)
  ks_write_xpt(df, tmp)
  raw <- suppressWarnings(ks_read_xpt(tmp, convert_dates = FALSE, warn = FALSE))
  # 2020-01-01 = 21915 days after 1960-01-01
  expect_equal(as.numeric(raw$D[[1]]), 21915)
})

test_that("ISO-8601 SAS formats are recognized for date conversion (regression)", {
  # Bug: formatPrefix/parseSasFormat scanned leading alpha only, so format
  # names containing digits (E8601DA, B8601DT...) truncated at the first
  # digit and were never recognized -> dates silently stayed numeric.
  # Reproduced against SAS-style headers produced via ks_write_xpt formats.
  skip_on_cran()
  df <- data.frame(
    ADT  = as.Date(c("2020-02-25", "2021-06-15")),
    ADTT = as.POSIXct(c("2020-02-25 08:30:00", "2021-06-15 23:59:59"), tz = "UTC")
  )
  df <- ks_set_formats(df, c(ADT = "E8601DA10.", ADTT = "E8601DT19.3"))
  tmp <- tempfile(fileext = ".xpt")
  on.exit(unlink(tmp), add = TRUE)
  ks_write_xpt(df, tmp)

  back <- suppressWarnings(ks_read_xpt(tmp, convert_dates = TRUE, warn = FALSE))
  expect_s3_class(back$ADT, "Date")
  expect_s3_class(back$ADTT, "POSIXct")
  expect_equal(as.numeric(back$ADT), as.numeric(df$ADT))
  expect_equal(as.numeric(back$ADTT), as.numeric(df$ADTT), tolerance = 1e-6)

  # Header carries the full format name, not the truncated prefix
  fmts <- ks_xpt_formats(back)
  expect_equal(unname(fmts[["ADT"]]), "E8601DA10.")
  expect_equal(unname(fmts[["ADTT"]]), "E8601DT19.3")

  # convert_dates = FALSE still returns raw SAS numbers
  raw <- suppressWarnings(ks_read_xpt(tmp, convert_dates = FALSE, warn = FALSE))
  expect_type(raw$ADT, "double")
  expect_equal(as.numeric(raw$ADT[[1]]), 21970)  # 2020-02-25 as SAS days
})

test_that("ks_set_labels / ks_set_formats / ks_xpt_labels / ks_xpt_formats", {
  df <- data.frame(a = 1:2, b = c("x", "y"), stringsAsFactors = FALSE)
  df <- ks_set_labels(df, c(a = "Var A", b = "Var B"))
  df <- ks_set_formats(df, c(a = "F8.0", b = "$1."))
  expect_equal(unname(ks_xpt_labels(df)[["a"]]), "Var A")
  expect_equal(unname(ks_xpt_labels(df)[["b"]]), "Var B")
  expect_equal(unname(ks_xpt_formats(df)[["a"]]), "F8.0")
  expect_equal(unname(ks_xpt_formats(df)[["b"]]), "$1.")
})

test_that("ks_write_xpt validates version", {
  expect_error(ks_write_xpt(data.frame(a = 1), tempfile(), version = 9L),
               "version")
})

test_that("ks_read_xpt errors on missing file", {
  expect_error(ks_read_xpt(tempfile()), "does not exist")
})

test_that("multi-member XPT extraction works with an unknown core count", {
  local_mocked_bindings(.ks_macos_online_cpus = function() NA_integer_)
  local_mocked_bindings(
    detectCores = function(...) NA_integer_,
    mclapply = function(...) stop("Unexpected parallel extraction"),
    .package = "parallel"
  )
  tmp <- withr::local_tempdir()
  dm_file <- file.path(tmp, "dm.xpt")
  ae_file <- file.path(tmp, "ae.xpt")
  multi_file <- file.path(tmp, "study.xpt")
  ks_write_xpt(data.frame(X = 1), dm_file, version = 8L, dataset_name = "DM")
  ks_write_xpt(data.frame(X = 2), ae_file, version = 8L, dataset_name = "AE")

  dm_bytes <- readBin(dm_file, "raw", file.size(dm_file))
  ae_bytes <- readBin(ae_file, "raw", file.size(ae_file))
  ae_start <- ks_xpt_content(ae_file)$ae[["start"]]
  writeBin(c(dm_bytes, ae_bytes[seq.int(ae_start, length(ae_bytes))]), multi_file)

  out <- file.path(tmp, "out")
  domains <- ks_batch_load_from_single_xpt(multi_file, "save", "rds", out)
  expect_named(domains, c("dm", "ae"))
  expect_equal(as.numeric(domains$dm$X), 1)
  expect_equal(as.numeric(domains$ae$X), 2)
  expect_identical(readRDS(file.path(out, "dm.rds")), domains$dm)
  expect_identical(readRDS(file.path(out, "ae.rds")), domains$ae)
})

test_that("V8 (long-name) format round-trips", {
  skip_on_cran()
  df <- data.frame(
    LongVariableName = c(1.0, 2.0, 3.0),
    Another_Long_Col = c("alpha", "beta", "gamma"),
    stringsAsFactors = FALSE
  )
  attr(df$LongVariableName, "label") <- "A label that is fairly long indeed"
  tmp <- tempfile(fileext = ".xpt")
  on.exit(unlink(tmp), add = TRUE)
  ks_write_xpt(df, tmp, version = 8L, dataset_name = "LONGNAMETEST")
  back <- suppressWarnings(ks_read_xpt(tmp, warn = FALSE))
  expect_equal(names(back), names(df))
  expect_equal(as.numeric(back$LongVariableName), as.numeric(df$LongVariableName))
  expect_equal(as.character(back$Another_Long_Col), as.character(df$Another_Long_Col))
  expect_equal(unname(ks_xpt_labels(back)[["LongVariableName"]]),
               "A label that is fairly long indeed")
})
