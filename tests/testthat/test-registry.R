test_that("a package can register an advisor and it is used", {
  old <- tidyvisor:::tv_env$advisors
  withr::defer(assign("advisors", old, envir = tidyvisor:::tv_env))
  # "stats" stands in for an installed package
  register_advisor(
    package = "stats", questions = "toy",
    classes = "toy_fit",
    advise = function(x, ...) structure(list(n = nrow(x)), class = "toy_advice"),
    interpret = function(x, ...) "toy interpretation",
    claims = function(x, args) "toy_col" %in% names(x)
  )
  expect_true("stats" %in% advisors()$package)
  expect_s3_class(advise(data.frame(a = 1), question = "toy"), "toy_advice")
  expect_s3_class(tidyvisor(data.frame(toy_col = 1:3)), "toy_advice")
  expect_identical(tidyvisor(structure(list(), class = "toy_fit")), "toy interpretation")
})

test_that("errors say what is available", {
  expect_error(interpret(structure(list(), class = "nobody_knows")), "No advisor")
  expect_error(advise(data.frame(a = 1), question = "no such question"), "question")
  expect_error(advise(1:3), "data frame")
})

test_that("the built-in advisors are listed", {
  a <- advisors()
  expect_true(all(c("tidydiversity", "tidymapr") %in% a$package))
  expect_true("explain" %in% a$questions[[which(a$package == "tidydiversity")]])
  expect_true("epidemic" %in% a$questions[[which(a$package == "tidymapr")]])
})

test_that("the newer companions are registered with distinct questions", {
  regs <- tidyvisor:::tv_env$advisors
  for (p in c("tidymetr", "tidyinvasion", "tidybiotek", "tidysoilr")) {
    expect_true(p %in% names(regs))
  }
  q <- unlist(lapply(regs, `[[`, "questions"))
  expect_false(anyDuplicated(q) > 0)
})

test_that("tidyvisor() routes meta-analyses to tidymetr", {
  skip_if_not_installed("tidymetr")
  skip_if_not("met_interpret" %in% getNamespaceExports("tidymetr"))
  bcg <- tidymetr::meta_effect_size(tidymetr::bcg_trials, "RR",
    event1 = tpos, n1 = tpos + tneg, event2 = cpos, n2 = cpos + cneg,
    study = author
  )
  expect_s3_class(advise(bcg), "met_advice")
  expect_s3_class(tidyvisor(tidymetr::meta_pool(bcg)), "met_interpretation")
})

test_that("tidypopr is registered and routes its results", {
  skip_if_not_installed("tidypopr")
  expect_true("tidypopr" %in% advisors()$package)
  a <- tidyvisor(tidypopr::grizzly, question = "viability")
  expect_s3_class(a, "pop_advice")
  i <- tidyvisor(tidypopr::pop_cjs(tidypopr::dipper, history = ch))
  expect_s3_class(i, "pop_interpretation")
})
