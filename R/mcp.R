# nolint start: line_length_linter. Tool descriptions read better unbroken.

#' Run tidyvisor as an MCP server for Claude and other AI assistants
#'
#' @description
#' **Experimental.** `tv_mcp_server()` starts a local [Model Context
#' Protocol](https://modelcontextprotocol.io) server, so that an AI assistant
#' such as Claude Desktop or Claude Code can ask tidyvisor for advice and run
#' a few analyses on data files in one folder on your computer. R does the
#' statistics, with the same functions you call yourself; the assistant only
#' chooses the tool and reads what it returns.
#'
#' The server is meant to be started by the assistant, not typed at the
#' console. In Claude Code:
#'
#' ```sh
#' claude mcp add -s user tidyvisor -- Rscript -e "tidyvisor::tv_mcp_server(dir = '~/tidyvisor-data')"
#' ```
#'
#' In Claude Desktop, [tv_mcp_bundle()] writes a file that installs the
#' server as an extension with a double click. In VS Code, Grok Build
#' (formerly Cursor), Gemini CLI or Posit Assistant (or Claude Desktop by
#' hand), [tv_mcp_config()] prints the setting to add for this computer and
#' says where it goes.
#'
#' @section Packages the tools need:
#' The server itself needs mcptools and ellmer. The analysis tools need the
#' companion packages and a few others, all suggested rather than imported,
#' so install them once:
#'
#' ```r
#' install.packages(
#'   c("mcptools", "ellmer", "jsonlite", "tidydiversity", "tidymapr",
#'     "vegan", "ggplot2", "ggrepel", "readxl"),
#'   repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
#' )
#' ```
#'
#' tidydiversity does the diversity and ordination tools and needs vegan for
#' ordinations and for its advice on community data; tidymapr does
#' `epidemic_growth`; ggplot2 draws `plot_result` and ggrepel keeps its
#' labels apart; readxl reads Excel files.
#' The analysis tools of the other companions need their packages: install
#' those you use from the same repositories, such as `"tidysoilr"`,
#' `"tidyepidemio"`, `"tidymetr"`, `"tidypopr"`, `"tidybiotek"` or
#' `"tidyinvadr"`.
#'
#' When a tool needs a package that is missing, it says which one and gives
#' the `install.packages()` line, so the assistant can pass it on; after
#' installing, the tool works without restarting the assistant. The server
#' also lists missing packages in the assistant's log when it starts.
#'
#' @section Tools:
#' | Tool | What it does |
#' |---|---|
#' | `list_advisors` | The advisors, whether each package is installed, and the questions each answers |
#' | `load_data` | Reads a CSV or Excel file from the data folder and returns its columns, types and missing values (no rows) |
#' | `advise` | Recommends the analysis for loaded data, with the code to run |
#' | `interpret` | Explains a stored result in plain sentences |
#' | `power_analysis` | Sample size or power with [tv_power()]; needs no data |
#' | `diversity` | Hill numbers with `tidydiversity::div_hill()` |
#' | `ordination` | An ordination with `tidydiversity::ord_fit()` |
#' | `epidemic_growth` | Growth rate, doubling time and R over the growth phase with `tidymapr::epi_growth_rate()` |
#' | `plot_result` | Draws a stored result, saves it as a PNG file and returns the picture |
#'
#' The other companions add one tool for each of their main analyses, all
#' defined in one table inside tidyvisor, so that adding a function is
#' adding an entry:
#'
#' | Package | Tools |
#' |---|---|
#' | tidysoilr | `soil_texture`, `soil_water_retention`, `soil_carbon_stock` |
#' | tidyepidemio | `epi_association`, `epi_stratified`, `diagnostic_accuracy`, `survival_curve` |
#' | tidymetr | `meta_analysis`, `meta_regression`, `meta_subgroup`, `publication_bias` |
#' | tidypopr | `population_growth`, `population_viability`, `hardy_weinberg`, `genetic_differentiation` |
#' | tidybiotek | `dose_response`, `enzyme_kinetics`, `qpcr_efficiency`, `qpcr_expression`, `microbial_growth` |
#' | tidyinvadr | `invasion_spread`, `lag_phase`, `establishment`, `dispersal_kernel` |
#'
#' Each runs one function of its package with the columns the assistant
#' names, after checking that they are columns of the data, and returns
#' the result with the R code that reproduces it.
#'
#' @section What reaches the assistant:
#' Everything a tool returns is sent to the AI provider, so the tools return
#' summaries, never the rows of your data:
#'
#' * Files are read only from `dir`; any other path is refused.
#' * `load_data` returns the column names, types and counts of missing
#'   values, not the values.
#' * The epidemiology tools return estimates and counts per group, never a
#'   person's record.
#' * Tables are cut to `max_rows` rows and numbers are rounded.
#' * Plots are saved in the folder `tidyvisor-output` inside `dir`.
#' * No tool runs R code sent by the assistant: column names are checked
#'   against the data and values against their type before the call is
#'   made, and mcptools' own tools for
#'   reaching your R sessions are switched off.
#'
#' @param dir The folder the assistant may read data files from. Defaults to
#'   the working directory, which for Claude Desktop is not a useful place,
#'   so give it.
#' @param max_rows The largest number of table rows a tool returns.
#' @return `tv_mcp_server()` does not return while the server runs.
#' @export
#' @examples
#' \dontrun{
#' # Started by Claude, not at the console:
#' tidyvisor::tv_mcp_server(dir = "~/tidyvisor-data")
#' }
tv_mcp_server <- function(dir = getwd(), max_rows = 50) {
  rlang::check_installed(c("mcptools", "ellmer"), reason = "to run tidyvisor as an MCP server.")
  tv_mcp_setup(dir = dir, max_rows = max_rows)
  missing <- tv_mcp_packages[!vapply(tv_mcp_packages, tv_mcp_is_installed, TRUE)]
  if (length(missing)) {
    # stderr goes to the assistant's log, never into the protocol on stdout
    message(
      "tidyvisor MCP server: some tools need packages that are not installed: ",
      paste(missing, collapse = ", "), ". Install them with:\n", tv_mcp_install_line(missing)
    )
  }
  mcptools::mcp_server(tools = tv_mcp_tools(), session_tools = FALSE)
}

