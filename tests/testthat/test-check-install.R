test_that("tv_check_install_table() checks ecosystem, dependency and optional roles", {
  inst <- cbind(
    Package = c("tidyvisor", "ggplot2", "dplyr", "rlang", "cli", "Rcpp", "recipes", "parsnip"),
    Version = c("0.2.0", "3.5.0", "1.1.4", "1.1.3", "3.6.2", "1.0.12", "1.0.10", "1.2.1")
  )
  res <- tidyvisor:::tv_check_install_table(installed = inst)

  expect_s3_class(res, "tbl_df")
  expect_named(
    res,
    c("package", "role", "installed", "version", "latest", "status", "fix")
  )
  expect_identical(
    res$package[res$role == "ecosystem"],
    c(
      "tidyvisor", "tidydiversity", "tidymapr", "tidyepidemio",
      "tidymetr", "tidybiotek", "tidysoilr", "tidyinvasion", "tidypopr"
    )
  )
  expect_identical(
    res$package[res$role == "dependency"],
    c("ggplot2", "dplyr", "rlang", "cli", "Rcpp", "recipes", "parsnip")
  )
  expect_identical(res$package[res$role == "optional"], c("sf", "terra"))

  expect_true(all(is.na(res$latest)))
  expect_identical(res$status[res$package == "tidyvisor"], "ok")
  expect_identical(res$fix[res$package == "tidyvisor"], "")
  expect_identical(res$status[res$package == "tidydiversity"], "missing")
  expect_false(res$installed[res$package == "tidydiversity"])
  expect_true(is.na(res$version[res$package == "tidydiversity"]))
  expect_identical(
    res$fix[res$package == "tidydiversity"],
    paste0(
      'install.packages("tidydiversity", repos = ',
      'c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))'
    )
  )
  expect_identical(res$status[res$package == "sf"], "optional, not installed")
  expect_identical(
    res$fix[res$package == "sf"],
    paste0(
      'install.packages("sf", repos = ',
      'c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))'
    )
  )
})

test_that("tv_check_install_table() detects outdated packages with package_version()", {
  inst <- cbind(
    Package = c("tidyvisor", "tidydiversity", "tidymapr", "sf"),
    Version = c("0.2.0", "0.2.0", "0.10.0", "1.0-14")
  )
  avail <- cbind(
    Package = c("tidyvisor", "tidydiversity", "tidymapr", "sf", "terra"),
    Version = c("0.2.0", "0.3.0", "0.9.0", "1.0-16", "1.7-78")
  )
  res <- tidyvisor:::tv_check_install_table(
    packages = c("tidyvisor", "tidydiversity", "tidymapr"),
    installed = inst,
    available = avail
  )

  expect_identical(res$status[res$package == "tidyvisor"], "ok")
  expect_identical(res$fix[res$package == "tidyvisor"], "")
  expect_identical(res$status[res$package == "tidydiversity"], "outdated")
  expect_identical(res$latest[res$package == "tidydiversity"], "0.3.0")
  expect_identical(
    res$fix[res$package == "tidydiversity"],
    paste0(
      'install.packages("tidydiversity", repos = ',
      'c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))'
    )
  )
  # Numeric version comparison: 0.10.0 is newer than 0.9.0
  expect_identical(res$status[res$package == "tidymapr"], "ok")
  expect_identical(res$status[res$package == "sf"], "outdated")
  expect_identical(res$status[res$package == "terra"], "optional, not installed")
})

test_that("tv_print_install_report() formats exact main fix and excludes optional", {
  inst <- cbind(
    Package = c(
      "tidyvisor", "tidydiversity", "ggplot2", "dplyr",
      "rlang", "cli", "Rcpp", "recipes", "parsnip"
    ),
    Version = c("0.2.0", "0.2.0", "3.5.0", "1.1.4", "1.1.3", "3.6.2", "1.0.12", "1.0.10", "1.2.1")
  )
  avail <- cbind(
    Package = c("tidyvisor", "tidydiversity", "tidymapr"),
    Version = c("0.2.0", "0.3.0", "0.3.0")
  )
  tbl <- tidyvisor:::tv_check_install_table(
    packages = c("tidyvisor", "tidydiversity", "tidymapr"),
    installed = inst,
    available = avail
  )
  env_ok <- list(
    r_version = package_version("4.5.3"),
    platform = "x86_64-pc-linux-gnu",
    arch = "x86_64",
    sysname = "Linux",
    machine = "x86_64",
    has_rtools = FALSE,
    lib_path = "/tmp/R-lib",
    lib_writable = TRUE
  )
  repos <- c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
  lines <- cli::ansi_strip(cli::cli_fmt(
    tidyvisor:::tv_print_install_report(tbl, env_info = env_ok, repos = repos)
  ))
  txt <- paste(lines, collapse = "\n")

  expect_match(txt, "4.5.3", fixed = TRUE)
  expect_match(txt, "4.1.0", fixed = TRUE)
  expect_match(txt, "x86_64-pc-linux-gnu", fixed = TRUE)
  expect_match(txt, "writable", fixed = TRUE)
  expected_fix <- paste0(
    'install.packages(c("tidydiversity", "tidymapr"), ',
    'repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))'
  )
  expect_true(grepl(expected_fix, txt, fixed = TRUE))
  expect_false(grepl('"sf"', txt, fixed = TRUE))
})

