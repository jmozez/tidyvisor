#' Check the tidyvisor installation and R environment
#'
#' @description
#' Checks your R version, platform, library permissions, installed ecosystem
#' packages, key dependencies and optional spatial packages, and prints the
#' exact R commands to install or update anything missing or outdated.
#'
#' By default `tv_check_install()` works offline (`online = FALSE`), checking
#' which packages are installed locally. Set `online = TRUE` to query `repos`
#' with [utils::available.packages()] and also flag installed packages that
#' have a newer version available.
#'
#' @param packages Character vector of ecosystem packages to check, or `NULL`
#'   (the default) to check all nine packages in the ecosystem: `tidyvisor`,
#'   `tidydiversity`, `tidymapr`, `tidyepidemio`, `tidymetr`, `tidybiotek`,
#'   `tidysoilr`, `tidyinvadr` and `tidypopr`.
#' @param online Logical; if `TRUE`, query `repos` for the latest available
#'   versions so outdated packages are flagged. If the repositories cannot be
#'   reached, a warning is issued and the check continues offline.
#' @param repos Character vector of repository URLs used in fix commands and,
#'   when `online = TRUE`, queried for available versions.
#' @param quiet Logical; if `TRUE`, suppress the printed report and only
#'   return the result tibble invisibly.
#' @return Invisibly, a [tibble::tibble()] with one row per checked package and
#'   columns:
#'   * `package`: package name.
#'   * `role`: `"ecosystem"`, `"dependency"` or `"optional"`.
#'   * `installed`: logical, whether the package is installed.
#'   * `version`: installed version string, or `NA` when not installed.
#'   * `latest`: latest version available from `repos`, or `NA` when
#'     `online = FALSE` or the package is not listed in `repos`.
#'   * `status`: `"ok"`, `"missing"`, `"outdated"` or
#'     `"optional, not installed"`.
#'   * `fix`: exact R command to install or update the package, or `""` when
#'     `"ok"`.
#' @seealso [advisors()]
#' @export
#' @examples
#' res <- tv_check_install()
#' res
tv_check_install <- function(
  packages = NULL,
  online = FALSE,
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"),
  quiet = FALSE
) {
  if (!is.null(packages) && (!is.character(packages) || anyNA(packages))) {
    cli::cli_abort("{.arg packages} must be {.code NULL} or a character vector.")
  }
  if (!rlang::is_bool(online)) {
    cli::cli_abort("{.arg online} must be {.code TRUE} or {.code FALSE}.")
  }
  if (!is.character(repos) || !length(repos) || anyNA(repos)) {
    cli::cli_abort("{.arg repos} must be a non-empty character vector.")
  }
  if (!rlang::is_bool(quiet)) {
    cli::cli_abort("{.arg quiet} must be {.code TRUE} or {.code FALSE}.")
  }

  installed <- utils::installed.packages()
  available <- if (online) tv_fetch_available(repos) else NULL

  tbl <- tv_check_install_table(
    packages = packages,
    installed = installed,
    available = available,
    repos = repos
  )

  if (!quiet) {
    env_info <- tv_collect_env_info()
    tv_print_install_report(tbl, env_info = env_info, repos = repos)
  }

  invisible(tbl)
}

tv_ecosystem_packages <- function() {
  c(
    "tidyvisor", "tidydiversity", "tidymapr", "tidyepidemio",
    "tidymetr", "tidybiotek", "tidysoilr", "tidyinvadr", "tidypopr"
  )
}

tv_key_dependencies <- function() {
  c("ggplot2", "dplyr", "rlang", "cli", "Rcpp", "recipes", "parsnip")
}

tv_optional_packages <- function() {
  c("sf", "terra")
}