# ---- Packages the tools need ----------------------------------------------------

# Every package that one of the tools needs beyond tidyvisor's own imports:
# the companions that do the analyses (see tv_mcp_analyses() for six of
# them), vegan for ordinations and their advice,
# ggplot2 for plots, ggrepel to keep plot labels apart, and readxl for Excel
# files.
tv_mcp_packages <- c(
  "tidydiversity", "tidymapr", "tidysoilr", "tidyepidemio", "tidymetr", "tidypopr",
  "tidybiotek", "tidyinvadr", "vegan", "ggplot2", "ggrepel", "readxl"
)

# Packages an advisor needs besides its own package
tv_mcp_advisor_needs <- list(tidydiversity = "vegan")

# Companions come from r-universe, everything else from CRAN
tv_mcp_universe <- c(
  "tidydiversity", "tidymapr", "tidyepidemio", "tidymetr", "tidyinvadr",
  "tidybiotek", "tidysoilr", "tidypopr"
)

tv_mcp_is_installed <- function(pkg) rlang::is_installed(pkg)

tv_mcp_install_line <- function(pkgs) {
  q <- paste0("\"", pkgs, "\"", collapse = ", ")
  if (length(pkgs) > 1) q <- paste0("c(", q, ")")
  if (any(pkgs %in% tv_mcp_universe)) {
    sprintf("install.packages(%s, repos = c(\"https://jmozez.r-universe.dev\", \"https://cloud.r-project.org\"))", q)
  } else {
    sprintf("install.packages(%s)", q)
  }
}

tv_mcp_missing_text <- function(pkgs, purpose = NULL) {
  pkgs <- unique(pkgs)
  paste0(
    if (length(pkgs) > 1) "The R packages " else "The R package ",
    paste(pkgs, collapse = " and "),
    if (length(pkgs) > 1) " are" else " is", " needed",
    if (!is.null(purpose)) paste0(" ", purpose),
    ", and ", if (length(pkgs) > 1) "they are" else "it is", " not installed on this computer. ",
    "Ask the user to run this line in R, then call the tool again ",
    "(Claude does not need to restart):\n", tv_mcp_install_line(pkgs)
  )
}

# Stop with the install line when any of `pkgs` is missing
tv_mcp_need <- function(pkgs, purpose = NULL) {
  pkgs <- unlist(pkgs)
  missing <- pkgs[!vapply(pkgs, tv_mcp_is_installed, TRUE)]
  if (length(missing)) {
    rlang::abort(tv_mcp_missing_text(missing, purpose), class = "tv_mcp_missing_package")
  }
  invisible(TRUE)
}

# The text of an error for the assistant. A package that a companion asks
# for deep inside an analysis gets the same message, with the install line.
tv_mcp_error_text <- function(e) {
  if (inherits(e, "rlib_error_package_not_found") && length(e$pkg)) {
    return(tv_mcp_missing_text(e$pkg))
  }
  if (inherits(e, "packageNotFoundError") && length(e$package)) {
    return(tv_mcp_missing_text(e$package))
  }
  cli::ansi_strip(conditionMessage(e))
}

# State of the server: the data folder, and the data and results kept in
# memory under short ids until the assistant closes.
tv_mcp <- new.env(parent = emptyenv())

tv_mcp_setup <- function(dir = getwd(), max_rows = 50) {
  if (!rlang::is_string(dir) || !dir.exists(dir)) {
    cli::cli_abort("{.arg dir} must be an existing folder, not {.val {dir}}.")
  }
  tv_mcp$dir <- normalizePath(dir, winslash = "/", mustWork = TRUE)
  tv_mcp$max_rows <- max_rows
  tv_mcp$data <- list()
  tv_mcp$results <- list()
  invisible(tv_mcp$dir)
}

tv_mcp_check_setup <- function() {
  if (is.null(tv_mcp$dir)) {
    cli::cli_abort("The server has no data folder; start it with {.fn tv_mcp_server}.")
  }
}

# ---- Files: one folder, a few formats ---------------------------------------

