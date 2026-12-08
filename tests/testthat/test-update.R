local_profile <- function(env = parent.frame()) {
  path <- file.path(withr::local_tempdir(.local_envir = env), ".Rprofile")
  withr::local_envvar(R_PROFILE_USER = path, .local_envir = env)
  path
}

quietly <- function(expr) {
  cli::cli_fmt(res <- expr)
  res
}

# Compare paths with "/" separators on every platform (Windows can return
# either "\\" or "/").
norm_sep <- function(path) {
  gsub("\\\\", "/", path)
}

block_text <- function() {
  paste(tidyvisor:::tv_update_block(), collapse = "\n")
}

test_that("tv_rprofile_path() follows R_PROFILE_USER, then ~/.Rprofile", {
  withr::local_envvar(R_PROFILE_USER = "/some/where/.Rprofile")
  expect_identical(norm_sep(tidyvisor:::tv_rprofile_path()), "/some/where/.Rprofile")
  withr::local_envvar(R_PROFILE_USER = "")
  expect_identical(
    norm_sep(tidyvisor:::tv_rprofile_path()),
    norm_sep(path.expand(file.path("~", ".Rprofile")))
  )
})

test_that("the block uses the exact marker comments", {
  block <- tidyvisor:::tv_update_block()
  expect_identical(block[1], "# >>> tidyvisor automatic package updates >>>")
  expect_identical(block[length(block)], "# <<< tidyvisor automatic package updates <<<")
  expect_true(any(grepl("update.packages(ask = FALSE, checkBuilt = TRUE)", block, fixed = TRUE)))
})

test_that("tv_path_in_tempdir() accepts tempdir paths only", {
  expect_true(tidyvisor:::tv_path_in_tempdir(file.path(tempdir(), "a", ".Rprofile")))
  expect_true(tidyvisor:::tv_path_in_tempdir(file.path(tempdir(), ".Rprofile")))
  expect_false(tidyvisor:::tv_path_in_tempdir(file.path(dirname(tempdir()), ".Rprofile")))
  expect_false(tidyvisor:::tv_path_in_tempdir(paste0(tempdir(), "x/.Rprofile")))
  expect_false(tidyvisor:::tv_path_in_tempdir(file.path(dirname(tempdir()), "a", ".Rprofile")))
})

test_that("tv_path_in_tempdir() works when the directory does not exist", {
  missing <- file.path(tempdir(), "tv-no-such-dir", "deeper")
  expect_false(dir.exists(missing))
  expect_true(tidyvisor:::tv_path_in_tempdir(file.path(missing, ".Rprofile")))
  # Mixed separators, as Windows users may type them.
  mixed <- paste0(tempdir(), "\\tv-no-such-dir/.Rprofile")
  if (.Platform$OS.type == "windows") {
    expect_true(tidyvisor:::tv_path_in_tempdir(mixed))
  }
  # ".." must not escape tempdir(), even through a missing directory.
  expect_false(tidyvisor:::tv_path_in_tempdir(
    file.path(tempdir(), "tv-no-such-dir", "..", "..", ".Rprofile")
  ))
  expect_true(tidyvisor:::tv_path_in_tempdir(
    file.path(tempdir(), "tv-no-such-dir", "..", "b", ".Rprofile")
  ))
  expect_false(tidyvisor:::tv_path_in_tempdir(
    paste0(tempdir(), "x", "/tv-no-such-dir/.Rprofile")
  ))
})

test_that("tv_normalize_path() uses / and matches normalizePath() for existing paths", {
  tmp <- tidyvisor:::tv_normalize_path(tempdir())
  expect_false(grepl("\\\\", tmp))
  expect_identical(tmp, norm_sep(normalizePath(tempdir(), winslash = "/")))
  expect_identical(
    tidyvisor:::tv_normalize_path(file.path(tempdir(), "tv-no-such-dir", "x")),
    paste0(tmp, "/tv-no-such-dir/x")
  )
})

test_that("tv_path_in_tempdir() ignores letter case on Windows", {
  skip_on_os(c("mac", "linux", "solaris"))
  expect_true(tidyvisor:::tv_path_in_tempdir(file.path(toupper(tempdir()), "a", ".Rprofile")))
  expect_true(tidyvisor:::tv_path_in_tempdir(file.path(tolower(tempdir()), "a", ".Rprofile")))
})

test_that("auto = TRUE adds the block to a new profile", {
  path <- local_profile()
  changed <- quietly(tv_update(auto = TRUE))
  expect_true(changed)
  expect_true(file.exists(path))
  expect_identical(readLines(path), tidyvisor:::tv_update_block())
})