test_that("tv_print_install_report() covers macOS, Windows and old R advice", {
  inst <- cbind(
    Package = c("tidyvisor", "ggplot2", "dplyr", "rlang", "cli", "Rcpp", "recipes", "parsnip"),
    Version = c("0.2.0", "3.5.0", "1.1.4", "1.1.3", "3.6.2", "1.0.12", "1.0.10", "1.2.1")
  )
  tbl <- tidyvisor:::tv_check_install_table(packages = "tidyvisor", installed = inst)
  repos <- c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")

  mac_env <- list(
    r_version = package_version("4.4.2"),
    platform = "x86_64-apple-darwin20",
    arch = "x86_64",
    sysname = "Darwin",
    machine = "arm64",
    has_rtools = FALSE,
    lib_path = "/Library/R/lib",
    lib_writable = FALSE
  )
  mac_txt <- paste(cli::ansi_strip(cli::cli_fmt(
    tidyvisor:::tv_print_install_report(tbl, env_info = mac_env, repos = repos)
  )), collapse = "\n")
  expect_match(mac_txt, "Intel build of R", fixed = TRUE)
  expect_match(mac_txt, "Apple Silicon", fixed = TRUE)
  expect_match(mac_txt, "https://cran.r-project.org/bin/macosx/", fixed = TRUE)
  expect_match(mac_txt, "not writable", fixed = TRUE)

  win_env <- list(
    r_version = package_version("4.0.5"),
    platform = "x86_64-w64-mingw32",
    arch = "x86_64",
    sysname = "Windows",
    machine = "x86_64",
    has_rtools = TRUE,
    lib_path = "C:/R/library",
    lib_writable = TRUE
  )
  win_txt <- paste(cli::ansi_strip(cli::cli_fmt(
    tidyvisor:::tv_print_install_report(tbl, env_info = win_env, repos = repos)
  )), collapse = "\n")
  expect_match(win_txt, "below the package minimum of 4.1.0", fixed = TRUE)
  expect_match(win_txt, "Rtools: looks present", fixed = TRUE)
  expect_match(win_txt, "only needed for source builds", fixed = TRUE)
  expect_match(win_txt, "installr::updateR()", fixed = TRUE)

  linux_env <- list(
    r_version = package_version("4.4.0"),
    platform = "x86_64-pc-linux-gnu",
    arch = "x86_64",
    sysname = "Linux",
    machine = "x86_64",
    has_rtools = FALSE,
    lib_path = "/tmp/R-lib",
    lib_writable = TRUE
  )
  linux_txt <- paste(cli::ansi_strip(cli::cli_fmt(
    tidyvisor:::tv_print_install_report(tbl, env_info = linux_env, repos = repos)
  )), collapse = "\n")
  expect_match(linux_txt, "rig", fixed = TRUE)
})

test_that("tv_check_install() returns invisibly, respects quiet and falls back on network error", {
  quiet_out <- cli::cli_fmt(vis <- withVisible(tv_check_install(quiet = TRUE)))
  expect_false(vis$visible)
  expect_length(quiet_out, 0)
  expect_s3_class(vis$value, "tbl_df")

  expect_warning(
    offline_res <- tv_check_install(
      packages = "tidyvisor",
      online = TRUE,
      repos = "file:///nonexistent-tidyvisor-repo",
      quiet = TRUE
    ),
    "proxy|installation\\.html"
  )
  expect_true(all(is.na(offline_res$latest)))

  expect_error(tv_check_install(packages = 1), "packages")
  expect_error(tv_check_install(online = "yes"), "online")
  expect_error(tv_check_install(repos = character(0)), "repos")
  expect_error(tv_check_install(quiet = NA), "quiet")
})
