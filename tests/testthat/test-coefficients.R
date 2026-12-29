# p-values and intervals must come from the right columns of each model's
# coefficient table, whatever its layout (lmerTest adds a df column).

test_that("coefficient columns are found by name, not position", {
  lm_tab <- coef(summary(lm(mpg ~ wt, data = mtcars)))
  expect_equal(tv_coef_cols(lm_tab), list(estimate = 1L, se = 2L, df = NA_integer_, p = 4L))
  tab <- function(cols) matrix(1, 1, length(cols), dimnames = list("x", cols))
  lmertest_tab <- tab(c("Estimate", "Std. Error", "df", "t value", "Pr(>|t|)"))
  expect_equal(tv_coef_cols(lmertest_tab), list(estimate = 1L, se = 2L, df = 3L, p = 5L))
  lme4_tab <- tab(c("Estimate", "Std. Error", "t value"))
  expect_equal(
    tv_coef_cols(lme4_tab),
    list(estimate = 1L, se = 2L, df = NA_integer_, p = NA_integer_)
  )
  aods3_tab <- tab(c("Estimate", "Std. Error", "z value", "Pr(> |z|)"))
  expect_equal(tv_coef_cols(aods3_tab)$p, 4L)
})

test_that("lmerTest: p-values and intervals match summary(), with Satterthwaite df", {
  skip_if_not_installed("lmerTest")
  m <- lmerTest::lmer(Reaction ~ Days + (Days | Subject), data = lme4::sleepstudy)
  cf <- coef(summary(m))
  i <- interpret(m)
  tab <- i$tables$coefficients
  expect_equal(tab$p.value, unname(cf["Days", "Pr(>|t|)"]))
  ci <- cf["Days", "Estimate"] + c(-1, 1) * qt(0.975, cf["Days", "df"]) * cf["Days", "Std. Error"]
  expect_equal(c(tab$lower, tab$upper), ci)
  expect_match(i$sections$Effects[1], "p < 0.001", fixed = TRUE)
  expect_no_match(i$sections$Effects[1], sprintf("p = %.3f", cf["Days", "t value"]), fixed = TRUE)
  expect_true(any(grepl("degrees of freedom from lmerTest", i$sections$Effects)))
  expect_false(any(grepl("gives no p-values", i$sections$Effects)))
})

test_that("lmerTest: every term, including negative t values, gets its own p-value", {
  skip_if_not_installed("lmerTest")
  skip_if_not_installed("MASS")
  m <- lmerTest::lmer(log(size) ~ Time * treat + (1 | tree), data = MASS::Sitka)
  cf <- coef(summary(m))[-1, ]
  i <- interpret(m)
  tab <- i$tables$coefficients
  expect_equal(tab$term, rownames(cf))
  expect_equal(tab$p.value, unname(cf[, "Pr(>|t|)"]))
  expect_true(all(tab$p.value >= 0 & tab$p.value <= 1))
  # the ozone main effect is not significant (p = 0.354), and the interaction is (p = 0.006)
  p_ozone <- sprintf("p = %.3f", cf["treatozone", "Pr(>|t|)"])
  p_inter <- sprintf("p = %.3f", cf["Time:treatozone", "Pr(>|t|)"])
  expect_match(i$sections$Effects[2], p_ozone, fixed = TRUE)
  expect_match(i$sections$Effects[3], p_inter, fixed = TRUE)
})

test_that("lme4 without lmerTest: Wald z p-values, and the note says so", {
  skip_if_not_installed("lme4")
  m <- lme4::lmer(Reaction ~ Days + (Days | Subject), data = lme4::sleepstudy)
  cf <- coef(summary(m))
  i <- interpret(m)
  expect_equal(i$tables$coefficients$p.value, 2 * pnorm(-abs(cf["Days", "t value"])))
  expect_true(any(grepl("gives no p-values", i$sections$Effects)))
})

test_that("lm, glm and glmer p-values match summary()", {
  m <- lm(mpg ~ wt + factor(cyl), data = mtcars)
  expect_equal(interpret(m)$tables$coefficients$p.value, unname(coef(summary(m))[-1, "Pr(>|t|)"]))
  g <- glm(am ~ wt, data = mtcars, family = binomial)
  expect_equal(interpret(g)$tables$coefficients$p.value, unname(coef(summary(g))[-1, "Pr(>|z|)"]))
  skip_if_not_installed("lme4")
  gm <- lme4::glmer(cbind(incidence, size - incidence) ~ period + (1 | herd),
    data = lme4::cbpp, family = binomial
  )
  expect_equal(interpret(gm)$tables$coefficients$p.value, unname(coef(summary(gm))[-1, "Pr(>|z|)"]))
})

test_that("gam: parametric intervals use t when the scale is estimated", {
  skip_if_not_installed("mgcv")
  m <- mgcv::gam(mpg ~ s(wt) + factor(am), data = mtcars)
  sm <- summary(m)
  pt <- sm$p.table
  tab <- interpret(m)$tables$coefficients
  b <- pt["factor(am)1", ]
  ci <- b[["Estimate"]] + c(-1, 1) * qt(0.975, sm$residual.df) * b[["Std. Error"]]
  expect_equal(c(tab$lower, tab$upper), ci)
  expect_equal(tab$p.value, pt["factor(am)1", "Pr(>|t|)"])
})