tv_fetch_available <- function(repos) {
  warns <- character()
  available <- tryCatch(
    withCallingHandlers(
      utils::available.packages(repos = repos),
      warning = function(w) {
        warns <<- c(warns, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    ),
    error = function(e) {
      warns <<- c(warns, conditionMessage(e))
      NULL
    }
  )
  if (is.null(available) || !nrow(available) || length(warns)) {
    cli::cli_warn(c(
      "Could not reach package repositories; continuing offline.",
      "i" = paste(
        "If you are behind a proxy or firewall, see the Installation and",
        "troubleshooting article at",
        "{.url https://tidyvisor.in4metrix.dev/articles/installation.html}."
      )
    ))
    if (is.null(available) || !nrow(available)) {
      available <- NULL
    }
  }
  available
}

tv_pkg_versions <- function(tbl, duplicates = c("first", "max")) {
  duplicates <- rlang::arg_match(duplicates)
  if (is.null(tbl) || !length(tbl) || !nrow(tbl)) {
    return(stats::setNames(character(), character()))
  }
  pkgs <- as.character(tbl[, "Package"])
  vers <- as.character(tbl[, "Version"])
  keep <- !is.na(pkgs) & nzchar(pkgs) & !is.na(vers)
  pkgs <- pkgs[keep]
  vers <- vers[keep]
  if (!length(pkgs)) {
    return(stats::setNames(character(), character()))
  }
  if (duplicates == "first") {
    first <- !duplicated(pkgs)
    return(stats::setNames(vers[first], pkgs[first]))
  }
  out <- stats::setNames(character(length(unique(pkgs))), unique(pkgs))
  for (i in seq_along(pkgs)) {
    p <- pkgs[i]
    v <- vers[i]
    if (!nzchar(out[[p]]) || package_version(v) > package_version(out[[p]])) {
      out[[p]] <- v
    }
  }
  out
}

tv_install_cmd <- function(pkgs, repos, always_c = FALSE) {
  if (!length(pkgs)) {
    return("")
  }
  pkg_str <- if (length(pkgs) == 1L && !always_c) {
    sprintf('"%s"', pkgs)
  } else {
    paste0("c(", paste(sprintf('"%s"', pkgs), collapse = ", "), ")")
  }
  repo_str <- paste0("c(", paste(sprintf('"%s"', repos), collapse = ", "), ")")
  sprintf("install.packages(%s, repos = %s)", pkg_str, repo_str)
}

tv_check_install_table <- function(
  packages = NULL,
  installed = NULL,
  available = NULL,
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
) {
  eco <- unique(if (is.null(packages)) tv_ecosystem_packages() else as.character(packages))
  deps <- setdiff(tv_key_dependencies(), eco)
  opt <- setdiff(tv_optional_packages(), c(eco, deps))

  all_pkgs <- c(eco, deps, opt)
  roles <- c(
    rep("ecosystem", length(eco)),
    rep("dependency", length(deps)),
    rep("optional", length(opt))
  )

  inst_map <- tv_pkg_versions(installed, duplicates = "first")
  avail_map <- tv_pkg_versions(available, duplicates = "max")

  inst_ver <- unname(inst_map[all_pkgs])
  is_inst <- !is.na(inst_ver)
  avail_ver <- unname(avail_map[all_pkgs])

  status <- character(length(all_pkgs))
  fix <- character(length(all_pkgs))
  for (i in seq_along(all_pkgs)) {
    if (!is_inst[i]) {
      status[i] <- if (roles[i] == "optional") "optional, not installed" else "missing"
      fix[i] <- tv_install_cmd(all_pkgs[i], repos)
    } else {
      is_outdated <- !is.na(avail_ver[i]) &&
        package_version(inst_ver[i]) < package_version(avail_ver[i])
      if (is_outdated) {
        status[i] <- "outdated"
        fix[i] <- tv_install_cmd(all_pkgs[i], repos)
      } else {
        status[i] <- "ok"
        fix[i] <- ""
      }
    }
  }

  tibble::tibble(
    package = all_pkgs,
    role = roles,
    installed = is_inst,
    version = inst_ver,
    latest = avail_ver,
    status = status,
    fix = fix
  )
}

tv_collect_env_info <- function(
  r_version = getRversion(),
  platform = R.version$platform,
  arch = R.version$arch,
  sysname = Sys.info()[["sysname"]],
  machine = Sys.info()[["machine"]],
  make_path = Sys.which("make"),
  lib_path = .libPaths()[1]
) {
  lib_writable <- !is.na(lib_path) && nzchar(lib_path) && file.access(lib_path, 2) == 0
  list(
    r_version = package_version(r_version),
    platform = platform,
    arch = arch,
    sysname = sysname,
    machine = machine,
    has_rtools = nzchar(make_path),
    lib_path = lib_path,
    lib_writable = lib_writable
  )
}

tv_r_update_advice <- function(sysname) {
  if (identical(sysname, "Windows")) {
    paste(
      "Run {.code installr::updateR()} in R (not RStudio), or download the",
      "installer from {.url https://cran.r-project.org/bin/windows/base/}."
    )
  } else if (identical(sysname, "Darwin")) {
    "Download the installer from {.url https://cran.r-project.org/bin/macosx/}."
  } else {
    paste(
      "Use the {.strong rig} tool ({.url https://github.com/r-lib/rig})",
      "to install a current R release."
    )
  }
}

tv_print_install_report <- function(tbl, env_info, repos) {
  cli::cli_h1("tidyvisor: installation check")

  min_r <- package_version("4.1.0")
  rec_r <- package_version("4.5.0")
  r_ver_str <- as.character(env_info$r_version)
  if (env_info$r_version >= min_r) {
    cli::cli_alert_success("R version: {r_ver_str} (meets minimum 4.1.0)")
  } else {
    cli::cli_alert_danger("R version: {r_ver_str} (below the package minimum of 4.1.0)")
  }

  cli::cli_alert_info("Platform: {env_info$platform}")

  mac_mismatch <- identical(env_info$sysname, "Darwin") &&
    identical(env_info$arch, "x86_64") &&
    identical(env_info$machine, "arm64")
  if (mac_mismatch) {
    cli::cli_alert_warning(paste(
      "The Intel build of R (x86_64) is installed on an Apple Silicon Mac (arm64).",
      "Install the arm64 build of R from {.url https://cran.r-project.org/bin/macosx/}."
    ))
  }

  if (identical(env_info$sysname, "Windows")) {
    if (env_info$has_rtools) {
      cli::cli_alert_success(
        "Rtools: looks present (make found; Rtools is only needed for source builds)"
      )
    } else {
      cli::cli_alert_info(
        "Rtools: not detected (Rtools is only needed for source builds)"
      )
    }
  }

  if (env_info$lib_writable) {
    cli::cli_alert_success("First library path is writable: {.path {env_info$lib_path}}")
  } else {
    cli::cli_alert_warning("First library path is not writable: {.path {env_info$lib_path}}")
  }

  sections <- list(
    ecosystem = "Ecosystem packages",
    dependency = "Key dependencies",
    optional = "Optional spatial packages"
  )
  for (role_nm in names(sections)) {
    sub <- tbl[tbl$role == role_nm, , drop = FALSE]
    if (!nrow(sub)) next
    cli::cli_h2(sections[[role_nm]])
    for (i in seq_len(nrow(sub))) {
      row <- sub[i, ]
      tv_print_pkg_line(row)
    }
  }

  problems <- tbl[tbl$status %in% c("missing", "outdated"), , drop = FALSE]
  r_old <- env_info$r_version < rec_r
  if (nrow(problems) || r_old || !env_info$lib_writable || mac_mismatch) {
    cli::cli_h2("Problems and fixes")
    if (r_old) {
      cli::cli_alert_warning(paste(
        "R {r_ver_str} is below 4.5. Binaries are built for the current",
        "release and the one before it; update R to avoid source builds."
      ))
      cli::cli_alert_info(tv_r_update_advice(env_info$sysname))
    }
    if (mac_mismatch) {
      cli::cli_alert_info(paste(
        "Install the arm64 build of R from",
        "{.url https://cran.r-project.org/bin/macosx/}."
      ))
    }
    if (!env_info$lib_writable) {
      cli::cli_alert_info(
        "Install into a user library or check permissions on {.path {env_info$lib_path}}."
      )
    }
    if (nrow(problems)) {
      for (i in seq_len(nrow(problems))) {
        p <- problems[i, ]
        cli::cli_bullets(c("!" = "{.pkg {p$package}} ({p$status}): {.code {p$fix}}"))
      }
      cli::cli_text("Run this command to install or update all missing and outdated packages:")
      cli::cli_code(tv_install_cmd(problems$package, repos, always_c = TRUE))
    }
  } else {
    cli::cli_alert_success("All checked packages and environment checks look good.")
  }

  cli::cli_alert_info(paste(
    "Keep packages up to date automatically with {.code tv_update(auto = TRUE)},",
    "or update now with {.code tv_update()}."
  ))

  invisible(tbl)
}

tv_print_pkg_line <- function(row) {
  if (row$status == "ok") {
    ver <- if (!is.na(row$latest)) {
      sprintf("%s (latest %s)", row$version, row$latest)
    } else {
      row$version
    }
    cli::cli_bullets(c("v" = "{.pkg {row$package}} ({ver})"))
  } else if (row$status == "outdated") {
    cli::cli_bullets(
      c("!" = "{.pkg {row$package}} ({row$version} -> {row$latest}, outdated)")
    )
  } else if (row$status == "missing") {
    msg <- if (!is.na(row$latest)) {
      sprintf("missing; latest %s", row$latest)
    } else {
      "missing"
    }
    cli::cli_bullets(c("x" = "{.pkg {row$package}} ({msg})"))
  } else {
    cli::cli_bullets(c("i" = "{.pkg {row$package}} (optional, not installed)"))
  }
}