tv_mcp_path <- function(file) {
  tv_mcp_check_setup()
  if (!rlang::is_string(file) || !nzchar(file)) {
    cli::cli_abort("Give {.arg file}, the name of a file in the data folder.")
  }
  ext <- tolower(tools::file_ext(file))
  if (!ext %in% c("csv", "tsv", "txt", "xlsx", "xls")) {
    cli::cli_abort("Only CSV, TSV, TXT and Excel files can be read, not {.val {file}}.")
  }
  path <- file.path(tv_mcp$dir, file)
  if (!file.exists(path)) {
    cli::cli_abort(c(
      "There is no file {.val {file}} in the data folder.",
      i = "Files there: {.val {tv_mcp_files()}}."
    ))
  }
  # resolve "..", links and shortcuts, then check the file is still inside
  real <- normalizePath(path, winslash = "/", mustWork = TRUE)
  root <- sub("/*$", "/", tv_mcp$dir)
  inside <- if (.Platform$OS.type == "windows") {
    startsWith(tolower(real), tolower(root))
  } else {
    startsWith(real, root)
  }
  if (!inside) {
    cli::cli_abort("{.val {file}} is outside the data folder, so it can't be read.")
  }
  real
}

tv_mcp_files <- function() {
  f <- list.files(tv_mcp$dir, pattern = "\\.(csv|tsv|txt|xlsx|xls)$", ignore.case = TRUE)
  if (length(f)) f else "none"
}

tv_mcp_read <- function(path) {
  ext <- tolower(tools::file_ext(path))
  x <- switch(ext,
    csv = utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE),
    tsv = ,
    txt = utils::read.delim(path, check.names = FALSE, stringsAsFactors = FALSE),
    xlsx = ,
    xls = {
      tv_mcp_need("readxl", "to read Excel files")
      as.data.frame(readxl::read_excel(path))
    }
  )
  # text columns holding ISO dates (2024-01-31) become dates
  for (j in which(vapply(x, is.character, TRUE))) {
    v <- x[[j]][!is.na(x[[j]]) & nzchar(x[[j]])]
    if (length(v) && all(grepl("^\\d{4}-\\d{2}-\\d{2}$", v))) {
      d <- as.Date(x[[j]], format = "%Y-%m-%d")
      if (!anyNA(d[!is.na(x[[j]]) & nzchar(x[[j]])])) x[[j]] <- d
    }
  }
  tibble::as_tibble(x)
}

# ---- Storage of data and results ---------------------------------------------

tv_mcp_store <- function(obj, kind = c("data", "results"), meta = list()) {
  kind <- match.arg(kind)
  id <- paste0(if (kind == "data") "data" else "result", length(tv_mcp[[kind]]) + 1)
  tv_mcp[[kind]][[id]] <- c(list(value = obj), meta)
  id
}

tv_mcp_get <- function(id, kind = c("data", "results")) {
  kind <- match.arg(kind)
  tv_mcp_check_setup()
  hit <- tv_mcp[[kind]][[id]]
  if (is.null(hit)) {
    known <- names(tv_mcp[[kind]])
    cli::cli_abort(c(
      "There is no {if (kind == 'data') 'data set' else 'result'} with id {.val {id}}.",
      i = if (length(known)) "Known ids: {.val {known}}." else if (kind == "data") "Load a file with load_data first."
    ))
  }
  hit
}

tv_mcp_check_columns <- function(x, cols) {
  cols <- unlist(cols)
  bad <- setdiff(cols, names(x))
  if (length(bad)) {
    cli::cli_abort(c(
      "{cli::qty(bad)}Column{?s} {.val {bad}} {cli::qty(bad)}{?is/are} not in the data.",
      i = "Columns: {.val {names(x)}}."
    ))
  }
  invisible(cols)
}

# ---- Text out -----------------------------------------------------------------

# A table as text: at most `max_rows` rows, numbers rounded.
tv_mcp_table <- function(x, max_rows = tv_mcp$max_rows %||% 50) {
  x <- as.data.frame(x)
  n <- nrow(x)
  num <- vapply(x, is.numeric, TRUE)
  x[num] <- lapply(x[num], function(v) signif(v, 4))
  shown <- utils::head(x, max_rows)
  # wide enough that a row of a table stays on one line
  op <- options(width = 250)
  on.exit(options(op), add = TRUE)
  txt <- utils::capture.output(print(shown, row.names = FALSE))
  if (n > max_rows) txt <- c(txt, sprintf("(first %d of %d rows shown)", max_rows, n))
  txt
}

tv_mcp_text <- function(...) paste(c(...), collapse = "\n")

# The R code that reproduces a step, for the user to run.
tv_mcp_code <- function(data_id, call) {
  file <- tv_mcp_get(data_id)$file
  c(
    "R code to reproduce this:",
    "```r",
    sprintf("data <- %s", tv_mcp_read_call(file)),
    call,
    "```"
  )
}

tv_mcp_read_call <- function(file) {
  ext <- tolower(tools::file_ext(file))
  if (ext %in% c("xlsx", "xls")) sprintf("readxl::read_excel(\"%s\")", file) else if (ext == "csv") sprintf("read.csv(\"%s\")", file) else sprintf("read.delim(\"%s\")", file)
}

# Wrap a tool function: print nothing on stdout (the protocol channel), and
# turn an error into a tool error the assistant can read and act on.
tv_mcp_safely <- function(fun) {
  wrapped <- function() NULL
  formals(wrapped) <- formals(fun)
  body(wrapped) <- substitute({
    args <- as.list(environment())
    args <- args[!vapply(args, is.null, TRUE)]
    res <- NULL
    err <- NULL
    warn <- character()
    n_before <- length(tv_mcp$results)
    utils::capture.output(
      res <- tryCatch(
        withCallingHandlers(do.call(FUN, args), warning = function(w) {
          warn <<- c(warn, cli::ansi_strip(conditionMessage(w)))
          invokeRestart("muffleWarning")
        }),
        error = function(e) {
          err <<- tv_mcp_error_text(e)
          NULL
        }
      )
    )
    if (!is.null(err)) {
      return(ellmer::ContentToolResult(error = err))
    }
    tv_mcp_keep_warnings(n_before, unique(warn))
    tv_mcp_add_warnings(res, unique(warn))
  }, list(FUN = fun))
  wrapped
}

