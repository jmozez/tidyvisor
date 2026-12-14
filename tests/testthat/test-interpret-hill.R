# Hill numbers as tidydiversity::div_hill() returns them, built by hand so
# that the tests do not need tidydiversity
hill <- function(df) tibble::new_tibble(df, class = "td_hill")

two_sites <- hill(data.frame(
  site = rep(c("A", "B"), each = 3),
  q = rep(c(0, 1, 2), 2),
  n = rep(c(100, 40), each = 3),
  diversity = c(20, 8, 4, 12, 10, 9)
))

test_that("interpret() explains Hill numbers", {
  x <- interpret(two_sites)
  expect_s3_class(x, "tv_interpretation")
  expect_named(x$sections, c(
    "Overview", "By site", "Comparing the sites", "Evenness", "Cautions",
    "How to read the figure", "What to do next", "For the paper"
  ))
  by_site <- x$sections$`By site`
  expect_match(by_site[1], "^A: 20 species, Shannon diversity 8.00 \\(Shannon index H = 2.08\\)")
  expect_match(by_site[1], "Gini-Simpson index 0.750); n = 100.", fixed = TRUE)
  cmp <- x$sections$`Comparing the sites`
  expect_match(cmp[1], "Richness: highest at A, with 20; lowest at B, with 12", fixed = TRUE)
  # A has more species, B is more even: the profiles cross
  crossed <- "A has more species than B but lower diversity at q = 2"
  expect_true(any(grepl(crossed, cmp, fixed = TRUE)))
  expect_match(x$sections$Evenness[1], "from 0.200 at A to 0.750 at B", fixed = TRUE)
  expect_match(x$sections$Cautions[1], "from 40 at B to 100 at A, a 2.50-fold", fixed = TRUE)
  nxt <- x$sections$`What to do next`
  expect_true(any(grepl("div_standardise(data, site = site", nxt, fixed = TRUE)))
  paper <- x$sections$`For the paper`[1]
  expect_match(paper, "observed species richness ranged from 12 at B to 20 at A", fixed = TRUE)
  expect_s3_class(x$tables$diversity, "tbl_df")
})

test_that("tidyvisor() on Hill numbers interprets them rather than advising", {
  expect_s3_class(tidyvisor(two_sites), "tv_interpretation")
})

test_that("a ranking that holds at every order is said so", {
  x <- interpret(hill(data.frame(
    site = rep(c("A", "B"), each = 3), q = rep(c(0, 1, 2), 2), n = 50,
    diversity = c(20, 10, 6, 10, 5, 3)
  )))
  cmp <- x$sections$`Comparing the sites`
  expect_true(any(grepl("ranking of the sites is the same at every order", cmp)))
})

test_that("presence-only data are flagged and one site needs no comparison", {
  same <- interpret(hill(data.frame(
    site = rep(c("A", "B"), each = 3), q = rep(c(0, 1, 2), 2), n = rep(c(5, 9), each = 3),
    diversity = rep(c(5, 9), each = 3)
  )))
  expect_match(same$sections$Evenness, "presence-only")
  one <- interpret(hill(data.frame(site = "A", q = c(0, 0.5, 2), n = 12, diversity = c(10, 7, 4))))
  expect_null(one$sections$`Comparing the sites`)
  expect_match(one$sections$Overview[1], "1 site, at orders q = 0, 0.5, 2", fixed = TRUE)
  expect_match(one$sections$`By site`[1], "7.00 at q = 0.5", fixed = TRUE)
  expect_match(one$sections$Cautions[1], "Fewer than 20")
})

test_that("grouped and stacked dimensions are named and compared within each", {
  x <- interpret(hill(data.frame(
    season = "wet", site = rep(c("A", "B"), each = 2, times = 2),
    type = rep(c("TD", "FD"), each = 4), q = rep(c(0, 2), 4), n = 30,
    diversity = c(10, 5, 8, 6, 3, 2, 2.5, 2.2)
  )))
  expect_match(x$sections$`By site`[1], "^A \\(wet, TD\\):")
  cmp <- x$sections$`Comparing the sites`
  expect_true(any(startsWith(cmp, "Taxonomic diversity.")))
  expect_true(any(startsWith(cmp, "Functional diversity.")))
  expect_match(x$sections$Overview[1], "2 sites (in groups of season)", fixed = TRUE)
})

test_that("a companion's own interpretation takes precedence", {
  skip_on_cran()
  old <- tv_env$advisors
  withr::defer(tv_env$advisors <- old)
  register_advisor(
    package = "utils", questions = "toy", classes = "td_hill",
    advise = function(x, ...) NULL, interpret = function(x, ...) "from the companion"
  )
  expect_identical(interpret(two_sites), "from the companion")
})