test_that("auto = TRUE is idempotent", {
  path <- local_profile()
  quietly(tv_update(auto = TRUE))
  first <- readLines(path)
  msg <- cli::ansi_strip(cli::cli_fmt(changed <- tv_update(auto = TRUE)))
  expect_false(changed)
  expect_match(paste(msg, collapse = " "), "already set up")
  expect_identical(readLines(path), first)
  expect_identical(
    sum(readLines(path) == "# >>> tidyvisor automatic package updates >>>"),
    1L
  )
})

test_that("existing profile content is kept, and the block is removed cleanly", {
  path <- local_profile()
  writeLines(c("options(digits = 4)", "# my settings"), path)
  original <- readLines(path)

  quietly(tv_update(auto = TRUE))
  lines <- readLines(path)
  expect_identical(lines[1:2], original)
  expect_identical(lines[3], "")
  expect_identical(lines[-(1:3)], tidyvisor:::tv_update_block())

  expect_true(quietly(tv_update(auto = FALSE)))
  expect_identical(readLines(path), original)
})

test_that("tv_update_off() removes the block and keeps other content", {
  path <- local_profile()
  writeLines("library(stats)", path)
  quietly(tv_update(auto = TRUE))
  cat("x <- 1\n", file = path, append = TRUE)

  expect_true(quietly(tv_update_off()))
  expect_identical(readLines(path), c("library(stats)", "x <- 1"))
})

test_that("the block starts on a new line when the file has no final newline", {
  path <- local_profile()
  cat("options(digits = 4)", file = path)
  quietly(tv_update(auto = TRUE))
  lines <- readLines(path)
  expect_identical(lines[1], "options(digits = 4)")
  expect_identical(lines[2], "")
  expect_identical(lines[3], "# >>> tidyvisor automatic package updates >>>")

  quietly(tv_update(auto = FALSE))
  expect_identical(readLines(path), "options(digits = 4)")
})

test_that("removing the only content leaves an empty file", {
  path <- local_profile()
  quietly(tv_update(auto = TRUE))
  quietly(tv_update(auto = FALSE))
  expect_true(file.exists(path))
  expect_identical(file.size(path), 0)
})

test_that("auto = FALSE with no block changes nothing", {
  path <- local_profile()
  writeLines("options(digits = 4)", path)
  before <- readBin(path, "raw", file.size(path))
  msg <- cli::ansi_strip(cli::cli_fmt(changed <- tv_update(auto = FALSE)))
  expect_false(changed)
  expect_match(paste(msg, collapse = " "), "No tidyvisor automatic update block")
  expect_identical(readBin(path, "raw", file.size(path)), before)

  path2 <- file.path(dirname(path), "missing", ".Rprofile")
  withr::local_envvar(R_PROFILE_USER = path2)
  expect_false(quietly(tv_update_off()))
  expect_false(file.exists(path2))
})

test_that("non-interactive sessions never write outside tempdir()", {
  path <- local_profile()
  writeLines("options(digits = 4)", path)
  local_mocked_bindings(tv_path_in_tempdir = function(path) FALSE)

  msg <- cli::ansi_strip(cli::cli_fmt(changed <- tv_update(auto = TRUE)))
  expect_false(changed)
  txt <- paste(msg, collapse = "\n")
  expect_match(txt, "interactive R session")
  expect_match(txt, "# >>> tidyvisor automatic package updates >>>", fixed = TRUE)
  expect_identical(readLines(path), "options(digits = 4)")

  # ask = TRUE does not help: there is no one to ask.
  expect_false(quietly(tv_update(auto = TRUE, ask = TRUE)))
  expect_identical(readLines(path), "options(digits = 4)")
})

test_that("non-interactive removal outside tempdir() changes nothing", {
  path <- local_profile()
  quietly(tv_update(auto = TRUE))
  before <- readLines(path)
  local_mocked_bindings(tv_path_in_tempdir = function(path) FALSE)
  msg <- cli::ansi_strip(cli::cli_fmt(changed <- tv_update_off()))
  expect_false(changed)
  expect_match(paste(msg, collapse = " "), "interactive R session")
  expect_identical(readLines(path), before)
})

test_that("interactive sessions ask first and respect the answer", {
  path <- local_profile()
  asked <- 0L
  answer <- FALSE
  local_mocked_bindings(
    tv_is_interactive = function() TRUE,
    tv_ask_yes_no = function(question) {
      asked <<- asked + 1L
      answer
    }
  )

  expect_false(quietly(tv_update(auto = TRUE, ask = TRUE)))
  expect_identical(asked, 1L)
  expect_false(file.exists(path))

  answer <- TRUE
  expect_true(quietly(tv_update(auto = TRUE, ask = TRUE)))
  expect_identical(asked, 2L)
  expect_identical(readLines(path), tidyvisor:::tv_update_block())

  expect_true(quietly(tv_update(auto = FALSE, ask = FALSE)))
  expect_identical(asked, 2L)
})

