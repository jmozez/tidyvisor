# nolint start: line_length_linter. Descriptions read better unbroken.

#' Make a one-click Claude Desktop extension for the tidyvisor MCP server
#'
#' @description
#' **Experimental.** `tv_mcp_bundle()` writes `tidyvisor.mcpb`, an [MCP
#' Bundle](https://github.com/modelcontextprotocol/mcpb) that installs the
#' tidyvisor MCP server in Claude Desktop with a double click, so that no
#' setting has to be edited by hand. Run it once in R on the computer where
#' Claude Desktop runs, then open the file:
#'
#' ```r
#' tidyvisor::tv_mcp_bundle()
#' ```
#'
#' Claude Desktop shows the tools, asks for the data folder (the one folder
#' the assistant may read files from) and starts the server with this
#' computer's R. R and the packages stay on the computer: the bundle holds
#' only a two-line script that starts [tv_mcp_server()], the settings and the
#' icon, so it does not replace installing R, tidyvisor and the packages its
#' tools need (see [tv_mcp_server()]). The bundle names the R found on this
#' computer, so make it again after installing a new version of R.
#'
#' Other assistants do not open `.mcpb` files; [tv_mcp_config()] gives their
#' settings.
#'
#' @param file Where to write the bundle. A name ending in `.mcpb`.
#' @param dir The data folder Claude Desktop suggests; it can be changed when
#'   the extension is installed and later in its settings. Defaults to a
#'   folder `tidyvisor-data` in the home folder.
#' @param rscript The R that runs the server, as a full path to `Rscript`
#'   (used as given). Defaults to the `Rscript` of the R running this
#'   function.
#' @return The path of the bundle, invisibly.
#' @seealso [tv_mcp_server()], [tv_mcp_config()]
#' @export
#' @examplesIf rlang::is_installed("jsonlite")
#' bundle <- tv_mcp_bundle(file.path(tempdir(), "tidyvisor.mcpb"))
#' # Open the file to install it in Claude Desktop
#' utils::unzip(bundle, list = TRUE)
tv_mcp_bundle <- function(file = "tidyvisor.mcpb", dir = NULL, rscript = NULL) {
  rlang::check_installed("jsonlite", reason = "to write the bundle.")
  if (!rlang::is_string(file) || !grepl("\\.mcpb$", file)) {
    cli::cli_abort("{.arg file} must be a file name ending in {.val .mcpb}.")
  }
  os <- tv_os()
  if (is.null(rscript)) {
    rscript <- file.path(R.home("bin"), if (os == "windows") "Rscript.exe" else "Rscript")
    rscript <- normalizePath(rscript, winslash = "/", mustWork = FALSE)
  }
  if (is.null(dir)) {
    dir <- "${HOME}/tidyvisor-data"
  } else {
    dir <- normalizePath(path.expand(dir), winslash = "/", mustWork = FALSE)
  }
  files <- list(
    "manifest.json" = charToRaw(tv_mcp_manifest(rscript, dir, os)),
    "server/tidyvisor-server.R" = charToRaw(paste(
      "# Started by Claude Desktop with the data folder chosen for the extension",
      "args <- commandArgs(trailingOnly = TRUE)",
      "tidyvisor::tv_mcp_server(dir = if (length(args)) args[[1]] else getwd())",
      "",
      sep = "\n"
    ))
  )
  icon <- system.file("help", "figures", "logo.png", package = "tidyvisor")
  if (nzchar(icon)) files[["icon.png"]] <- readBin(icon, "raw", file.size(icon))
  tv_zip_write(file, files)
  cli::cli_inform(c(
    "v" = "Wrote {.file {file}}.",
    "i" = "Open it to install tidyvisor in Claude Desktop, and choose the data folder when asked.",
    "i" = "The extension runs {.file {rscript}}; make the bundle again after installing a new version of R."
  ))
  invisible(file)
}

tv_mcp_manifest <- function(rscript, dir, os) {
  tools <- lapply(tv_mcp_tool_list(), function(t) list(name = t$name, description = t$description))
  platform <- c(windows = "win32", macos = "darwin", linux = "linux")[[os]]
  icon <- nzchar(system.file("help", "figures", "logo.png", package = "tidyvisor"))
  manifest <- list(
    manifest_version = "0.3",
    name = "tidyvisor",
    display_name = "tidyvisor",
    version = as.character(utils::packageVersion("tidyvisor")),
    description = "A statistical advisor in R: advice on design and analysis, analyses with the tidy* packages, and results explained in plain sentences.",
    long_description = paste(
      "tidyvisor advises on study design, sample size and the analysis, runs analyses with the tidy* family of R packages",
      "(community ecology, spatial epidemiology, epidemiology, soils, meta-analysis, populations, biotechnology and invasions)",
      "on data files in one folder, and explains the results. R does the statistics on this computer; the assistant",
      "sees column names, summaries and results, never the rows of the data. Needs R with tidyvisor and the packages",
      "its tools use: see https://tidyvisor.in4metrix.dev/articles/claude.html."
    ),
    author = list(name = "Jimmy Moses", url = "https://github.com/jmozez"),
    homepage = "https://tidyvisor.in4metrix.dev/",
    documentation = "https://tidyvisor.in4metrix.dev/articles/claude.html",
    support = "https://github.com/jmozez/tidyvisor/issues",
    repository = list(type = "git", url = "https://github.com/jmozez/tidyvisor"),
    license = "MIT",
    keywords = c("statistics", "R", "ecology", "epidemiology", "meta-analysis"),
    server = list(
      type = "binary",
      entry_point = "server/tidyvisor-server.R",
      mcp_config = list(
        command = rscript,
        args = c("${__dirname}/server/tidyvisor-server.R", "${user_config.data_dir}"),
        env = structure(list(), names = character())
      )
    ),
    tools = tools,
    user_config = list(
      data_dir = list(
        type = "directory",
        title = "Data folder",
        description = "The one folder whose CSV and Excel files the assistant may read. Plots are saved in its tidyvisor-output folder.",
        required = TRUE,
        default = dir
      )
    ),
    compatibility = list(platforms = list(platform))
  )
  if (icon) manifest$icon <- "icon.png"
  as.character(jsonlite::toJSON(manifest, auto_unbox = TRUE, pretty = TRUE))
}

