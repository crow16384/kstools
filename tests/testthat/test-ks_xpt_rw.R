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

xpt_test_header <- function(bytes, name) {
  header <- sprintf("HEADER RECORD*******%-8sHEADER RECORD!!!!!!!", name)
  grepRaw(header, bytes, fixed = TRUE)
}

test_that("V5 decodes numbers stored in 3 to 8 bytes", {
  file <- withr::local_tempfile(fileext = ".xpt")
  x <- data.frame(X = c(1, -2.5, 0, NA_real_))
  ks_write_xpt(x, file)
  bytes <- readBin(file, "raw", file.size(file))
  namestr <- xpt_test_header(bytes, "NAMESTR") + 80L
  obs <- xpt_test_header(bytes, "OBS")
  cells <- matrix(bytes[obs + 80L + seq_len(8L * nrow(x)) - 1L], nrow = 8L)
  for (width in 3:8) {
    bytes[namestr + 5L] <- as.raw(width)
    padding <- (80L - (width * nrow(x)) %% 80L) %% 80L
    data <- c(as.vector(cells[seq_len(width), ]), rep(as.raw(32), padding))
    writeBin(c(bytes[seq_len(obs + 79L)], data), file)
    expect_identical(ks_read_xpt(file)$X, x$X)
  }
})

test_that("OBSV8 counts preserve blank rows and distinguish explicit zero", {
  file <- withr::local_tempfile(fileext = ".xpt")
  x <- data.frame(TXT = c("Headache", "", "Nausea", ""))
  datasets <- list(
    x,
    data.frame(LongTextColumn = rep("", 4L)),
    data.frame(TXT = character()),
    data.frame(TXT = rep("x", 100001L))
  )
  for (dataset in datasets) {
    ks_write_xpt(dataset, file, version = 8L, dataset_name = "ROWS")
    expect_identical(ks_read_xpt(file)[[1L]], dataset[[1L]])
  }
  ks_write_xpt(x, file, version = 8L, formats = c(TXT = "$CHAR8."))
  bytes <- readBin(file, "raw", file.size(file))
  expect_gt(xpt_test_header(bytes, "LABELV9"), 0L)
  expect_identical(as.character(ks_read_xpt(file)$TXT), x$TXT)

  obs <- xpt_test_header(bytes, "OBSV8")
  counter <- obs + 48:79
  bytes[counter] <- charToRaw("    0    0    0    0    0    0  ")
  writeBin(bytes, file)
  expect_identical(as.character(ks_read_xpt(file)$TXT), x$TXT[1:3])
  bytes[counter] <- charToRaw(sprintf("%15d%17s", 10000L, ""))
  writeBin(bytes, file)
  expect_error(ks_read_xpt(file), "OBSV8 observation count exceeds")
  bytes[counter] <- charToRaw(sprintf("%15d%17s", 1L, ""))
  writeBin(bytes, file)
  expect_error(ks_read_xpt(file), "OBSV8 observation count does not match")
})

test_that("V8 blank rows survive exchanges with haven", {
  skip_if_not_installed("haven")
  file <- withr::local_tempfile(fileext = ".xpt")
  for (x in list(c("Headache", "", "Nausea", ""), rep("", 4L), character(),
                 rep_len(c("x", ""), 100002L))) {
    data <- data.frame(TXT = x)
    haven::write_xpt(data, file, version = 8L, name = "ROWS")
    expect_identical(ks_read_xpt(file)$TXT, x)
    ks_write_xpt(data, file, version = 8L, dataset_name = "ROWS")
    expect_identical(as.character(haven::read_xpt(file)$TXT), x)
  }
})