test_that("tv_update() validates its arguments", {
  expect_error(tv_update(auto = "yes"), "auto")
  expect_error(tv_update(auto = NA), "auto")
  expect_error(tv_update(repos = character()), "repos")
  expect_error(tv_update(repos = NA_character_), "repos")
  expect_error(tv_update(ask = NA), "ask")
  expect_error(tv_update_off(ask = "no"), "ask")
})

test_that("updating now reports the updated packages", {
  versions <- c(cli = "3.6.0", rlang = "1.1.0", tibble = "3.2.0")
  called_with <- NULL
  local_mocked_bindings(
    tv_installed_versions = function() versions,
    tv_update_packages = function(repos) {
      called_with <<- repos
      versions[["cli"]] <<- "3.6.3"
      versions[["tibble"]] <<- "3.2.1"
      invisible(NULL)
    },
    tv_old_packages = function(repos) stop("should not be called")
  )

  msg <- cli::ansi_strip(cli::cli_fmt(res <- tv_update(repos = "https://example.org")))
  expect_identical(called_with, "https://example.org")
  expect_s3_class(res, "tbl_df")
  expect_named(res, c("package", "old", "new"))
  expect_identical(res$package, c("cli", "tibble"))
  expect_identical(res$old, c("3.6.0", "3.2.0"))
  expect_identical(res$new, c("3.6.3", "3.2.1"))
  txt <- paste(msg, collapse = "\n")
  expect_match(txt, "Updated 2 packages")
  expect_match(txt, "cli 3.6.0 -> 3.6.3", fixed = TRUE)
})

test_that("updating now says when everything is up to date", {
  local_mocked_bindings(
    tv_installed_versions = function() c(cli = "3.6.3"),
    tv_update_packages = function(repos) invisible(NULL)
  )
  msg <- cli::ansi_strip(cli::cli_fmt(res <- tv_update()))
  expect_identical(nrow(res), 0L)
  expect_named(res, c("package", "old", "new"))
  expect_match(paste(msg, collapse = " "), "All packages are up to date")
})

test_that("locked DLLs give a clear restart message and list the packages", {
  versions <- c(cli = "3.6.0", Rcpp = "1.0.10", rlang = "1.1.0")
  local_mocked_bindings(
    tv_installed_versions = function() versions,
    tv_update_packages = function(repos) {
      versions[["rlang"]] <<- "1.1.4"
      warning(
        "cannot remove prior installation of package 'Rcpp'",
        call. = FALSE
      )
      warning("problem copying cli.dll: Permission denied", call. = FALSE)
      invisible(NULL)
    },
    tv_old_packages = function(repos) c("cli", "Rcpp")
  )

  msg <- cli::ansi_strip(cli::cli_fmt(res <- tv_update()))
  txt <- paste(msg, collapse = "\n")
  expect_identical(res$package, "rlang")
  expect_match(txt, "2 packages could not be updated")
  expect_match(txt, "cli")
  expect_match(txt, "Rcpp")
  expect_match(txt, "restart R")
  expect_match(txt, "tv_update()", fixed = TRUE)
})

test_that("an error during the update is caught", {
  local_mocked_bindings(
    tv_installed_versions = function() c(cli = "3.6.0"),
    tv_update_packages = function(repos) stop("cannot open URL"),
    tv_old_packages = function(repos) character()
  )
  msg <- cli::ansi_strip(cli::cli_fmt(res <- tv_update()))
  txt <- paste(msg, collapse = "\n")
  expect_identical(nrow(res), 0L)
  expect_match(txt, "reported a problem")
  expect_match(txt, "cannot open URL")

  local_mocked_bindings(
    tv_update_packages = function(repos) stop("lock found: 00LOCK-cli"),
    tv_old_packages = function(repos) "cli"
  )
  msg <- cli::ansi_strip(cli::cli_fmt(res <- tv_update()))
  expect_match(paste(msg, collapse = "\n"), "restart R")
})

test_that("tv_check_install() report mentions tv_update()", {
  tbl <- tidyvisor:::tv_check_install_table(packages = "tidyvisor", installed = NULL)
  env <- list(
    r_version = package_version("4.5.3"), platform = "x86_64-pc-linux-gnu",
    arch = "x86_64", sysname = "Linux", machine = "x86_64",
    has_rtools = FALSE, lib_path = "/tmp/R-lib", lib_writable = TRUE
  )
  lines <- cli::ansi_strip(cli::cli_fmt(
    tidyvisor:::tv_print_install_report(tbl, env_info = env, repos = "https://x")
  ))
  expect_match(paste(lines, collapse = "\n"), "tv_update(auto = TRUE)", fixed = TRUE)
})