# The tools' names and descriptions, without starting a server
tv_mcp_tool_list <- function() {
  if (rlang::is_installed("ellmer")) {
    return(lapply(tv_mcp_tools(), function(t) list(name = t@name, description = t@description)))
  }
  fixed <- c("list_advisors", "load_data", "advise", "interpret", "power_analysis", "diversity", "ordination", "epidemic_growth", "plot_result")
  c(
    lapply(fixed, function(n) list(name = n, description = "")),
    lapply(tv_mcp_analyses(), function(s) list(name = s$name, description = s$description))
  )
}

# ---- A zip file in base R --------------------------------------------------------
#
# utils::zip() needs a zip program, which Windows does not have, so the
# bundle is written here: files stored without compression, which every
# unzip reads. The files of a bundle are small.

tv_crc_table <- local({
  tab <- NULL
  function() {
    if (is.null(tab)) {
      # each entry as two 16-bit halves, since R's bit operations are 31-bit
      tab <<- t(vapply(0:255, function(n) {
        hi <- 0
        lo <- n
        for (k in 1:8) {
          if (bitwAnd(lo, 1L)) {
            lo <- bitwOr(bitwShiftR(lo, 1L), bitwShiftL(bitwAnd(hi, 1L), 15L))
            hi <- bitwShiftR(hi, 1L)
            hi <- bitwXor(hi, 0xEDB8)
            lo <- bitwXor(lo, 0x8320)
          } else {
            lo <- bitwOr(bitwShiftR(lo, 1L), bitwShiftL(bitwAnd(hi, 1L), 15L))
            hi <- bitwShiftR(hi, 1L)
          }
        }
        c(hi, lo)
      }, c(0, 0)))
    }
    tab
  }
})

# CRC-32 of raw bytes, as a double
tv_crc32 <- function(bytes) {
  tab <- tv_crc_table()
  hi <- 0xFFFF
  lo <- 0xFFFF
  for (b in as.integer(bytes)) {
    i <- bitwAnd(bitwXor(lo, b), 0xFF) + 1L
    lo <- bitwOr(bitwShiftR(lo, 8L), bitwShiftL(bitwAnd(hi, 0xFF), 8L))
    hi <- bitwShiftR(hi, 8L)
    hi <- bitwXor(hi, tab[i, 1])
    lo <- bitwXor(lo, tab[i, 2])
  }
  bitwXor(hi, 0xFFFF) * 65536 + bitwXor(lo, 0xFFFF)
}

tv_le <- function(x, n) {
  out <- raw(n)
  for (i in seq_len(n)) {
    out[i] <- as.raw(x %% 256)
    x <- x %/% 256
  }
  out
}

tv_zip_write <- function(path, files) {
  local <- list()
  central <- list()
  offset <- 0
  for (nm in names(files)) {
    data <- files[[nm]]
    name <- charToRaw(enc2utf8(nm))
    crc <- tv_le(tv_crc32(data), 4)
    size <- tv_le(length(data), 4)
    # version 2.0, flag bit 11 (UTF-8 names), stored, time 00:00, date 1 Jan 1980
    common <- c(tv_le(20, 2), tv_le(2048, 2), tv_le(0, 2), tv_le(0, 2), tv_le(33, 2), crc, size, size, tv_le(length(name), 2))
    header <- c(as.raw(c(0x50, 0x4b, 0x03, 0x04)), common, tv_le(0, 2), name)
    local[[nm]] <- c(header, data)
    central[[nm]] <- c(
      as.raw(c(0x50, 0x4b, 0x01, 0x02)), tv_le(20, 2), common,
      tv_le(0, 2), tv_le(0, 2), tv_le(0, 2), tv_le(0, 2), tv_le(0, 4), tv_le(offset, 4), name
    )
    offset <- offset + length(local[[nm]])
  }
  cd <- unlist(central, use.names = FALSE)
  end <- c(
    as.raw(c(0x50, 0x4b, 0x05, 0x06)), tv_le(0, 2), tv_le(0, 2),
    tv_le(length(files), 2), tv_le(length(files), 2), tv_le(length(cd), 4), tv_le(offset, 4), tv_le(0, 2)
  )
  writeBin(c(unlist(local, use.names = FALSE), cd, end), path)
  invisible(path)
}

# nolint end
