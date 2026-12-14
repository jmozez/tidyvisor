# nolint start: line_length_linter. Calls with their columns read better unbroken.

skip_if_not_installed("ellmer", "0.4.0")
skip_if_not_installed("jsonlite")

# A data folder with the companions' own example data
analysis_folder <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  w <- function(x, f) utils::write.csv(x, file.path(dir, f), row.names = FALSE)
  if (rlang::is_installed("tidysoilr")) {
    w(tidysoilr::soil_retention_lab, "retention.csv")
    w(tidysoilr::png_profiles, "profiles.csv")
  }
  if (rlang::is_installed("tidymetr")) {
    bcg <- tidymetr::bcg_trials
    bcg$n_vacc <- bcg$tpos + bcg$tneg
    bcg$n_ctrl <- bcg$cpos + bcg$cneg
    w(bcg, "bcg.csv")
  }
  if (rlang::is_installed("tidypopr")) w(tidypopr::grizzly, "grizzly.csv")
  if (rlang::is_installed("tidybiotek")) {
    w(tidybiotek::dose_response_sim, "dose.csv")
    w(tidybiotek::fermentation_sim, "fermentation.csv")
    w(data.frame(
      gene = rep(c("gapA", "rpoD"), each = 15), copies = rep(rep(10^(6:2), each = 3), 2),
      ct = c(15.1, 15.2, 15.0, 18.5, 18.4, 18.6, 21.8, 21.9, 21.7, 25.2, 25.1, 25.3, 28.6, 28.4, 28.7,
             16.3, 16.2, 16.4, 19.9, 19.8, 20.0, 23.4, 23.6, 23.5, 27.1, 27.0, 27.2, 30.7, 30.5, 30.8)
    ), "standards.csv")
  }
  if (rlang::is_installed("tidyinvadr")) w(tidyinvadr::inv_dispersal, "dispersal.csv")
  withr::with_seed(1, {
    n <- 200
    cohort <- data.frame(id = sprintf("P%03d", seq_len(n)), exposed = stats::rbinom(n, 1, 0.4), sex = sample(c("F", "M"), n, TRUE))
    cohort$ill <- stats::rbinom(n, 1, ifelse(cohort$exposed == 1, 0.3, 0.15))
    cohort$days <- round(stats::rexp(n, 1 / 150)) + 1
    cohort$died <- stats::rbinom(n, 1, 0.6)
  })
  w(cohort, "cohort.csv")
  tv_mcp_setup(dir)
  dir
}

tool_text <- function(res) {
  if (inherits(res, "ellmer::ContentToolResult")) {
    return(paste("ERROR:", res@error))
  }
  if (is.list(res)) res <- res[[1]]
  res
}

run_tool <- function(name, ...) {
  tool_text(tv_mcp_safely(tv_mcp_analysis_fun(tv_mcp_spec_by_name(name)))(...))
}

test_that("every analysis is one entry of the table, and its template uses only its arguments", {
  specs <- tv_mcp_analyses()
  nms <- vapply(specs, `[[`, "", "name")
  expect_false(anyDuplicated(nms) > 0)
  expect_true(all(vapply(specs, `[[`, "", "package") %in% tv_mcp_universe))
  expect_setequal(
    unique(vapply(specs, `[[`, "", "package")),
    c("tidysoilr", "tidyepidemio", "tidymetr", "tidypopr", "tidybiotek", "tidyinvadr")
  )
  for (s in specs) {
    used <- regmatches(s$call, gregexpr("\\{[!?]?([A-Za-z_.][A-Za-z0-9_.]*)\\}", s$call))[[1]]
    used <- unique(gsub("[{}!?]", "", used))
    expect_true(all(used %in% c(names(s$columns), names(s$options))), label = s$name)
    expect_true(all(c(names(s$columns), names(s$options)) %in% c(used, "times")), label = s$name)
    expect_true(nzchar(s$description), label = s$name)
  }
  # the server serves them after the nine tools of phase 1
  tools <- tv_mcp_tools()
  expect_length(tools, 9 + length(specs))
  expect_true(all(nms %in% vapply(tools, function(t) t@name, "")))
})

