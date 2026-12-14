skip_if_not_installed("ellmer", "0.4.0")
skip_if_not_installed("jsonlite")

# A data folder with community data and case counts, as the user would have
mcp_folder <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  if (rlang::is_installed("tidydiversity")) {
    utils::write.csv(tidydiversity::png_frogs, file.path(dir, "frogs.csv"), row.names = FALSE)
  }
  cases <- data.frame(
    week = format(seq(as.Date("2024-01-01"), by = "week", length.out = 12)),
    n = c(2, 3, 5, 4, 9, 12, 15, 24, 30, 41, 60, 77)
  )
  utils::write.csv(cases, file.path(dir, "cases.csv"), row.names = FALSE)
  writeLines("secret", file.path(dir, "notes.R"))
  tv_mcp_setup(dir)
  dir
}

# What the assistant sees: the text of a tool result, or its error
tool_text <- function(res) {
  if (inherits(res, "ellmer::ContentToolResult")) {
    return(paste("ERROR:", res@error))
  }
  if (is.list(res)) res <- res[[1]]
  res
}

test_that("the server serves the phase 1 tools, none of which runs code", {
  tools <- tv_mcp_tools()
  expect_length(tools, 9 + length(tv_mcp_analyses()))
  expect_true(all(vapply(tools, inherits, TRUE, "ellmer::ToolDef")))
  nms <- vapply(tools, function(t) t@name, "")
  expect_true(all(c(
    "list_advisors", "load_data", "advise", "interpret", "power_analysis",
    "diversity", "ordination", "epidemic_growth", "plot_result"
  ) %in% nms))
  expect_false(any(grepl("eval|run_r|code", nms)))
})

test_that("the data folder must exist", {
  expect_error(tv_mcp_setup(file.path(tempdir(), "no-such-folder")), "existing folder")
})

test_that("files outside the data folder, or of other kinds, are refused", {
  dir <- mcp_folder()
  outside <- withr::local_tempfile(fileext = ".csv")
  writeLines("a,b\n1,2", outside)

  expect_error(tv_mcp_path("../x.csv"), "no file|outside")
  expect_error(tv_mcp_path(outside), "no file|outside")
  expect_error(tv_mcp_path("notes.R"), "Only CSV")
  expect_error(tv_mcp_path("missing.csv"), "no file")
  expect_error(tv_mcp_path(""), "name of a file")

  rel <- file.path("..", basename(dirname(outside)), basename(outside))
  if (file.exists(file.path(dir, rel))) {
    expect_error(tv_mcp_path(rel), "outside")
  }

  skip_on_os("windows")
  file.symlink(outside, file.path(dir, "link.csv"))
  expect_error(tv_mcp_path("link.csv"), "outside")
})

test_that("load_data returns the columns, not the values", {
  skip_if_not_installed("tidydiversity")
  mcp_folder()
  load <- tv_mcp_safely(tv_mcp_load_data)
  out <- tool_text(load(file = "frogs.csv"))
  expect_match(out, "data id data1: 92 rows, 7 columns", fixed = TRUE)
  expect_match(out, "scientific_name")
  expect_no_match(out, "Cornufer")
  expect_no_match(out, "FR01")

  out2 <- tool_text(load(file = "cases.csv"))
  expect_match(out2, "data2")
  expect_identical(class(tv_mcp_get("data2")$value$week), "Date")
})

test_that("errors come back as tool errors the assistant can read", {
  mcp_folder()
  load <- tv_mcp_safely(tv_mcp_load_data)
  advise_tool <- tv_mcp_safely(tv_mcp_advise)
  expect_match(tool_text(load(file = "../etc/passwd.csv")), "^ERROR:")
  expect_match(tool_text(advise_tool(data_id = "data9")), "no data set with id")
  load(file = "cases.csv")
  expect_match(
    tool_text(advise_tool(data_id = "data1", columns = "{\"cases\": \"count\"}")),
    "Column .*count.* not in the data"
  )
  expect_match(tool_text(advise_tool(data_id = "data1", columns = "[\"n\"]")), "JSON object")
})

