test_that("session values are reused after caller bindings are removed", {
  key <- "test/project-a/init"
  withr::defer(ks_session_cache_clear(key))
  source_env <- new.env()
  source_env$input <- 42L
  evalq(result <- ks_session_cache("test/project-a/init", list(adsl = input)), source_env)
  rm(list = ls(source_env), envir = source_env)

  evalq(result <- ks_session_cache("test/project-a/init", stop("forced")), source_env)
  expect_identical(source_env$result, list(adsl = 42L))
})

test_that("NULL is a cached value and refresh replaces it", {
  key <- "test/null"
  withr::defer(ks_session_cache_clear(key))
  expect_null(ks_session_cache(key, NULL))
  expect_null(ks_session_cache(key, stop("forced")))
  expect_identical(ks_session_cache(key, 1L, refresh = TRUE), 1L)
  expect_identical(ks_session_cache(key, stop("forced")), 1L)
})

test_that("failed computations are retryable and failed refresh preserves the value", {
  key <- "test/failure"
  withr::defer(ks_session_cache_clear(key))
  expect_error(ks_session_cache(key, stop("build failed")), "build failed")
  expect_identical(ks_session_cache(key, 1L), 1L)
  expect_error(ks_session_cache(key, stop("refresh failed"), refresh = TRUE), "refresh failed")
  expect_identical(ks_session_cache(key, stop("forced")), 1L)
})

test_that("cycles and clearing an active key are rejected without poisoning the cache", {
  a <- "test/a"
  b <- "test/b"
  withr::defer(ks_session_cache_clear(a))
  withr::defer(ks_session_cache_clear(b))
  expect_error(ks_session_cache(a, ks_session_cache(b, ks_session_cache(a, 0))),
               "already being computed")
  expect_error(ks_session_cache(a, ks_session_cache_clear(a)), "while it is being computed")
  expect_error(ks_session_cache(a, ks_session_cache_clear()), "while a key is being computed")
  expect_identical(ks_session_cache(a, ks_session_cache(b, 2L)), 2L)
  expect_identical(ks_session_cache(b, stop("forced")), 2L)
})

test_that("clear can remove one key or all keys including hidden names", {
  ks_session_cache(".hidden", 1L)
  ks_session_cache("test/other", 2L)
  withr::defer(ks_session_cache_clear())
  expect_invisible(ks_session_cache_clear(".hidden"))
  expect_invisible(ks_session_cache_clear(".hidden"))
  expect_identical(ks_session_cache(".hidden", 3L), 3L)
  expect_identical(ks_session_cache("test/other", stop("forced")), 2L)

  expect_invisible(ks_session_cache_clear())
  expect_identical(ks_session_cache(".hidden", 4L), 4L)
  expect_identical(ks_session_cache("test/other", 5L), 5L)
})

test_that("invalid arguments fail before evaluation", {
  for (key in list(NA_character_, character(), c("a", "b"), "", 1)) {
    expect_error(ks_session_cache(key, stop("forced")), "key.*must be")
    expect_error(ks_session_cache_clear(key), "key.*must be")
  }
  expect_error(ks_session_cache("test/invalid", stop("forced"), refresh = NA), "refresh.*must be")
})