test_that("templates drop the parts whose arguments are missing", {
  t <- "f(data, x = {x}[|, by = {by}|][|, method = {method}|])"
  expect_identical(tv_mcp_fill(t, list(x = "a")), "f(data, x = a)")
  expect_identical(tv_mcp_fill(t, list(x = "a", method = "\"z\"")), "f(data, x = a, method = \"z\")")
  expect_identical(tv_mcp_fill("g([|a = {a}|][|, b = {b}|])", list(b = "2")), "g(b = 2)")
  expect_identical(tv_mcp_fill("epi_{!m}(data)", list(m = "\"rr\""), list(m = "rr")), "epi_rr(data)")
  expect_identical(tv_mcp_fill("p(aes(t[|{?s}, colour = s|]))", list(s = "sex")), "p(aes(t, colour = s))")
  expect_identical(tv_mcp_fill("p(aes(t[|{?s}, colour = s|]))", list()), "p(aes(t))")
  expect_error(tv_mcp_fill("f({x})", list()), "Missing")
})

test_that("columns and values are checked, so nothing sent is run as code", {
  data <- data.frame(a = 1, `odd name` = 2, check.names = FALSE)
  col <- tv_mcp_col("a column")
  expect_identical(tv_mcp_render_arg("x", "a", col, data), "a")
  expect_identical(tv_mcp_render_arg("x", "odd name", col, data), "`odd name`")
  expect_error(tv_mcp_render_arg("x", "system('ls')", col, data), "not in the data")
  expect_error(tv_mcp_render_arg("x", c("a", "odd name"), col, data), "one column")
  expect_identical(
    tv_mcp_render_arg("x", c("a", "odd name"), tv_mcp_col("m", multiple = TRUE, as = "formula"), data),
    "~ a + `odd name`"
  )
  # a value is written as a value, whatever it says
  sneaky <- "x\"); system(\"echo hacked\"); (\""
  out <- tv_mcp_render_arg("x", sneaky, tv_mcp_str("text"), data)
  expect_identical(eval(parse(text = out)[[1]]), sneaky)
  expect_error(tv_mcp_render_arg("x", "nope", tv_mcp_enum(c("a", "b"), "e"), data), "one of")
  expect_error(tv_mcp_render_arg("x", "1; q()", tv_mcp_num("n"), data), "a number")
  expect_error(tv_mcp_render_arg("x", 2.5, tv_mcp_num("n", integer = TRUE), data), "whole number")
  expect_error(tv_mcp_render_arg("x", -1, tv_mcp_num("n", min = 0), data), "at least 0")
  expect_identical(tv_mcp_render_arg("x", 3, tv_mcp_num("n", integer = TRUE), data), "3")
})

test_that("a missing companion is named, with the line that installs it", {
  analysis_folder()
  tv_mcp_load_data("cohort.csv")
  local_mocked_bindings(tv_mcp_is_installed = function(pkg) pkg != "tidyepidemio")
  msg <- run_tool("epi_association", data_id = "data1", exposure = "exposed", outcome = "ill", measure = "risk_ratio")
  expect_match(msg, "The R package tidyepidemio is needed for the epi_association tool", fixed = TRUE)
  expect_match(msg, "jmozez.r-universe.dev", fixed = TRUE)
})

test_that("required arguments and unknown columns come back as tool errors", {
  skip_if_not_installed("tidyepidemio")
  analysis_folder()
  tv_mcp_load_data("cohort.csv")
  expect_match(run_tool("epi_association", data_id = "data1", exposure = "exposed", outcome = "ill"), "Give .*measure")
  expect_match(
    run_tool("epi_association", data_id = "data1", exposure = "exposure", outcome = "ill", measure = "risk_ratio"),
    "not in the data"
  )
})

test_that("the epidemiology tools return aggregates, not records", {
  skip_if_not_installed("tidyepidemio")
  analysis_folder()
  tv_mcp_load_data("cohort.csv")
  data <- tv_mcp_get("data1")$value
  out <- run_tool("epi_association", data_id = "data1", exposure = "exposed", outcome = "ill", measure = "risk_ratio")
  rr <- tidyepidemio::epi_risk_ratio(data, exposed, ill)
  expect_match(out, format(signif(rr$estimate, 4)), fixed = TRUE)
  expect_match(out, "no individual records")
  expect_match(out, "tidyepidemio::epi_risk_ratio(data, exposure = exposed, outcome = ill)", fixed = TRUE)
  expect_no_match(out, "P001")

  out <- run_tool("survival_curve", data_id = "data1", time = "days", event = "died", strata = "sex", times = c(30, 90))
  expect_match(out, "survival_at_30")
  expect_match(out, "median_survival")
  expect_no_match(out, "P0")
  expect_identical(tv_mcp$results$result2$tool, "survival_curve")
  # it has no autoplot() method, so its plot comes from the table entry
  pic <- tv_mcp_safely(tv_mcp_plot_result)(result_id = "result2")
  expect_true(file.exists(file.path(tv_mcp$dir, "tidyvisor-output", "result2.png")))
  expect_match(tool_text(pic), "geom_step", fixed = TRUE)
})