test_that("tools print nothing on stdout, which carries the protocol", {
  mcp_folder()
  noisy <- tv_mcp_safely(function() {
    print("noise")
    cat("more noise\n")
    "the answer"
  })
  expect_silent(res <- noisy())
  expect_identical(res, "the answer")

  warns <- tv_mcp_safely(function() {
    warning("first")
    warning("first")
    "result"
  })
  expect_silent(res <- warns())
  expect_identical(res, "result\nWarnings from R:\n* first")
})

test_that("list_advisors and power_analysis need no data", {
  mcp_folder()
  out <- tool_text(tv_mcp_safely(tv_mcp_list_advisors)())
  expect_match(out, "stats (installed)", fixed = TRUE)
  expect_match(out, "power")

  power <- tv_mcp_safely(tv_mcp_power)
  out <- tool_text(power(design = "two_groups", delta = 5, sd = 8))
  expect_match(out, "Needed: 42 samples per group", fixed = TRUE)
  out <- tool_text(power(design = "groups", means = c(10, 12, 15), sd = 4))
  expect_match(out, "samples per group")
  expect_match(tool_text(power(design = "two_groups", delta = 5)), "^ERROR:")
})

test_that("advise takes column names as text", {
  skip_if_not_installed("tidydiversity")
  skip_if_not_installed("vegan")
  mcp_folder()
  tv_mcp_load_data("frogs.csv")
  out <- tool_text(tv_mcp_safely(tv_mcp_advise)(
    data_id = "data1", columns = "{\"abundance\": \"abundance\"}"
  ))
  expect_match(out, "What the data show")
  expect_match(out, "Gradient length")
})

test_that("diversity, ordination, interpret and plot_result work on community data", {
  skip_if_not_installed("tidydiversity")
  skip_if_not_installed("vegan")
  skip_if_not_installed("ggplot2")
  dir <- mcp_folder()
  tv_mcp_load_data("frogs.csv")

  div <- tool_text(tv_mcp_safely(tv_mcp_diversity)(data_id = "data1", abundance = "abundance"))
  expect_match(div, "stored as result1")
  expect_match(div, "MW0200")
  expect_match(
    div,
    "div_hill(data, site = site, species = species, abundance = abundance, q = c(0, 1, 2))",
    fixed = TRUE
  )
  expect_match(div, "read.csv(\"frogs.csv\")", fixed = TRUE)
  expect_match(div, "Call interpret with this id")

  # interpret explains Hill numbers, with code for the next steps on the
  # columns the diversity tool was given
  hint <- tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1"))
  expect_match(hint, "## Comparing the sites", fixed = TRUE)
  expect_match(hint, "Richness: highest at MW1700, with 18; lowest at MW3700, with 2", fixed = TRUE)
  expect_match(
    hint,
    "tidydiversity::div_standardise(data, site = site, species = species, abundance = abundance)",
    fixed = TRUE
  )
  expect_match(hint, "```r", fixed = TRUE)

  ord <- tool_text(tv_mcp_safely(tv_mcp_ordination)(
    data_id = "data1", abundance = "abundance", transform = "hellinger"
  ))
  expect_match(ord, "stored as result2")
  expect_match(ord, "PC1 27.1%", fixed = TRUE)

  int <- tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result2"))
  expect_match(int, "principal component analysis")

  pic <- tv_mcp_safely(tv_mcp_plot_result)(result_id = "result2")
  expect_type(pic, "list")
  expect_s3_class(pic[[2]], "ellmer::ContentImageInline")
  expect_identical(pic[[2]]@type, "image/png")
  expect_true(file.exists(file.path(dir, "tidyvisor-output", "result2.png")))

  interpret_tool <- tv_mcp_safely(tv_mcp_interpret)
  expect_match(tool_text(interpret_tool(result_id = "result9")), "no result with id")
})

