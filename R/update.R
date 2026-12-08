#' Keep your installed packages up to date
#'
#' @description
#' `tv_update()` keeps the packages you have installed up to date. There is
#' no need to uninstall anything first: installing a newer version of a
#' package replaces the old one.
#'
#' * `tv_update()` (or `auto = NULL`) updates your installed packages now
#'   with [utils::update.packages()], then tells you which packages were
#'   updated, from which version to which version.
#' * `tv_update(auto = TRUE)` turns on a weekly automatic check. It adds a
#'   short, clearly marked block to your `.Rprofile`. Each time you start R
#'   in an interactive session, the block checks whether a week has passed
#'   since the last check and, if so, updates your packages.
#' * `tv_update(auto = FALSE)`, or `tv_update_off()`, turns the weekly check
#'   off again. It removes the block and nothing else from your `.Rprofile`.
#'
#' The `.Rprofile` used is the one R reads at start up: the file named in
#' the `R_PROFILE_USER` environment variable if it is set, otherwise
#' `~/.Rprofile` (the same file that `usethis::edit_r_profile()` opens).
#'
#' @section Asking first:
#' `tv_update()` never changes your `.Rprofile` without asking. In an
#' interactive session it shows you the file and the lines it will add or
#' remove, and asks you to confirm (unless you set `ask = FALSE`). Outside
#' an interactive session it does not touch your `.Rprofile` at all; it
#' prints the block instead, so you can paste it into the file yourself.
#'
#' @section Windows and loaded packages:
#' On Windows, R cannot replace a package that is loaded in the current
#' session, because its files (DLLs) are locked. If this happens,
#' `tv_update()` lists the packages that could not be updated. Close and
#' restart R (or RStudio), do not load any packages, and run `tv_update()`
#' again.
#'
#' @param auto `NULL` (the default) to update packages now, `TRUE` to turn on
#'   the weekly automatic check, or `FALSE` to turn it off.
#' @param repos Character vector of repository URLs to update from. The
#'   default uses r-universe (binaries of the tidyvisor packages) and CRAN.
#' @param ask Logical; if `TRUE` (the default in interactive sessions), ask
#'   before changing your `.Rprofile`.
#' @return
#' * With `auto = NULL`, invisibly, a [tibble::tibble()] with one row per
#'   updated package and columns `package`, `old` (the version before) and
#'   `new` (the version after). It has no rows if nothing was updated.
#' * With `auto = TRUE` or `auto = FALSE`, invisibly, `TRUE` if the
#'   `.Rprofile` was changed and `FALSE` if it was not.
#' @seealso [tv_check_install()] to check your installation.
#' @export
#' @examples
#' \dontrun{
#' # Update all installed packages now
#' tv_update()
#'
#' # Check for updates once a week, each time R starts
#' tv_update(auto = TRUE)
#'
#' # Turn the weekly check off again
#' tv_update(auto = FALSE)
#' }
tv_update <- function(
  auto = NULL,
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"),
  ask = interactive()
) {
  if (!is.null(auto) && !rlang::is_bool(auto)) {
    cli::cli_abort("{.arg auto} must be {.code NULL}, {.code TRUE} or {.code FALSE}.")
  }
  if (!is.character(repos) || !length(repos) || anyNA(repos)) {
    cli::cli_abort("{.arg repos} must be a non-empty character vector.")
  }
  if (!rlang::is_bool(ask)) {
    cli::cli_abort("{.arg ask} must be {.code TRUE} or {.code FALSE}.")
  }

  if (is.null(auto)) {
    return(invisible(tv_update_now(repos)))
  }
  path <- tv_rprofile_path()
  if (auto) {
    invisible(tv_auto_on(path, ask = ask))
  } else {
    invisible(tv_auto_off(path, ask = ask))
  }
}

#' @rdname tv_update
#' @export
tv_update_off <- function(ask = interactive()) {
  tv_update(auto = FALSE, ask = ask)
}

# Markers and block ------------------------------------------------------

tv_update_marker_start <- function() {
  "# >>> tidyvisor automatic package updates >>>"
}

tv_update_marker_end <- function() {
  "# <<< tidyvisor automatic package updates <<<"
}

tv_update_block <- function() {
  c(
    tv_update_marker_start(),
    "options(repos = c(",
    "  jmozez = \"https://jmozez.r-universe.dev\",",
    "  CRAN = \"https://cloud.r-project.org\"",
    "))",
    "local({",
    "  stamp <- file.path(tools::R_user_dir(\"tidyvisor\", \"cache\"), \"last-update\")",
    "  due <- !file.exists(stamp) ||",
    "    difftime(Sys.time(), file.mtime(stamp), units = \"days\") > 7",
    "  if (interactive() && due) {",
    "    message(\"Checking for package updates (once a week)...\")",
    "    try(utils::update.packages(ask = FALSE, checkBuilt = TRUE), silent = TRUE)",
    "    dir.create(dirname(stamp), recursive = TRUE, showWarnings = FALSE)",
    "    file.create(stamp)",
    "  }",
    "})",
    tv_update_marker_end()
  )
}

