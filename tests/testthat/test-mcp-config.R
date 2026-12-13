skip_if_not_installed("jsonlite")

rs <- "/opt/R/bin/Rscript"

test_that("tv_mcp_config() writes each assistant's setting", {
  for (client in c("claude_desktop", "grok_build", "gemini_cli")) {
    expect_output(cfg <- tv_mcp_config(client, dir = "/data/frogs", rscript = rs, os = "linux"))
    x <- jsonlite::fromJSON(cfg$text, simplifyVector = FALSE)
    entry <- x$mcpServers$tidyvisor
    expect_identical(entry$command, rs)
    expect_identical(entry$args[[2]], "tidyvisor::tv_mcp_server(dir = '/data/frogs')")
  }

  expect_output(cfg <- tv_mcp_config("vscode", dir = "/data/frogs", rscript = rs, os = "linux"))
  entry <- jsonlite::fromJSON(cfg$text, simplifyVector = FALSE)$mcpServers$tidyvisor
  expect_identical(entry$type, "stdio")
  expect_identical(cfg$file, ".mcp.json in the workspace folder")

  expect_output(
    cfg <- tv_mcp_config("posit_assistant", dir = "/data/frogs", rscript = rs, os = "linux")
  )
  entry <- jsonlite::fromJSON(cfg$text, simplifyVector = FALSE)$mcpServers$tidyvisor
  expect_identical(entry$type, "local")
  expect_identical(unlist(entry$command)[1:2], c(rs, "-e"))

  expect_output(
    cfg <- tv_mcp_config("claude_code", dir = "/data/frogs", rscript = rs, os = "linux"),
    "Run this in a terminal"
  )
  expect_identical(
    cfg$text,
    paste0(
      "claude mcp add --transport stdio --scope user tidyvisor -- \"/opt/R/bin/Rscript\" ",
      "-e \"tidyvisor::tv_mcp_server(dir = '/data/frogs')\""
    )
  )
})

test_that("tv_mcp_config() knows where each setting goes on each system", {
  win <- "C:\\Program Files\\R\\R-4.6.2\\bin\\Rscript.exe"
  expect_output(cfg <- tv_mcp_config("claude_desktop", rscript = win, os = "windows"))
  expect_identical(cfg$file, "%APPDATA%\\Claude\\claude_desktop_config.json")
  # Windows paths keep their backslashes, escaped in the JSON text
  expect_identical(jsonlite::fromJSON(cfg$text)$mcpServers$tidyvisor$command, win)
  expect_match(cfg$text, "C:\\\\Program Files", fixed = TRUE)

  expect_output(cfg <- tv_mcp_config("claude_desktop", rscript = rs, os = "macos"))
  expect_identical(cfg$file, "~/Library/Application Support/Claude/claude_desktop_config.json")
  expect_output(cfg <- tv_mcp_config("grok_build", rscript = win, os = "windows"))
  expect_identical(cfg$file, "%USERPROFILE%\\.cursor\\mcp.json")
  expect_output(cfg <- tv_mcp_config("gemini_cli", rscript = rs, os = "linux"))
  expect_identical(cfg$file, "~/.gemini/settings.json")

  expect_error(tv_mcp_config("chatgpt"), "client")
  expect_error(tv_mcp_config("vscode", os = "beos"), "os")
})

test_that("the default data folder is tidyvisor-data in the home folder", {
  withr::local_envvar(HOME = "/home/someone", USERPROFILE = "C:/Users/someone")
  expect_output(cfg <- tv_mcp_config("grok_build", rscript = rs, os = "linux"))
  expect_match(cfg$text, "dir = '/home/someone/tidyvisor-data'", fixed = TRUE)
  expect_output(cfg <- tv_mcp_config("grok_build", rscript = rs, os = "windows"))
  expect_match(cfg$text, "dir = 'C:/Users/someone/tidyvisor-data'", fixed = TRUE)
})

test_that("a Windows data folder is written with forward slashes", {
  expect_output(cfg <- tv_mcp_config(
    "claude_desktop", dir = "C:\\Users\\you\\data", rscript = rs, os = "windows"
  ))
  if (tv_os() != "windows") {
    expect_match(cfg$text, "dir = 'C:/Users/you/data'", fixed = TRUE)
  } else {
    expect_match(tolower(cfg$text), "c:/users/you/data", fixed = TRUE)
  }
})