# Warnings given while a result was made are kept with it, so that interpret
# repeats them: an explanation read later must not lose them.
tv_mcp_keep_warnings <- function(n_before, warn) {
  n_now <- length(tv_mcp$results)
  if (!length(warn) || n_now <= n_before) {
    return(invisible())
  }
  for (i in seq(n_before + 1, n_now)) tv_mcp$results[[i]]$warnings <- warn
  invisible()
}

# Warnings from R go back to the assistant with the result, because some
# (an NMDS stress of zero, a model that did not converge) change how the
# result should be read.
tv_mcp_add_warnings <- function(res, warn) {
  if (!length(warn)) {
    return(res)
  }
  txt <- paste(c("", "Warnings from R:", paste("*", warn)), collapse = "\n")
  if (is.character(res)) {
    paste0(res, txt)
  } else if (is.list(res) && length(res) && is.character(res[[1]])) {
    res[[1]] <- paste0(res[[1]], txt)
    res
  } else {
    res
  }
}

# ---- The tools ------------------------------------------------------------------

tv_mcp_list_advisors <- function() {
  a <- advisors()
  a <- a[order(!a$installed, a$package), ]
  status <- vapply(seq_len(nrow(a)), function(i) {
    if (!a$installed[i]) {
      return(paste0("not installed; install with ", tv_mcp_install_line(a$package[i])))
    }
    extra <- tv_mcp_advisor_needs[[a$package[i]]]
    missing <- extra[!vapply(extra, tv_mcp_is_installed, TRUE)]
    if (length(missing)) {
      paste0("installed, but also needs ", paste(missing, collapse = ", "), ": ", tv_mcp_install_line(missing))
    } else {
      "installed"
    }
  }, "")
  lines <- sprintf(
    "* %s (%s): %s. Questions: %s",
    a$package, status, a$title, vapply(a$questions, paste, "", collapse = ", ")
  )
  tv_mcp_text(
    sprintf("%d advisors, %d installed. Use a question with the advise tool, or question = \"auto\".", nrow(a), sum(a$installed)),
    lines
  )
}

tv_mcp_load_data <- function(file) {
  path <- tv_mcp_path(file)
  x <- tv_mcp_read(path)
  id <- tv_mcp_store(x, "data", list(file = file))
  info <- data.frame(
    column = names(x),
    type = vapply(x, function(v) class(v)[1], ""),
    missing = vapply(x, function(v) sum(is.na(v)), 0L),
    distinct = vapply(x, function(v) length(unique(v)), 0L)
  )
  tv_mcp_text(
    sprintf("Loaded %s as data id %s: %d rows, %d columns.", file, id, nrow(x), ncol(x)),
    "Only the columns are shown here; the values stay on the user's computer.",
    "",
    tv_mcp_table(info, max_rows = 200)
  )
}

tv_mcp_advise <- function(data_id, question = "auto", columns = "{}") {
  x <- tv_mcp_get(data_id)$value
  roles <- if (is.list(columns)) columns else jsonlite::fromJSON(columns, simplifyVector = TRUE)
  if (length(roles) && (is.null(names(roles)) || any(!nzchar(names(roles))))) {
    cli::cli_abort("{.arg columns} must be a JSON object of roles and column names, such as {{\"abundance\": \"count\"}}.")
  }
  roles <- lapply(roles, as.character)
  tv_mcp_check_columns(x, roles)
  tv_mcp_advise_needs(x, question, names(roles))
  adv <- do.call(advise, c(list(x, question = question), roles))
  tv_mcp_text(tv_text(adv))
}

# Check, before advising, that the advisor that will answer has the packages
# it needs, the same way advise() chooses it.
tv_mcp_advise_needs <- function(x, question = "auto", roles = character()) {
  if (!identical(question, "auto")) {
    # a question answered by an advisor whose package is not installed
    owner <- Filter(function(r) question %in% r$questions, tv_env$advisors)
    if (length(owner) && !length(Filter(function(r) question %in% r$questions, tv_registry()))) {
      tv_mcp_need(owner[[1]]$package, sprintf("to answer the question \"%s\"", question))
    }
    hit <- Filter(function(r) question %in% r$questions, tv_registry())
  } else {
    hit <- Filter(function(r) isTRUE(r$claims(x, roles)), tv_registry())
    if (length(hit) != 1) hit <- list()
  }
  if (length(hit)) {
    tv_mcp_need(tv_mcp_advisor_needs[[hit[[1]]$package]], sprintf("for %s's advice", hit[[1]]$package))
  }
  invisible(TRUE)
}