test_that("epidemic_growth returns the rate and doubling time", {
  skip_if_not_installed("tidymapr")
  mcp_folder()
  tv_mcp_load_data("cases.csv")
  grow <- tv_mcp_safely(tv_mcp_epidemic_growth)
  out <- tool_text(grow(data_id = "data1", date = "week", cases = "n", unit = "week"))
  expect_match(out, "growth_rate")
  expect_match(out, "doubling_time")
  expect_match(out, "0.3236", fixed = TRUE)
  expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1")), "doubl")
  expect_match(tool_text(grow(data_id = "data1", date = "n", cases = "n")), "must hold dates")
})

test_that("epidemic_growth fits a window and warns when the counts rise and fall", {
  skip_if_not_installed("tidymapr")
  dir <- mcp_folder()
  # a rise to a peak on 27 January, then a fall (the 1978 boarding school)
  flu <- data.frame(
    date = format(seq(as.Date("1978-01-22"), by = "day", length.out = 14)),
    in_bed = c(3, 8, 26, 76, 225, 298, 258, 233, 189, 128, 68, 29, 14, 4)
  )
  utils::write.csv(flu, file.path(dir, "flu.csv"), row.names = FALSE)
  tv_mcp_load_data("flu.csv")
  grow <- tv_mcp_safely(tv_mcp_epidemic_growth)

  whole <- tool_text(grow(data_id = "data1", date = "date", cases = "in_bed"))
  expect_match(whole, "peak in the day starting 1978-01-27", fixed = TRUE)
  expect_match(whole, "window_start = \"1978-01-22\" and window_end = \"1978-01-26\"", fixed = TRUE)

  rise <- tool_text(grow(
    data_id = "data1", date = "date", cases = "in_bed",
    window_start = "1978-01-22", window_end = "1978-01-26"
  ))
  expect_no_match(rise, "Caution")
  expect_match(rise, "growth_rate +1\\.09")
  expect_match(rise, "window = as.Date(c(\"1978-01-22\", \"1978-01-26\"))", fixed = TRUE)
  expect_equal(
    tv_mcp_get("result2", "results")$value$estimates$estimate,
    tidymapr::epi_growth_rate(
      transform(flu, date = as.Date(date)), date = date, cases = in_bed,
      window = as.Date(c("1978-01-22", "1978-01-26"))
    )$estimates$estimate
  )

  expect_match(
    tool_text(grow(
      data_id = "data1", date = "date", cases = "in_bed", window_start = "22/01/1978"
    )),
    "must be a date written as YYYY-MM-DD"
  )
  expect_match(
    tool_text(grow(data_id = "data1", date = "date", cases = "in_bed", generation_mean = 2)),
    "Give both"
  )
  # a series still rising has no caution
  tv_mcp_load_data("cases.csv")
  still_rising <- grow(data_id = "data2", date = "week", cases = "n", unit = "week")
  expect_no_match(tool_text(still_rising), "Caution")
})

test_that("interpret repeats the warnings given when the result was made", {
  skip_if_not_installed("tidydiversity")
  skip_if_not_installed("vegan")
  mcp_folder()
  tv_mcp_load_data("frogs.csv")
  tv_mcp_safely(tv_mcp_ordination)(data_id = "data1", abundance = "abundance", method = "nmds")
  int <- tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1"))
  expect_match(int, "^Caution: R gave these warnings")
  expect_match(int, "* stress is (nearly) zero", fixed = TRUE)

  tv_mcp_safely(tv_mcp_ordination)(data_id = "data1", abundance = "abundance", method = "ca")
  expect_no_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result2")), "Caution")
})

test_that("interpretations keep their code as blocks of code", {
  x <- list(sections = list(
    Overview = "Sites (circles) close together are similar.",
    Paper = c(
      "Figure:", "ord_plot <- ggplot2::autoplot(ord)\nord_plot", "ggplot2::ggsave(\"f.pdf\")",
      "Methods: the software."
    )
  ))
  out <- tv_mcp_interpretation_text(x)
  expect_identical(out[out == "```r"], "```r")
  code <- c("ord_plot <- ggplot2::autoplot(ord)", "ord_plot", "ggplot2::ggsave(\"f.pdf\")")
  expect_true(all(code %in% out))
  expect_true("- Sites (circles) close together are similar." %in% out)
  expect_true("- Methods: the software." %in% out)
  expect_identical(tv_mcp_interpretation_text("plain"), tv_text("plain"))
})

