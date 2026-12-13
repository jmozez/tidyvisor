skip_if_not_installed("jsonlite")

test_that("the CRC-32 of the zip writer is the standard one", {
  expect_identical(tv_crc32(charToRaw("123456789")), 3421780262) # 0xCBF43926
  expect_identical(tv_crc32(raw(0)), 0)
})

test_that("tv_mcp_bundle() writes a bundle that unzips to a valid manifest", {
  skip_if_not_installed("ellmer", "0.4.0")
  dir <- withr::local_tempdir()
  file <- file.path(dir, "tidyvisor.mcpb")
  expect_message(out <- tv_mcp_bundle(file, dir = dir, rscript = "/opt/R/bin/Rscript"), "Wrote")
  expect_identical(out, file)
  listed <- utils::unzip(file, list = TRUE)$Name
  expect_true(all(c("manifest.json", "server/tidyvisor-server.R") %in% listed))

  ex <- file.path(dir, "x")
  utils::unzip(file, exdir = ex)
  m <- jsonlite::fromJSON(file.path(ex, "manifest.json"), simplifyVector = FALSE)
  expect_identical(m$manifest_version, "0.3")
  expect_identical(m$name, "tidyvisor")
  expect_identical(m$version, as.character(utils::packageVersion("tidyvisor")))
  expect_identical(m$server$type, "binary")
  expect_identical(m$server$entry_point, "server/tidyvisor-server.R")
  expect_identical(m$server$mcp_config$command, "/opt/R/bin/Rscript")
  expect_identical(
    unlist(m$server$mcp_config$args),
    c("${__dirname}/server/tidyvisor-server.R", "${user_config.data_dir}")
  )
  expect_identical(m$user_config$data_dir$type, "directory")
  expect_true(m$user_config$data_dir$required)
  expect_identical(m$user_config$data_dir$default, normalizePath(dir, winslash = "/"))
  tools <- vapply(m$tools, `[[`, "", "name")
  expect_identical(tools, vapply(tv_mcp_tools(), function(t) t@name, ""))
  expect_true(all(nzchar(vapply(m$tools, `[[`, "", "description"))))
  # the fields the MCPB manifest requires
  expect_true(all(c("name", "version", "description", "author", "server") %in% names(m)))

  script <- readLines(file.path(ex, "server", "tidyvisor-server.R"))
  expect_true(any(grepl("tidyvisor::tv_mcp_server(dir = ", script, fixed = TRUE)))
})

test_that("the bundle's script starts the server on the folder it is given", {
  skip_if_not_installed("ellmer", "0.4.0")
  dir <- withr::local_tempdir()
  file <- suppressMessages(tv_mcp_bundle(file.path(dir, "t.mcpb"), dir = dir))
  ex <- file.path(dir, "x")
  utils::unzip(file, exdir = ex)
  called <- NULL
  local_mocked_bindings(tv_mcp_server = function(dir = getwd(), ...) called <<- dir)
  # run the script as Rscript would, with the folder as its argument
  env <- new.env()
  env$commandArgs <- function(trailingOnly = FALSE) "C:/data/folder" # nolint: object_name_linter.
  eval(parse(file.path(ex, "server", "tidyvisor-server.R")), env)
  expect_identical(called, "C:/data/folder")
})

test_that("the bundle needs a .mcpb file name", {
  expect_error(tv_mcp_bundle("tidyvisor.zip"), ".mcpb")
})