tv_mcp_interpret <- function(result_id) {
  res <- tv_mcp_get(result_id, "results")
  if (!tv_mcp_can_interpret(res$value)) {
    cli::cli_abort("No advisor explains this kind of result ({.cls {class(res$value)[1]}}); describe its table to the user instead.")
  }
  if (inherits(res$value, c("td_ordination", "td_prc", "td_varpart"))) {
    tv_mcp_need("vegan", "to interpret an ordination")
  }
  tv_mcp_text(
    if (length(res$warnings)) {
      c(
        "Caution: R gave these warnings when this result was made, and they may change how it should be read; tell the user:",
        paste("*", res$warnings), ""
      )
    },
    tv_mcp_interpretation_text(interpret(res$value))
  )
}

# An interpretation as text for the assistant. The companions' print
# methods show each line as a bullet, which runs the lines of a block of
# code together, so lines of code are set as code here.
tv_mcp_interpretation_text <- function(x) {
  if (!is.list(x) || !is.list(x$sections) || !length(x$sections)) {
    return(tv_text(x))
  }
  out <- "What the results show"
  for (nm in names(x$sections)) {
    out <- c(out, "", paste("##", nm))
    lines <- x$sections[[nm]]
    code <- vapply(lines, tv_mcp_is_code, TRUE)
    for (i in seq_along(lines)) {
      if (!code[i]) {
        out <- c(out, paste("-", lines[i]))
        next
      }
      # consecutive lines of code share one block
      if (i == 1 || !code[i - 1]) out <- c(out, "```r")
      out <- c(out, strsplit(lines[i], "\n", fixed = TRUE)[[1]])
      if (i == length(lines) || !code[i + 1]) out <- c(out, "```")
    }
  }
  out
}

# A line of R code among the sentences, such as the code for a figure
tv_mcp_is_code <- function(line) {
  grepl("\n", line, fixed = TRUE) ||
    grepl("^[A-Za-z.][A-Za-z0-9._]*(::[A-Za-z.][A-Za-z0-9._]*)?(\\s*<-|\\()", line)
}

tv_mcp_power <- function(design, delta = NULL, sd = NULL, means = NULL, p1 = NULL, p2 = NULL,
                         mean1 = NULL, ratio = NULL, theta = NULL, r2 = NULL, predictors = NULL,
                         r = NULL, icc = NULL, per_site = NULL, power = NULL, alpha = NULL) {
  args <- as.list(environment())
  args <- args[!vapply(args, is.null, TRUE)]
  adv <- do.call(tv_power, args)
  tv_mcp_text(tv_text(adv))
}

tv_mcp_diversity <- function(data_id, site = "site", species = "species", abundance = NULL,
                             q = c(0, 1, 2)) {
  tv_mcp_need("tidydiversity", "for the diversity tool")
  x <- tv_mcp_get(data_id)$value
  tv_mcp_check_columns(x, list(site, species, abundance))
  ab <- if (is.null(abundance)) NULL else rlang::sym(abundance)
  res <- rlang::inject(tidydiversity::div_hill(
    x, site = !!rlang::sym(site), species = !!rlang::sym(species), abundance = !!ab, q = !!q
  ))
  # kept for interpret, which gives code for the next steps on these columns
  attr(res, "tv_columns") <- list(site = site, species = species, abundance = abundance)
  id <- tv_mcp_store(res, "results", list(data_id = data_id))
  call <- sprintf(
    "tidydiversity::div_hill(data, site = %s, species = %s%s, q = c(%s))",
    site, species, if (is.null(abundance)) "" else paste0(", abundance = ", abundance),
    paste(q, collapse = ", ")
  )
  tv_mcp_text(
    sprintf("Hill numbers stored as %s (diversity of order q: q = 0 richness, q = 1 exponential Shannon, q = 2 inverse Simpson). Call interpret with this id to explain them, or plot_result to draw them.", id),
    "",
    tv_mcp_table(res),
    "",
    tv_mcp_code(data_id, call)
  )
}

# Dissimilarities that vegan::vegdist() offers and suit community data
tv_mcp_distances <- c(
  "bray", "jaccard", "kulczynski", "horn", "morisita", "gower", "altGower",
  "euclidean", "manhattan", "chord", "hellinger", "chisq"
)

tv_mcp_ordination <- function(data_id, site = "site", species = "species", abundance = NULL,
                              method = "pca", transform = NULL, distance = NULL, seed = NULL) {
  tv_mcp_need(c("tidydiversity", "vegan"), "for the ordination tool")
  x <- tv_mcp_get(data_id)$value
  tv_mcp_check_columns(x, list(site, species, abundance))
  uses_distance <- method %in% c("pcoa", "nmds")
  if (!is.null(distance) && !distance %in% tv_mcp_distances) {
    cli::cli_abort("{.arg distance} must be one of {.val {tv_mcp_distances}}.")
  }
  note <- NULL
  if (!is.null(distance) && !uses_distance) {
    note <- sprintf("Note: a distance applies to PCoA and NMDS only, so \"%s\" was not used by %s.", distance, toupper(method))
    distance <- NULL
  }
  if (method == "nmds" && is.null(seed)) seed <- 1
  ab <- if (is.null(abundance)) NULL else rlang::sym(abundance)
  args <- list(
    site = rlang::sym(site), species = rlang::sym(species), abundance = ab,
    method = method, transform = transform
  )
  if (!is.null(distance)) args$distance <- distance
  if (!is.null(seed)) args$seed <- seed
  res <- rlang::inject(tidydiversity::ord_fit(x, !!!args))
  id <- tv_mcp_store(res, "results", list(data_id = data_id))
  call <- sprintf(
    "ord <- tidydiversity::ord_fit(data, site = %s, species = %s%s, method = \"%s\"%s%s%s)",
    site, species, if (is.null(abundance)) "" else paste0(", abundance = ", abundance),
    method, if (is.null(transform)) "" else sprintf(", transform = \"%s\"", transform),
    if (is.null(distance)) "" else sprintf(", distance = \"%s\"", distance),
    if (is.null(seed)) "" else sprintf(", seed = %s", format(seed))
  )
  tv_mcp_text(
    sprintf("Ordination stored as %s. Call interpret with this id to explain it, or plot_result to draw it.", id),
    note,
    "",
    tv_text(res),
    "",
    # NMDS axes have no eigenvalues, so there is no table to show
    if (!is.null(res$axes) && !all(is.na(res$axes$explained))) tv_mcp_table(res$axes),
    "",
    tv_mcp_code(data_id, call)
  )
}