test_that("tables are cut to max_rows and rounded", {
  tv_mcp_setup(tempdir(), max_rows = 5)
  x <- data.frame(a = seq_len(12) / 3)
  out <- tv_mcp_table(x)
  expect_match(out[length(out)], "first 5 of 12 rows", fixed = TRUE)
  expect_true(any(grepl("0.3333", out, fixed = TRUE)))
  expect_false(any(grepl("0.33333", out, fixed = TRUE)))
})

test_that("a missing package is named, with the line that installs it", {
  expect_identical(tv_mcp_install_line("vegan"), "install.packages(\"vegan\")")
  expect_identical(
    tv_mcp_install_line(c("tidymapr", "vegan")),
    paste0(
      "install.packages(c(\"tidymapr\", \"vegan\"), ",
      "repos = c(\"https://jmozez.r-universe.dev\", \"https://cloud.r-project.org\"))"
    )
  )

  mcp_folder()
  local_mocked_bindings(tv_mcp_is_installed = function(pkg) !pkg %in% c("vegan", "tidymapr"))
  expect_error(tv_mcp_need("vegan", "for the test"), class = "tv_mcp_missing_package")
  expect_silent(tv_mcp_need(c("stats", NULL)))

  msg <- tool_text(tv_mcp_safely(tv_mcp_epidemic_growth)(data_id = "data1", date = "week"))
  expect_match(msg, "The R package tidymapr is needed for the epidemic_growth tool", fixed = TRUE)
  expect_match(msg, "jmozez.r-universe.dev", fixed = TRUE)
  expect_match(msg, "call the tool again")
})

test_that("advise says vegan is missing before tidydiversity's advice", {
  skip_if_not_installed("tidydiversity")
  mcp_folder()
  tv_mcp_load_data("frogs.csv")
  local_mocked_bindings(tv_mcp_is_installed = function(pkg) pkg != "vegan")
  advise_tool <- tv_mcp_safely(tv_mcp_advise)

  for (q in c("auto", "explore")) {
    msg <- tool_text(advise_tool(
      data_id = "data1", question = q, columns = "{\"abundance\": \"abundance\"}"
    ))
    expect_match(msg, "^ERROR: The R package vegan is needed for tidydiversity's advice")
    expect_match(msg, "install.packages(\"vegan\")", fixed = TRUE)
  }

  # other advisors are not held up by vegan
  out <- tool_text(tv_mcp_safely(tv_mcp_power)(design = "two_groups", delta = 5, sd = 8))
  expect_no_match(out, "vegan")

  ord <- tool_text(tv_mcp_safely(tv_mcp_ordination)(data_id = "data1", abundance = "abundance"))
  expect_match(ord, "vegan is needed for the ordination tool", fixed = TRUE)

  listing <- tool_text(tv_mcp_safely(tv_mcp_list_advisors)())
  expect_match(listing, "tidydiversity (installed, but also needs vegan", fixed = TRUE)
})

test_that("a question of an advisor that is not installed names its package", {
  mcp_folder()
  tv_mcp_load_data("cases.csv")
  local_mocked_bindings(
    tv_registry = function() tv_env$advisors["stats"],
    tv_mcp_is_installed = function(pkg) pkg != "tidymapr"
  )
  msg <- tool_text(tv_mcp_safely(tv_mcp_advise)(data_id = "data1", question = "epidemic"))
  expect_match(msg, "tidymapr is needed to answer the question \"epidemic\"", fixed = TRUE)
})

test_that("a package a companion asks for deep inside gets the install line too", {
  mcp_folder()
  deep <- tv_mcp_safely(function() rlang::check_installed("notarealpackage123", "for a test."))
  msg <- tool_text(deep())
  expect_match(msg, "The R package notarealpackage123 is needed", fixed = TRUE)
  expect_match(msg, "install.packages(\"notarealpackage123\")", fixed = TRUE)

  base_missing <- tv_mcp_safely(function() loadNamespace("notarealpackage123"))
  expect_match(tool_text(base_missing()), "install.packages(\"notarealpackage123\")", fixed = TRUE)
})