test_that("soil water retention matches tidysoilr and can be explained and drawn", {
  skip_if_not_installed("tidysoilr")
  skip_if_not_installed("ggplot2")
  analysis_folder()
  tv_mcp_load_data("retention.csv")
  out <- run_tool("soil_water_retention", data_id = "data1", h = "h_cm", theta = "theta", sample = "sample")
  fit <- tidysoilr::soil_awc(tidysoilr::soil_vg_fit(tv_mcp_get("data1")$value, h = h_cm, theta = theta, .by = sample))
  expect_equal(tv_mcp$results$result1$value$awc, fit$awc)
  expect_match(out, "stored as result1. Call interpret with this id to explain it, or plot_result to draw it.", fixed = TRUE)
  expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1")), "What the results show")
  expect_match(tool_text(tv_mcp_safely(tv_mcp_plot_result)(result_id = "result1")), "autoplot(res)", fixed = TRUE)
})

test_that("meta_analysis pools as tidymetr does, and publication_bias builds on it", {
  skip_if_not_installed("tidymetr")
  analysis_folder()
  tv_mcp_load_data("bcg.csv")
  out <- run_tool(
    "meta_analysis",
    data_id = "data1", measure = "RR", event1 = "tpos", n1 = "n_vacc", event2 = "cpos", n2 = "n_ctrl", study = "author"
  )
  es <- tidymetr::meta_effect_size(tv_mcp_get("data1")$value, measure = "RR", event1 = tpos, n1 = n_vacc, event2 = cpos, n2 = n_ctrl)
  expect_equal(tv_mcp$results$result1$value$estimate, tidymetr::meta_pool(es)$estimate)
  expect_match(out, "measure = \"RR\"", fixed = TRUE)

  bias <- run_tool("publication_bias", result_id = "result1")
  expect_match(bias, "Egger")
  expect_match(bias, "egger <- tidymetr::meta_egger(res)", fixed = TRUE)
  expect_match(bias, "res <- tidymetr::meta_trimfill(res)", fixed = TRUE)
  expect_equal(
    tv_mcp$results$result2$value$estimate,
    tidymetr::meta_trimfill(tidymetr::meta_pool(es))$estimate
  )
  # publication_bias takes a meta-analysis, not any result
  tv_mcp_load_data("cohort.csv")
  expect_match(run_tool("publication_bias", result_id = "result9"), "no result with id")
})

test_that("population growth, dose response and dispersal kernels match their packages", {
  analysis_folder()
  if (rlang::is_installed("tidypopr")) {
    tv_mcp_load_data("grizzly.csv")
    run_tool("population_growth", data_id = "data1", time = "year", count = "count", model = "exponential")
    expect_equal(
      tv_mcp$results$result1$value$r,
      tidypopr::pop_growth(tidypopr::grizzly, year, count, model = "exponential")$r,
      tolerance = 1e-6
    )
  }
  if (rlang::is_installed("tidybiotek")) {
    id <- sub(".*data id (data[0-9]+).*", "\\1", tv_mcp_load_data("dose.csv"))
    out <- run_tool("dose_response", data_id = id, dose = "dose", response = "response", compound = "compound")
    expect_match(out, "ec50")
    last <- tv_mcp$results[[length(tv_mcp$results)]]$value
    expect_equal(last$ec50, tidybiotek::bio_dose_response(tidybiotek::dose_response_sim, dose, response, .by = compound)$ec50, tolerance = 1e-6)
  }
  if (rlang::is_installed("tidyinvadr")) {
    id <- sub(".*data id (data[0-9]+).*", "\\1", tv_mcp_load_data("dispersal.csv"))
    out <- run_tool("dispersal_kernel", data_id = id, distance = "distance_m", family = "weibull")
    expect_match(out, "weibull")
    expect_match(out, "family = \"weibull\"", fixed = TRUE)
  }
  succeed()
})