tv_mcp_epidemic_growth <- function(data_id, date, cases = NULL, unit = "day", window_start = NULL,
                                   window_end = NULL, family = "poisson", generation_mean = NULL,
                                   generation_sd = NULL) {
  tv_mcp_need("tidymapr", "for the epidemic_growth tool")
  x <- tv_mcp_get(data_id)$value
  tv_mcp_check_columns(x, list(date, cases))
  if (!inherits(x[[date]], "Date")) {
    cli::cli_abort("Column {.val {date}} must hold dates written as YYYY-MM-DD.")
  }
  if (xor(is.null(generation_mean), is.null(generation_sd))) {
    cli::cli_abort("Give both {.arg generation_mean} and {.arg generation_sd} to estimate R, or neither.")
  }
  as_day <- function(v, arg) {
    d <- as.Date(v, format = "%Y-%m-%d")
    if (is.na(d)) cli::cli_abort("{.arg {arg}} must be a date written as YYYY-MM-DD, not {.val {v}}.")
    d
  }
  dates <- x[[date]][!is.na(x[[date]])]
  window <- NULL
  if (!is.null(window_start) || !is.null(window_end)) {
    window <- c(
      if (is.null(window_start)) min(dates) else as_day(window_start, "window_start"),
      if (is.null(window_end)) max(dates) else as_day(window_end, "window_end")
    )
    if (window[1] >= window[2]) cli::cli_abort("{.arg window_start} must come before {.arg window_end}.")
  }
  cs <- if (is.null(cases)) NULL else rlang::sym(cases)
  args <- list(date = rlang::sym(date), cases = cs, unit = unit, family = family)
  if (!is.null(window)) args$window <- window
  if (!is.null(generation_mean)) {
    args$generation_mean <- generation_mean
    args$generation_sd <- generation_sd
  }
  res <- rlang::inject(tidymapr::epi_growth_rate(x, !!!args))
  id <- tv_mcp_store(res, "results", list(data_id = data_id))
  call <- sprintf(
    "g <- tidymapr::epi_growth_rate(data, date = %s%s%s, unit = \"%s\"%s%s)",
    date, if (is.null(cases)) "" else paste0(", cases = ", cases),
    if (is.null(window)) "" else sprintf(", window = as.Date(c(\"%s\", \"%s\"))", window[1], window[2]),
    unit, if (family == "poisson") "" else sprintf(", family = \"%s\"", family),
    if (is.null(generation_mean)) "" else sprintf(", generation_mean = %s, generation_sd = %s", format(generation_mean), format(generation_sd))
  )
  tv_mcp_text(
    sprintf("Growth rate stored as %s. Call interpret with this id to explain it.", id),
    "Only totals per time step are used; no individual records are returned.",
    tv_mcp_growth_shape(x, date, cases, unit, window),
    "",
    tv_mcp_table(res$estimates),
    "",
    tv_mcp_code(data_id, call)
  )
}

# Where the counts peak, so the assistant can fit the growth phase only: a
# single exponential over a rise and a fall gives a rate near zero.
tv_mcp_growth_shape <- function(x, date, cases, unit, window) {
  d <- x[[date]]
  n <- if (is.null(cases)) rep(1, length(d)) else x[[cases]]
  ok <- !is.na(d) & !is.na(n)
  d <- d[ok]
  n <- n[ok]
  step <- if (unit == "week") 7 else 1
  t0 <- min(d)
  k <- floor(as.numeric(d - t0) / step)
  tot <- vapply(seq(0, max(k)), function(i) sum(n[k == i]), 0)
  starts <- t0 + seq(0, max(k)) * step
  peak <- which.max(tot)
  first <- starts[1]
  last <- starts[length(starts)]
  txt <- sprintf(
    "The counts run from %s to %s in %d %ss and peak in the %s starting %s (step %d).",
    first, last, length(tot), unit, unit, starts[peak], peak
  )
  inside <- is.null(window) || (starts[peak] > window[1] && starts[peak] < window[2])
  if (peak > 2 && peak < length(tot) && inside) {
    txt <- c(txt, sprintf(paste(
      "Caution: the fitted period includes both the rise and the fall, so this rate mixes growth and decline.",
      "For the growth rate, call epidemic_growth again with window_start = \"%s\" and window_end = \"%s\"",
      "(the rise up to the %s before the peak), or a window the user chooses."
    ), first, starts[peak - 1], unit))
  }
  txt
}