test_that("ordination takes a distance and a seed for NMDS", {
  skip_if_not_installed("tidydiversity")
  skip_if_not_installed("vegan")
  mcp_folder()
  tv_mcp_load_data("frogs.csv")
  ord <- tv_mcp_safely(tv_mcp_ordination)

  out <- tool_text(ord(
    data_id = "data1", abundance = "abundance", method = "nmds", distance = "bray"
  ))
  expect_match(out, "stored as result1")
  expect_match(out, "Dissimilarity: bray")
  expect_no_match(out, "eigenvalue")
  expect_match(out, "method = \"nmds\", distance = \"bray\", seed = 1)", fixed = TRUE)
  expect_identical(tv_mcp_get("result1", "results")$value$distance, "bray")
  # with 8 sites the stress is near zero, and the assistant is told so
  expect_match(out, "Warnings from R:\n* stress is (nearly) zero", fixed = TRUE)

  # the same seed gives the same NMDS
  ord(data_id = "data1", abundance = "abundance", method = "nmds", distance = "bray")
  expect_equal(
    tv_mcp_get("result1", "results")$value$sites,
    tv_mcp_get("result2", "results")$value$sites
  )

  out <- tool_text(ord(
    data_id = "data1", abundance = "abundance", method = "pca", distance = "bray"
  ))
  expect_match(out, "a distance applies to PCoA and NMDS only", fixed = TRUE)
  expect_no_match(out, "distance = \"bray\"", fixed = TRUE)

  expect_match(
    tool_text(ord(data_id = "data1", abundance = "abundance", method = "nmds", distance = "nope")),
    "^ERROR: .*distance"
  )
})

test_that("plot_result labels sites and draws a site variable as contours", {
  skip_if_not_installed("tidydiversity")
  skip_if_not_installed("vegan")
  skip_if_not_installed("ggplot2")
  dir <- mcp_folder()
  tv_mcp_load_data("frogs.csv")
  tv_mcp_ordination("data1", abundance = "abundance", method = "ca")
  plot_tool <- tv_mcp_safely(tv_mcp_plot_result)

  pic <- plot_tool(result_id = "result1", surface = "elevation")
  expect_s3_class(pic[[2]], "ellmer::ContentImageInline")
  expect_match(
    pic[[1]], "ggplot2::autoplot(ord, site_labels = TRUE, surface = elevation)",
    fixed = TRUE
  )
  expect_true(file.exists(file.path(dir, "tidyvisor-output", "result1.png")))

  # a second plot of the same result does not overwrite the first
  pic2 <- plot_tool(result_id = "result1", site_labels = FALSE, species = 5L)
  expect_match(pic2[[1]], "result1-2.png", fixed = TRUE)
  expect_match(pic2[[1]], "autoplot(ord, site_labels = FALSE, species = 5)", fixed = TRUE)
  expect_true(file.exists(file.path(dir, "tidyvisor-output", "result1-2.png")))

  expect_match(
    tool_text(plot_tool(result_id = "result1", surface = "altitude")),
    "not a site variable.*elevation"
  )

  local_mocked_bindings(tv_mcp_is_installed = function(pkg) pkg != "ggrepel")
  pic3 <- plot_tool(result_id = "result1")
  expect_match(pic3[[1]], "Labels may overlap", fixed = TRUE)
  expect_match(pic3[[1]], "install.packages(\"ggrepel\")", fixed = TRUE)
})

test_that("surface is refused for results that are not ordinations", {
  skip_if_not_installed("tidymapr")
  skip_if_not_installed("ggplot2")
  mcp_folder()
  tv_mcp_load_data("cases.csv")
  tv_mcp_epidemic_growth("data1", date = "week", cases = "n", unit = "week")
  expect_match(
    tool_text(tv_mcp_safely(tv_mcp_plot_result)(result_id = "result1", surface = "n")),
    "ordination only"
  )
})
