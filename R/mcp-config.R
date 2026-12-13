# nolint start: line_length_linter. File locations read better unbroken.

tv_mcp_clients <- c(
  "claude_desktop", "claude_code", "vscode", "grok_build", "gemini_cli", "posit_assistant"
)

#' Set up the tidyvisor MCP server in an AI assistant
#'
#' @description
#' **Experimental.** `tv_mcp_config()` prints what to add to an AI
#' assistant so that it starts [tv_mcp_server()], with the full path to
#' `Rscript` on this computer and your data folder filled in, and says
#' where it goes on this operating system (Windows, macOS or Linux).
#'
#' | `client` | Assistant | Where the setting goes |
#' |---|---|---|
#' | `"claude_desktop"` | Claude Desktop | `claude_desktop_config.json` (Settings, Developer, Edit Config) |
#' | `"claude_code"` | Claude Code | a `claude mcp add` command |
#' | `"vscode"` | VS Code with GitHub Copilot | `.mcp.json` in the workspace |
#' | `"grok_build"` | Grok Build (formerly Cursor) | `~/.cursor/mcp.json` |
#' | `"gemini_cli"` | Gemini CLI | `~/.gemini/settings.json` |
#' | `"posit_assistant"` | Posit Assistant in Positron | `~/.posit/assistant/settings.json` |
#'
#' These assistants start a local server themselves. ChatGPT accepts only
#' remote MCP servers reached through a web address, so it cannot start
#' tidyvisor on your computer.
#'
#' @param client The assistant (see the table).
#' @param dir The data folder the assistant may read files from. By default
#'   `tidyvisor-data` in your home folder (`USERPROFILE` on Windows).
#' @param rscript Full path to `Rscript`. By default the one of the R
#'   session you run this in.
#' @param os The operating system the setting is for: `"windows"`,
#'   `"macos"` or `"linux"`. By default this computer's.
#' @return A list with `file` (where the setting goes) and `text` (what to
#'   add), printed and returned invisibly.
#' @export
#' @examplesIf rlang::is_installed("jsonlite")
#' tv_mcp_config("claude_desktop")
#' tv_mcp_config("vscode", dir = "~/tidyvisor-data")
tv_mcp_config <- function(client = tv_mcp_clients, dir = NULL, rscript = NULL, os = NULL) {
  client <- rlang::arg_match(client, tv_mcp_clients)
  os <- os %||% tv_os()
  os <- rlang::arg_match0(os, c("windows", "macos", "linux"), "os")
  rlang::check_installed("jsonlite", reason = "to write the setting.")
  if (is.null(rscript)) {
    rscript <- file.path(R.home("bin"), if (os == "windows") "Rscript.exe" else "Rscript")
    rscript <- normalizePath(rscript, winslash = "\\", mustWork = FALSE)
  }
  if (is.null(dir)) {
    home <- Sys.getenv(if (os == "windows") "USERPROFILE" else "HOME", path.expand("~"))
    dir <- file.path(home, "tidyvisor-data")
  }
  # forward slashes work in R on every system and need no escaping; a path
  # for another system is left as given, since this one cannot resolve it
  dir <- if (os == tv_os()) {
    normalizePath(path.expand(dir), winslash = "/", mustWork = FALSE)
  } else {
    gsub("\\\\", "/", dir)
  }
  expr <- sprintf("tidyvisor::tv_mcp_server(dir = '%s')", dir)

  entry <- switch(client,
    vscode = list(type = "stdio", command = rscript, args = c("-e", expr)),
    posit_assistant = list(type = "local", command = c(rscript, "-e", expr)),
    list(command = rscript, args = c("-e", expr))
  )
  text <- if (client == "claude_code") {
    sprintf("claude mcp add --transport stdio --scope user tidyvisor -- \"%s\" -e \"%s\"", rscript, expr)
  } else {
    as.character(jsonlite::toJSON(
      list(mcpServers = list(tidyvisor = entry)),
      auto_unbox = TRUE, pretty = TRUE
    ))
  }
  file <- tv_mcp_config_file(client, os)
  cat(
    if (client == "claude_code") "Run this in a terminal:" else paste0("Add this to ", file, ":"),
    "",
    text,
    "",
    if (client != "claude_code") {
      "If the file already has settings, keep them and add \"mcpServers\" next to them; if it already has \"mcpServers\", add only the \"tidyvisor\" entry inside it. Then restart the assistant."
    },
    sep = "\n"
  )
  invisible(list(file = file, text = text))
}

tv_os <- function() {
  if (.Platform$OS.type == "windows") {
    "windows"
  } else if (identical(Sys.info()[["sysname"]], "Darwin")) {
    "macos"
  } else {
    "linux"
  }
}

tv_mcp_config_file <- function(client, os) {
  switch(client,
    claude_desktop = switch(os,
      windows = "%APPDATA%\\Claude\\claude_desktop_config.json",
      macos = "~/Library/Application Support/Claude/claude_desktop_config.json",
      linux = "claude_desktop_config.json (in Claude Desktop: Settings, Developer, Edit Config)"
    ),
    claude_code = "Claude Code's user settings, through claude mcp add",
    vscode = ".mcp.json in the workspace folder",
    grok_build = if (os == "windows") "%USERPROFILE%\\.cursor\\mcp.json" else "~/.cursor/mcp.json",
    gemini_cli = if (os == "windows") "%USERPROFILE%\\.gemini\\settings.json" else "~/.gemini/settings.json",
    posit_assistant = if (os == "windows") "%USERPROFILE%\\.posit\\assistant\\settings.json" else "~/.posit/assistant/settings.json"
  )
}

# nolint end