tv_mcp_plot_result <- function(result_id, site_labels = TRUE, surface = NULL, species = NULL) {
  tv_mcp_need("ggplot2", "to draw results")
  stored <- tv_mcp_get(result_id, "results")
  res <- stored$value
  is_ord <- inherits(res, "td_ordination")
  if (!is_ord && !is.null(surface)) {
    cli::cli_abort("{.arg surface} can be drawn on an ordination only.")
  }
  has_autoplot <- tv_mcp_has_autoplot(res)
  if (!is_ord && is.null(stored$plot) && !has_autoplot) {
    cli::cli_abort("There is no plot for this kind of result ({.cls {class(res)[1]}}); describe its table instead.")
  }
  notes <- NULL
  if (is_ord) {
    site_vars <- setdiff(names(res$sites), c("site", grep("^axis", names(res$sites), value = TRUE)))
    if (!is.null(surface) && !surface %in% site_vars) {
      cli::cli_abort(c(
        "{.val {surface}} is not a site variable of this ordination.",
        i = if (length(site_vars)) "Site variables: {.val {site_vars}}." else "This ordination has no site variables."
      ))
    }
    if (!tv_mcp_is_installed("ggrepel")) {
      notes <- paste(
        "Labels may overlap: install ggrepel in R to place them apart, then draw the plot again:",
        tv_mcp_install_line("ggrepel")
      )
    }
  }
  out <- file.path(tv_mcp$dir, "tidyvisor-output")
  dir.create(out, showWarnings = FALSE)
  name <- paste0(result_id, ".png")
  k <- 1
  while (file.exists(file.path(out, name))) {
    k <- k + 1
    name <- sprintf("%s-%d.png", result_id, k)
  }
  file <- file.path(out, name)
  code <- NULL
  grDevices::png(file, width = 7, height = 5, units = "in", res = 100)
  ok <- FALSE
  on.exit(if (!ok) grDevices::dev.off(), add = TRUE)
  p <- if (is_ord) {
    args <- list(site_labels = isTRUE(site_labels))
    if (!is.null(surface)) args$surface <- rlang::sym(surface)
    if (!is.null(species)) args$species <- as.integer(species)
    code <- c(
      "R code for this plot, after the ordination:", "```r",
      sprintf(
        "ggplot2::autoplot(ord%s)",
        paste0(", ", names(args), " = ", vapply(args, function(a) if (is.integer(a)) as.character(a) else paste(deparse(a), collapse = ""), ""), collapse = "")
      ),
      "```"
    )
    rlang::inject(ggplot2::autoplot(res, !!!args))
  } else if (!is.null(stored$plot)) {
    # the plot template of an analysis tool, filled in when the result was
    # made from checked columns and values (see tv_mcp_run_analysis())
    env <- new.env(parent = baseenv())
    env$res <- res
    env$data <- if (!is.null(stored$data_id)) tv_mcp_get(stored$data_id)$value
    code <- c("R code for this plot, after the analysis:", "```r", stored$plot, "```")
    eval(parse(text = stored$plot, keep.source = FALSE)[[1]], env)
  } else {
    if (!is.null(stored$code)) code <- c("R code for this plot, after the analysis:", "```r", "ggplot2::autoplot(res)", "```")
    ggplot2::autoplot(res)
  }
  if (inherits(p, "ggplot")) print(p)
  grDevices::dev.off()
  ok <- TRUE
  list(
    tv_mcp_text(
      sprintf("Saved the plot of %s as tidyvisor-output/%s in the data folder.", result_id, name),
      notes,
      code
    ),
    ellmer::content_image_file(file, resize = "none")
  )
}

# ---- Tool definitions ---------------------------------------------------------