# Small wrappers, so tests can replace them -------------------------------

tv_rprofile_path <- function() {
  env <- Sys.getenv("R_PROFILE_USER", unset = "")
  if (nzchar(env)) {
    path.expand(env)
  } else {
    path.expand(file.path("~", ".Rprofile"))
  }
}

tv_is_interactive <- function() {
  interactive()
}

tv_ask_yes_no <- function(question) {
  isTRUE(utils::askYesNo(question, default = FALSE))
}

# Normalise a path for comparison, also when it (or its directory) does not
# exist. normalizePath() returns a path that does not exist unchanged (on
# Windows with backslashes, and in short 8.3 or long form), so normalise the
# deepest existing ancestor and add the remaining components back, resolving
# "." and ".." in them by hand. Separators are always "/".
tv_normalize_path <- function(path) {
  path <- gsub("\\\\", "/", path.expand(path))
  rest <- character()
  cur <- path
  while (!file.exists(cur)) {
    parent <- dirname(cur)
    if (identical(parent, cur)) {
      break
    }
    rest <- c(basename(cur), rest)
    cur <- parent
  }
  base <- gsub("\\\\", "/", normalizePath(cur, winslash = "/", mustWork = FALSE))
  for (part in rest) {
    if (part == "" || part == ".") {
      next
    }
    if (part == "..") {
      base <- dirname(base)
    } else {
      base <- paste0(sub("/+$", "", base), "/", part)
    }
  }
  base <- gsub("\\\\", "/", base)
  stripped <- sub("/+$", "", base)
  if (nzchar(stripped) && !grepl("^[A-Za-z]:$", stripped)) stripped else base
}

tv_path_in_tempdir <- function(path) {
  tmp <- tv_normalize_path(tempdir())
  dir <- tv_normalize_path(dirname(path))
  if (.Platform$OS.type == "windows") {
    tmp <- tolower(tmp)
    dir <- tolower(dir)
  }
  identical(dir, tmp) || startsWith(dir, paste0(sub("/+$", "", tmp), "/"))
}

tv_installed_versions <- function() {
  tv_pkg_versions(utils::installed.packages(noCache = TRUE), duplicates = "first")
}

tv_update_packages <- function(repos) {
  utils::update.packages(repos = repos, ask = FALSE, checkBuilt = TRUE)
}

tv_old_packages <- function(repos) {
  old <- tryCatch(
    suppressWarnings(utils::old.packages(repos = repos, checkBuilt = TRUE)),
    error = function(e) NULL
  )
  if (is.null(old) || !nrow(old)) {
    return(character())
  }
  unique(as.character(old[, "Package"]))
}

# Consent ----------------------------------------------------------------

# Decide whether the .Rprofile at `path` may be changed. In a
# non-interactive session (R CMD check, testthat, Rscript) only a file
# inside tempdir() may be changed, so the user's real .Rprofile is never
# touched. In an interactive session, ask first unless `ask = FALSE`.
tv_may_change_profile <- function(path, ask, action, lines) {
  if (!tv_is_interactive()) {
    return(tv_path_in_tempdir(path))
  }
  if (!ask) {
    return(TRUE)
  }
  cli::cli_text("{action} {.path {path}}:")
  cli::cli_code(lines)
  tv_ask_yes_no(sprintf("%s %s?", action, path))
}

# Turn the weekly check on and off ---------------------------------------

tv_read_profile <- function(path) {
  if (!file.exists(path)) {
    return(character())
  }
  readLines(path, warn = FALSE)
}

tv_block_rows <- function(lines) {
  starts <- which(trimws(lines) == tv_update_marker_start())
  ends <- which(trimws(lines) == tv_update_marker_end())
  list(starts = starts, ends = ends)
}

tv_auto_on <- function(path, ask) {
  block <- tv_update_block()
  lines <- tv_read_profile(path)
  if (length(tv_block_rows(lines)$starts)) {
    cli::cli_alert_success(
      "Weekly package updates are already set up in {.path {path}}."
    )
    return(FALSE)
  }

  if (!tv_may_change_profile(path, ask, "Add these lines to", block)) {
    if (tv_is_interactive()) {
      cli::cli_alert_info("Nothing was changed.")
    } else {
      cli::cli_alert_info(paste(
        "Nothing was changed. Run {.code tidyvisor::tv_update(auto = TRUE)}",
        "in an interactive R session, or paste these lines into",
        "{.path {path}} yourself:"
      ))
      cli::cli_code(block)
    }
    return(FALSE)
  }

  # Start the block on a new line, even if the file does not end with one,
  # and leave a blank line between the existing content and the block.
  prefix <- ""
  size <- if (file.exists(path)) file.size(path) else 0
  if (!is.na(size) && size > 0) {
    con <- file(path, "rb")
    seek(con, size - 1)
    last <- readBin(con, "raw", 1L)
    close(con)
    prefix <- if (identical(last, as.raw(10L))) "\n" else "\n\n"
  } else {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  }
  cat(prefix, paste0(block, "\n", collapse = ""), file = path, sep = "", append = TRUE)

  cli::cli_alert_success("Weekly package updates added to {.path {path}}.")
  cli::cli_alert_info(paste(
    "The weekly check starts the next time you start R. To update now, run",
    "{.code tidyvisor::tv_update()}."
  ))
  TRUE
}