test_that("SAS special missing codes survive exchanges with haven", {
  skip_if_not_installed("haven")
  file <- withr::local_tempfile(fileext = ".xpt")
  x <- data.frame(X = c(2.5, haven::tagged_na("a"), haven::tagged_na("z"),
                        haven::tagged_na("_"), NA_real_, NaN))
  expected <- c(NA_character_, "a", "z", "_", NA_character_, NA_character_)
  for (version in c(5L, 8L)) {
    haven::write_xpt(x, file, version = version, name = "TAGS")
    from_haven <- haven::read_xpt(file)
    from_kstools <- ks_read_xpt(file)
    expect_identical(attr(from_kstools$X, "sas.missing.tag"), c("", "A", "Z", "_", "", ""))
    for (input in list(x, from_haven, from_kstools)) {
      ks_write_xpt(input, file, version = version)
      actual <- haven::read_xpt(file)$X
      expect_identical(haven::na_tag(actual), expected)
      expect_identical(actual[1L], 2.5)
    }
  }
})

test_that("invalid special missing tags preserve the destination", {
  file <- withr::local_tempfile(fileext = ".xpt")
  original <- charToRaw("original file")
  writeBin(original, file)
  x <- data.frame(X = c(1L, NA_integer_))
  attr(x$X, "sas.missing.tag") <- c("A", "")
  expect_error(ks_write_xpt(x, file), "column 'X', row 1")
  attr(x$X, "sas.missing.tag") <- "A"
  expect_error(ks_write_xpt(x, file), "one character entry per numeric row")
  attr(x$X, "sas.missing.tag") <- c("", "1")
  expect_error(ks_write_xpt(x, file), "column 'X', row 2")
  attr(x$X, "sas.missing.tag") <- c(NA_character_, "z")
  valid <- withr::local_tempfile(fileext = ".xpt")
  ks_write_xpt(x, valid)
  expect_identical(attr(ks_read_xpt(valid)$X, "sas.missing.tag"), c("", "Z"))
  expect_identical(readBin(file, "raw", length(original)), original)

  skip_if_not_installed("haven")
  x$X <- c(1, haven::tagged_na("a"))
  attr(x$X, "sas.missing.tag") <- c("", "Z")
  expect_error(ks_write_xpt(x, file), "Conflicting SAS missing tags in column 'X', row 2")
  x$X <- c(1, haven::tagged_na("1"))
  expect_error(ks_write_xpt(x, file), "Invalid SAS missing tag in column 'X', row 2")
  expect_identical(readBin(file, "raw", length(original)), original)
})

test_that("a replacement XPT retains the destination's file permissions", {
  skip_on_os("windows")
  file <- withr::local_tempfile(fileext = ".xpt")
  ks_write_xpt(data.frame(X = 1), file)
  Sys.chmod(file, "0600")
  ks_write_xpt(data.frame(X = 2), file)
  expect_equal(as.character(file.info(file)$mode), "600")
  expect_identical(ks_read_xpt(file)$X, 2)
})

test_that("multi-member reading reports a corrupt member and preserves valid empty members", {
  file <- withr::local_tempfile(fileext = ".xpt")
  for (version in c(5L, 8L)) {
    ks_write_xpt(data.frame(X = 1), file, version, dataset_name = "DM", dataset_label = "Subjects")
    dm <- readBin(file, "raw", file.size(file))
    expect_identical(attr(ks_read_xpt(file), "label"), "Subjects")
    ks_write_xpt(data.frame(X = numeric()), file, version, dataset_name = "AE", dataset_label = "Events")
    ae <- readBin(file, "raw", file.size(file))
    member <- xpt_test_header(ae, if (version == 8L) "MEMBV8" else "MEMBER")
    writeBin(c(dm, ae[seq.int(member, length(ae))]), file)
    actual <- ks_read_xpt(file)
    expect_named(actual, c("DM", "AE"))
    expect_identical(actual$DM$X, 1)
    expect_identical(actual$AE$X, numeric())
    expect_identical(attr(actual$DM, "label"), "Subjects")
    expect_identical(attr(actual$AE, "label"), "Events")

    namestr <- xpt_test_header(ae, if (version == 8L) "NAMSTV8" else "NAMESTR") + 80L
    ae[namestr + 5L] <- as.raw(9L)
    writeBin(c(dm, ae[seq.int(member, length(ae))]), file)
    expect_error(ks_read_xpt(file, warn = FALSE),
                 "member 2 \\(AE\\) at byte offset [0-9]+: .*storageWidth=9")
  }
})