tv_mcp_tools <- function() {
  t <- ellmer::type_string
  n <- function(desc) ellmer::type_number(desc, required = FALSE)
  tool <- function(fun, name, description, arguments = list()) {
    ellmer::tool(
      tv_mcp_safely(fun),
      name = name, description = description, arguments = arguments,
      annotations = ellmer::tool_annotations(read_only_hint = name != "plot_result", open_world_hint = FALSE)
    )
  }
  rlang::list2(
    tool(tv_mcp_list_advisors, "list_advisors",
      "List tidyvisor's statistical advisors: which R packages are installed and the questions each answers. Call this first to see what analyses are available."
    ),
    tool(tv_mcp_load_data, "load_data",
      "Load a CSV, TSV or Excel file from the user's tidyvisor data folder. Returns a data id and the column names, types and missing values (not the data). Give only the file name, not a path.",
      list(file = t("File name inside the data folder, such as \"plots.csv\"."))
    ),
    tool(tv_mcp_advise, "advise",
      "Recommend the analysis for a loaded data set: what the data show, which method and test, which plots, and the R code. Call this before any analysis tool, and tell the user the reasons it gives.",
      list(
        data_id = t("Id returned by load_data."),
        question = t("A question from list_advisors (such as \"explore\", \"epidemic\", \"compare\", \"regression\"), or \"auto\".", required = FALSE),
        columns = t("Column roles as a JSON object, such as {\"abundance\": \"count\"} or {\"response\": \"height\", \"group\": \"habitat\"} or {\"date\": \"week\", \"cases\": \"n\"}.", required = FALSE)
      )
    ),
    tool(tv_mcp_interpret, "interpret",
      "Explain a stored result in plain sentences: what the numbers show, the tests, how to read the figure and what to report.",
      list(result_id = t("Id returned by an analysis tool, such as \"result1\"."))
    ),
    tool(tv_mcp_power, "power_analysis",
      "Sample size for a study before data are collected (tidyvisor::tv_power). Needs no data. Give the design and the smallest effect worth detecting.",
      list(
        design = ellmer::type_enum(c("two_groups", "paired", "groups", "proportions", "counts", "regression", "correlation", "sites"), "The study design."),
        delta = n("two_groups, paired, sites: difference in means worth detecting."),
        sd = n("two_groups, paired, groups, sites: standard deviation, same units as delta."),
        means = ellmer::type_array(ellmer::type_number(), "groups: expected means of three or more groups.", required = FALSE),
        p1 = n("proportions: expected proportion in group 1."),
        p2 = n("proportions: expected proportion in group 2."),
        mean1 = n("counts: expected mean count in the reference group."),
        ratio = n("counts: rate ratio worth detecting."),
        theta = n("counts: negative binomial size (smaller is more overdispersed); omit for Poisson."),
        r2 = n("regression: partial R squared of the predictors tested."),
        predictors = n("regression: total number of predictors."),
        r = n("correlation: correlation worth detecting."),
        icc = n("sites: intra-class correlation, the share of variance between sites."),
        per_site = n("sites: samples per site."),
        power = n("Target power, default 0.8."),
        alpha = n("Significance level, default 0.05.")
      )
    ),
    tool(tv_mcp_diversity, "diversity",
      "Hill numbers per site (species richness q = 0, exponential Shannon q = 1, inverse Simpson q = 2) with tidydiversity::div_hill(), for long-format community data with one row per site and species. Returns a result id for interpret and plot_result.",
      list(
        data_id = t("Id returned by load_data."),
        site = t("Column of site names. Default \"site\".", required = FALSE),
        species = t("Column of species names. Default \"species\".", required = FALSE),
        abundance = t("Column of counts; omit for presence-only data.", required = FALSE),
        q = ellmer::type_array(ellmer::type_number(), "Orders of q. Default [0, 1, 2].", required = FALSE)
      )
    ),
    tool(tv_mcp_ordination, "ordination",
      "Ordination of community composition with tidydiversity::ord_fit(). Use the method and transform that advise recommended. Returns the variation explained and a result id for interpret and plot_result.",
      list(
        data_id = t("Id returned by load_data."),
        site = t("Column of site names. Default \"site\".", required = FALSE),
        species = t("Column of species names. Default \"species\".", required = FALSE),
        abundance = t("Column of counts; omit for presence-only data.", required = FALSE),
        method = ellmer::type_enum(c("pca", "ca", "dca", "pcoa", "nmds"), "Ordination method. Default \"pca\".", required = FALSE),
        transform = t("Transformation of the counts, such as \"hellinger\". Omit for none.", required = FALSE),
        distance = ellmer::type_enum(tv_mcp_distances, "Dissimilarity for PCoA and NMDS, such as \"bray\" (Bray-Curtis, the default). Ignored by PCA, CA and DCA.", required = FALSE),
        seed = ellmer::type_integer("Random seed for NMDS, so the result can be repeated. Default 1.", required = FALSE)
      )
    ),
    tool(tv_mcp_epidemic_growth, "epidemic_growth",
      "Exponential growth rate and doubling time of case counts over time with tidymapr::epi_growth_rate(). Fit the growth phase only: the result says when the counts peak, and if the fitted period includes the fall it says which window to use instead. Use the family that advise recommended. Returns aggregates only.",
      list(
        data_id = t("Id returned by load_data."),
        date = t("Column of dates (YYYY-MM-DD)."),
        cases = t("Column of case counts per date; omit if each row is one case.", required = FALSE),
        unit = ellmer::type_enum(c("day", "week"), "Time step of the rate. Default \"day\".", required = FALSE),
        window_start = t("First date of the growth phase to fit (YYYY-MM-DD). Default the first date.", required = FALSE),
        window_end = t("Last date of the growth phase to fit (YYYY-MM-DD). Default the last date.", required = FALSE),
        family = ellmer::type_enum(c("poisson", "negbin"), "Count model: \"negbin\" (negative binomial) for overdispersed counts. Default \"poisson\".", required = FALSE),
        generation_mean = n("Mean generation (serial) interval, in units of unit, to estimate the reproduction number R. Give with generation_sd."),
        generation_sd = n("Standard deviation of the generation interval, in units of unit.")
      )
    ),
    tool(tv_mcp_plot_result, "plot_result",
      "Draw a stored result: an ordination, Hill numbers, a growth curve, or the result of an analysis tool that says it can be drawn. Saves a PNG file in the data folder's tidyvisor-output folder and returns the picture. For an ordination, sites are labelled, and a numeric site variable such as elevation can be drawn as contours.",
      list(
        result_id = t("Id returned by an analysis tool."),
        site_labels = ellmer::type_boolean("Ordinations: label the sites. Default true.", required = FALSE),
        surface = t("Ordinations: a numeric site variable, such as \"elevation\", drawn as fitted contours over the diagram.", required = FALSE),
        species = ellmer::type_integer("Ordinations: how many species to draw and label, those best represented. Default 10.", required = FALSE)
      )
    ),
    # the analysis tools of the other companions, one for each entry of
    # the table in mcp-analyses.R
    !!!tv_mcp_analysis_tools()
  )
}

# nolint end