tv_auto_off <- function(path, ask) {
  lines <- tv_read_profile(path)
  rows <- tv_block_rows(lines)
  if (!length(rows$starts)) {
    cli::cli_alert_info(
      "No tidyvisor automatic update block found in {.path {path}}. Nothing was changed."
    )
    return(FALSE)
  }

  drop <- integer()
  for (s in rows$starts) {
    e <- rows$ends[rows$ends > s]
    if (!length(e)) {
      cli::cli_abort(c(
        "The tidyvisor block in {.path {path}} has no end marker.",
        "i" = "Open the file and remove the block by hand.",
        "i" = "The block ends with the line {.code {tv_update_marker_end()}}."
      ))
    }
    block_rows <- seq.int(s, e[1])
    # Also drop the blank line that tv_update(auto = TRUE) put before it.
    if (s > 1L && !nzchar(trimws(lines[s - 1L]))) {
      block_rows <- c(s - 1L, block_rows)
    }
    drop <- c(drop, block_rows)
  }
  drop <- unique(drop)

  if (!tv_may_change_profile(path, ask, "Remove these lines from", lines[drop])) {
    if (tv_is_interactive()) {
      cli::cli_alert_info("Nothing was changed.")
    } else {
      cli::cli_alert_info(paste(
        "Nothing was changed. Run {.code tidyvisor::tv_update(auto = FALSE)}",
        "in an interactive R session, or open {.path {path}} and delete the",
        "lines from {.code {tv_update_marker_start()}} to",
        "{.code {tv_update_marker_end()}}."
      ))
    }
    return(FALSE)
  }

  kept <- lines[-drop]
  if (!length(kept) || all(!nzchar(trimws(kept)))) {
    cat("", file = path)
  } else {
    writeLines(kept, path)
  }
  cli::cli_alert_success("Weekly package updates removed from {.path {path}}.")
  TRUE
}

# Update now -------------------------------------------------------------

tv_locked_pattern <- function() {
  paste(
    c(
      "lock", "cannot remove prior installation", "permission denied",
      "in use", "being used by another process", "is loaded",
      "currently loaded", "cannot open file .*\\.dll", "restarting r"
    ),
    collapse = "|"
  )
}

tv_update_now <- function(repos) {
  cli::cli_alert_info("Checking for package updates. This can take a few minutes.")
  before <- tv_installed_versions()

  msgs <- character()
  failed <- FALSE
  tryCatch(
    withCallingHandlers(
      tv_update_packages(repos),
      warning = function(w) {
        msgs <<- c(msgs, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    ),
    error = function(e) {
      msgs <<- c(msgs, conditionMessage(e))
      failed <<- TRUE
    }
  )

  after <- tv_installed_versions()
  common <- intersect(names(before), names(after))
  changed <- common[before[common] != after[common]]
  res <- tibble::tibble(
    package = changed,
    old = unname(before[changed]),
    new = unname(after[changed])
  )

  if (nrow(res)) {
    cli::cli_alert_success("Updated {nrow(res)} package{?s}:")
    for (i in seq_len(nrow(res))) {
      cli::cli_bullets(c(" " = "{.pkg {res$package[i]}} {res$old[i]} -> {res$new[i]}"))
    }
  }

  locked <- any(grepl(tv_locked_pattern(), msgs, ignore.case = TRUE))
  still_old <- if (failed || length(msgs)) tv_old_packages(repos) else character()

  if (locked || length(still_old)) {
    if (length(still_old)) {
      cli::cli_alert_warning(
        "{length(still_old)} package{?s} could not be updated: {.pkg {still_old}}."
      )
    } else {
      cli::cli_alert_warning("Some packages could not be updated.")
    }
    cli::cli_bullets(c(
      "i" = paste(
        "This usually means a package is loaded in this session, or its files",
        "are locked (common on Windows)."
      ),
      ">" = paste(
        "Close and restart R (or RStudio), do not load any packages, and run",
        "{.code tidyvisor::tv_update()} again."
      )
    ))
  } else if (failed || length(msgs)) {
    cli::cli_alert_warning("The update reported a problem:")
    for (m in unique(msgs)) {
      cli::cli_bullets(c("x" = "{m}"))
    }
  } else if (!nrow(res)) {
    cli::cli_alert_success("All packages are up to date.")
  }

  res
}
