test_that("snapshots live on disk for the session and restore R attributes", {
  key <- basename(tempfile("kstools-test-", tmpdir = tempdir()))
  x <- data.frame(date = as.Date(c("2026-01-01", NA)), group = factor(c("A", NA)))
  attr(x$group, "label") <- "Study group"
  expected <- x
  path <- ks_cache_save(x, key)
  withr::defer(unlink(path))
  rm(x)

  expect_identical(dirname(path), file.path(tempdir(), "kstools-object-cache"))
  expect_true(file.exists(path))
  restored <- ks_cache_restore(key)
  expect_identical(restored, expected)
  expect_identical(ks_cache_restore(key), expected)
  expect_invisible(ks_cache_remove(key))
  expect_false(file.exists(path))
  expect_identical(restored, expected)
})

test_that("listing reports metadata without reading entries", {
  dir <- file.path(withr::local_tempdir(), "cache")
  local_mocked_bindings(.ks_cache_dir = function() dir)

  listing <- ks_cache_list()
  expect_identical(names(listing), c("key", "bytes", "modified"))
  expect_equal(nrow(listing), 0L)
  expect_s3_class(listing$modified, "POSIXct")
  expect_error(ks_cache_restore("missing"), "No cache entry for key.*missing")
  expect_error(ks_cache_remove("missing"), "No cache entry for key.*missing")
  expect_false(dir.exists(dir))

  path <- ks_cache_save(NULL, "empty")
  expect_null(ks_cache_restore("empty"))
  writeLines("not an RDS file", file.path(dir, "broken.rds"))
  file.create(file.path(dir, ".write-abandoned"))
  dir.create(file.path(dir, "folder.rds"))
  expect_error(ks_cache_restore("broken"), "Cannot read cache entry.*broken")
  listing <- ks_cache_list()
  expect_setequal(listing$key, c("broken", "empty"))
  expect_equal(listing$bytes[listing$key == "empty"], file.info(path)$size)
  ks_cache_remove("broken")
  expect_identical(ks_cache_list()$key, "empty")
})

test_that("duplicate keys require an explicit overwrite", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(.ks_cache_dir = function() dir)

  expect_invisible(ks_cache_save(1L, "answer"))
  expect_error(ks_cache_save(42L, "answer"), "already exists")
  expect_identical(ks_cache_restore("answer"), 1L)
  ks_cache_save(42L, "answer", overwrite = TRUE)
  expect_identical(ks_cache_restore("answer"), 42L)
})

test_that("failed writes preserve the snapshot and clean up staging files", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(.ks_cache_dir = function() dir)
  ks_cache_save(1L, "answer")
  local_mocked_bindings(.ks_cache_write_rds = function(x, path) {
    writeLines("partial file", path)
    warning("write failed")
  })

  expect_error(ks_cache_save(42L, "answer", overwrite = TRUE), "Cannot write cache entry")
  expect_identical(ks_cache_restore("answer"), 1L)
  expect_identical(list.files(dir, all.files = TRUE, no.. = TRUE), "answer.rds")
})

test_that("invalid keys and overwrite values are rejected", {
  dir <- file.path(withr::local_tempdir(), "cache")
  local_mocked_bindings(.ks_cache_dir = function() dir)

  for (key in list(NULL, 1, NA_character_, character(), c("a", "b"), "",
                   "../x", "a/b", "a\\b", "a.rds", "a\n", "_a", "A", "aux", "com1")) {
    expect_error(ks_cache_save(1, key), "key.*must be")
    expect_error(ks_cache_restore(key), "key.*must be")
    expect_error(ks_cache_remove(key), "key.*must be")
  }
  expect_error(ks_cache_save(1, "valid", overwrite = NA), "overwrite.*must be")
  expect_false(dir.exists(dir))
})