test_that("results nobody can explain or draw say so", {
  skip_if_not_installed("tidyepidemio")
  analysis_folder()
  tv_mcp_load_data("cohort.csv")
  out <- run_tool("diagnostic_accuracy", data_id = "data1", test = "ill", truth = "exposed")
  expect_match(out, "Call interpret with this id to explain it.", fixed = TRUE)
  expect_match(tool_text(tv_mcp_safely(tv_mcp_plot_result)(result_id = "result1")), "no plot for this kind of result")
  tv_mcp_store(tibble::tibble(x = 1), "results", list(data_id = "data1"))
  expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result2")), "No advisor explains")
})

# What the installed companion can do: the tools offer interpret and
# plot_result only when it can
offers <- function(out, res) {
  can_explain <- tv_mcp_explains(res)
  expect_identical(grepl("Call interpret with this id", out, fixed = TRUE), can_explain)
  can_explain
}

test_that("meta_subgroup pools within subgroups as tidymetr does", {
  skip_if_not_installed("tidymetr")
  analysis_folder()
  tv_mcp_load_data("bcg.csv")
  out <- run_tool(
    "meta_subgroup",
    data_id = "data1", measure = "RR", event1 = "tpos", n1 = "n_vacc", event2 = "cpos", n2 = "n_ctrl", group = "alloc"
  )
  es <- tidymetr::meta_effect_size(tv_mcp_get("data1")$value, measure = "RR", event1 = tpos, n1 = n_vacc, event2 = cpos, n2 = n_ctrl)
  expect_equal(tv_mcp$results$result1$value$estimate, tidymetr::meta_subgroup(es, alloc)$estimate)
  expect_match(out, "tidymetr::meta_subgroup(group = alloc)", fixed = TRUE)
  if (offers(out, tv_mcp$results$result1$value)) {
    expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1")), "subgroup", ignore.case = TRUE)
  }
  out <- run_tool(
    "meta_subgroup",
    data_id = "data1", measure = "RR", event1 = "tpos", n1 = "n_vacc", event2 = "cpos", n2 = "n_ctrl", group = "alloc", tau2 = "common"
  )
  expect_equal(tv_mcp$results$result2$value$estimate, tidymetr::meta_subgroup(es, alloc, tau2 = "common")$estimate)
})

test_that("qPCR efficiency and growth curves match tidybiotek", {
  skip_if_not_installed("tidybiotek")
  analysis_folder()
  tv_mcp_load_data("standards.csv")
  out <- run_tool("qpcr_efficiency", data_id = "data1", ct = "ct", quantity = "copies", gene = "gene")
  eff <- tidybiotek::bio_qpcr_efficiency(tv_mcp_get("data1")$value, ct, copies, .by = gene)
  expect_equal(tv_mcp$results$result1$value$efficiency, eff$efficiency)
  if (offers(out, tv_mcp$results$result1$value)) {
    expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1")), "efficiency", ignore.case = TRUE)
  }
  tv_mcp_load_data("fermentation.csv")
  out <- run_tool("microbial_growth", data_id = "data2", time = "time_h", value = "biomass_g_l", culture = "reactor")
  fit <- tidybiotek::bio_growth_curve(tv_mcp_get("data2")$value, time_h, biomass_g_l, .by = reactor)
  expect_equal(tv_mcp$results$result2$value$mu_max, fit$mu_max)
  if (offers(out, tv_mcp$results$result2$value)) {
    expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result2")), "doubling", ignore.case = TRUE)
  }
})

test_that("soil carbon stocks match tidysoilr, and are explained and drawn when it can", {
  skip_if_not_installed("tidysoilr")
  analysis_folder()
  tv_mcp_load_data("profiles.csv")
  out <- run_tool(
    "soil_carbon_stock",
    data_id = "data1", profile = "profile", top = "top", bottom = "bottom", oc = "oc", bulk_density = "bulk_density", coarse = "coarse_frag"
  )
  tot <- tidysoilr::soil_profile(tv_mcp_get("data1")$value, profile, top, bottom) |>
    tidysoilr::soil_carbon_stock(oc, bulk_density, coarse = coarse_frag) |>
    tidysoilr::soil_carbon_total(soc_stock)
  expect_equal(tv_mcp$results$result1$value$soc_stock, tot$soc_stock)
  if (offers(out, tv_mcp$results$result1$value)) {
    skip_if_not_installed("ggplot2")
    expect_match(tool_text(tv_mcp_safely(tv_mcp_interpret)(result_id = "result1")), "Mg C/ha")
    expect_match(tool_text(tv_mcp_safely(tv_mcp_plot_result)(result_id = "result1")), "autoplot(res)", fixed = TRUE)
  }
})

# nolint end
