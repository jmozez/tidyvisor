#' Register an advisor with tidyvisor
#'
#' @description
#' A package that wants [tidyvisor()] to advise on its analyses and interpret
#' its results registers an *advisor*, usually from its `.onLoad()`:
#'
#' ```r
#' .onLoad <- function(libname, pkgname) {
#'   if (requireNamespace("tidyvisor", quietly = TRUE)) {
#'     tidyvisor::register_advisor(
#'       package   = pkgname,
#'       questions = c("explore", "explain"),
#'       classes   = c("mypkg_fit"),
#'       advise    = function(x, ...) my_advise(x, ...),
#'       interpret = function(x, ...) my_interpret(x, ...),
#'       claims    = function(x, args) "abundance" %in% args
#'     )
#'   }
#' }
#' ```
#'
#' Registering again under the same `package` replaces the earlier advisor,
#' so a package's own registration takes precedence over the built-in one.
#'
#' @param package Name of the package that provides the advisor.
#' @param questions The questions it answers (used by [advise()] with
#'   `question = "..."`).
#' @param classes Classes of the results it can interpret.
#' @param advise,interpret Functions `function(x, ...)` returning the advice
#'   or the interpretation, or names of functions exported by `package`.
#' @param claims A function `function(x, args)` returning `TRUE` when a data
#'   frame `x`, given with arguments named `args`, is this advisor's kind of
#'   data (used by [advise()] with `question = "auto"`). It must not evaluate
#'   the arguments, which may be bare column names.
#' @param title A short description shown by [advisors()].
#' @return The registry entry, invisibly.
#' @export
#' @examples
#' # A package registers its advisor, usually from .onLoad(); "utils"
#' # stands in for that package here (registering a package replaces its
#' # existing entry, so a real package uses its own name)
#' register_advisor(
#'   package = "utils",
#'   questions = "toy",
#'   classes = "toy_fit",
#'   advise = function(x, ...) paste("The data have", nrow(x), "rows."),
#'   interpret = function(x, ...) "A toy result.",
#'   title = "A toy advisor"
#' )
#' advisors()
register_advisor <- function(package, questions, classes, advise, interpret,
                             claims = function(x, args) FALSE, title = package) {
  stopifnot(
    rlang::is_string(package), is.character(questions), is.character(classes),
    is.function(claims)
  )
  entry <- list(
    package = package, title = title, questions = questions, classes = classes,
    advise = advise, interpret = interpret, claims = claims
  )
  tv_env$advisors[[package]] <- entry
  invisible(entry)
}

#' List the available advisors
#'
#' @return A tibble with one row per advisor: `package`, `title`, whether the
#'   package is `installed`, its `questions` and the result `classes` it can
#'   interpret.
#' @export
#' @examples
#' advisors()
advisors <- function() {
  regs <- tv_env$advisors
  tibble::tibble(
    package = names(regs),
    title = vapply(regs, `[[`, "", "title"),
    installed = vapply(names(regs), function(p) requireNamespace(p, quietly = TRUE), TRUE),
    questions = unname(lapply(regs, `[[`, "questions")),
    classes = unname(lapply(regs, `[[`, "classes"))
  )
}

tv_env <- new.env(parent = emptyenv())
tv_env$advisors <- list()

# Advisors whose package is installed. Loading a package lets it replace the
# built-in advisor with its own registration.
tv_registry <- function() {
  regs <- tv_env$advisors
  ok <- vapply(names(regs), function(p) {
    if (!requireNamespace(p, quietly = TRUE)) {
      return(FALSE)
    }
    # a built-in advisor names functions the package exports; an older
    # version without them is skipped rather than failing when called
    funs <- Filter(is.character, regs[[p]][c("advise", "interpret")])
    all(vapply(funs, function(f) f %in% getNamespaceExports(p), TRUE))
  }, TRUE)
  tv_env$advisors[ok]
}

# Built-in advisors: regression with lm() and glm(), lme4, glmmTMB, mgcv,
# aods3, vegan and brms, and the companion packages through the functions
# they already export (tidydiversity and tidymapr 0.3.0 and later,
# tidyepidemio after 1.2.0, and tidymetr, tidyinvadr, tidybiotek,
# tidysoilr and tidypopr after 0.1.0).
tv_register_builtin <- function() {
  register_advisor(
    package = "stats",
    title = "General statistics: study design and practice, regression, group comparisons, power",
    questions = c("regression", "compare", "power", "design", "practice"),
    classes = c("glm", "lm", "htest"),
    advise = tv_advise_stats,
    interpret = tv_interpret_stats,
    claims = function(x, args) "response" %in% args && !any(c("random", "smooth") %in% args)
  )
  register_advisor(
    package = "lme4",
    title = "Mixed models: lmer() and glmer()",
    questions = "mixed",
    classes = "merMod",
    advise = tv_advise_mixed,
    interpret = tv_interpret_mixed,
    claims = function(x, args) "random" %in% args && !"smooth" %in% args
  )
  register_advisor(
    package = "glmmTMB",
    title = "Mixed models for overdispersed and zero-inflated data: glmmTMB()",
    questions = "zero_inflation",
    classes = "glmmTMB",
    advise = tv_advise_glmmtmb,
    interpret = tv_interpret_mixed
  )
  register_advisor(
    package = "mgcv",
    title = "Additive models with smooth effects: gam()",
    questions = "smooth",
    classes = "gam",
    advise = tv_advise_gam,
    interpret = tv_interpret_gam,
    claims = function(x, args) "smooth" %in% args
  )
  register_advisor(
    package = "aods3",
    title = "Overdispersed proportions and counts: aodml()",
    questions = "overdispersion",
    classes = c("aodml", "aodql"),
    advise = tv_advise_aod,
    interpret = tv_interpret_aod
  )
  register_advisor(
    package = "vegan",
    title = "Community ordination and multivariate tests: rda(), cca(), metaMDS(), adonis2()",
    questions = "vegan",
    classes = c("metaMDS", "cca", "anova.cca", "betadisper", "envfit"),
    advise = tv_advise_vegan,
    interpret = tv_interpret_vegan
  )
  register_advisor(
    package = "brms",
    title = "Bayesian regression and multilevel models: brm()",
    questions = "bayesian",
    classes = "brmsfit",
    advise = tv_advise_brms,
    interpret = tv_interpret_brms
  )
  register_advisor(
    package = "tidydiversity",
    title = "Community ecology: ordination and its tests",
    questions = c("explore", "explain", "groups", "time", "partition"),
    classes = c("td_ordination", "td_prc", "td_varpart"),
    advise = "ord_advise",
    interpret = "ord_interpret",
    claims = function(x, args) any(c("abundance", "formula", "treatment") %in% args)
  )
  register_advisor(
    package = "tidymetr",
    title = "Meta-analysis: pooled effects, moderators, small-study effects, networks",
    questions = c("pool", "moderators", "bias", "network"),
    classes = c("meta_fit", "meta_nma"),
    advise = "met_advise",
    interpret = "met_interpret",
    claims = function(x, args) all(c(".yi", ".vi") %in% names(x))
  )
  register_advisor(
    package = "tidyinvadr",
    title = "Invasion biology: lag phases, establishment, dispersal, detection, impact",
    # "spread" stays with tidymapr, which registered it first
    questions = c("lag", "establishment", "dispersal", "detection", "impact"),
    classes = c("inv_spread", "inv_lag", "inv_establishment", "inv_kernel"),
    advise = "inv_advise",
    interpret = "inv_interpret",
    claims = function(x, args) inherits(x, "inv_occurrence")
  )
  register_advisor(
    package = "tidybiotek",
    title = "Biotechnology: dose-response, qPCR, ELISA, kinetics, growth, expression",
    questions = c("dose_response", "qpcr", "elisa", "kinetics", "growth", "expression"),
    classes = c("bio_assay", "bio_omics"),
    advise = "bio_advise",
    interpret = "bio_interpret"
  )
  register_advisor(
    package = "tidypopr",
    title = paste(
      "Population ecology and genetics: growth, matrix models, viability,",
      "mark-recapture, F-statistics"
    ),
    questions = c(
      "population_growth", "matrix_model", "viability", "abundance", "mark_recapture",
      "population_genetics"
    ),
    classes = c("pop_growth", "pop_matrix_fit", "pop_pva", "pop_cjs", "pop_hwe", "pop_fst"),
    advise = "pop_advise",
    interpret = "pop_interpret"
  )
  register_advisor(
    package = "tidysoilr",
    title = "Soil analysis: profiles, texture, carbon stocks, water retention, spectra",
    questions = c("profile", "texture", "carbon", "retention", "spectra", "quality"),
    classes = c("soil_profile", "soil_retention", "soil_carbon"),
    advise = "soil_advise",
    interpret = "soil_interpret",
    claims = function(x, args) inherits(x, c("soil_profile", "soil_spectra"))
  )
  register_advisor(
    package = "tidymapr",
    title = "Spatial ecology: distributions, spread, epidemics, range shifts",
    questions = c("distribution", "spread", "epidemic", "range_shift", "autocorrelation"),
    classes = c(
      "tmr_epi_growth", "tmr_spread_rate", "tmr_epidemic", "tmr_shift_ensemble",
      "tmr_sdm_ensemble", "tmr_sdm_integrated", "tmr_geo_moran"
    ),
    advise = "tmr_advise",
    interpret = "tmr_interpret",
    claims = function(x, args) {
      # community data (often with coordinates too) belong to tidydiversity;
      # invasion records and soil profiles to tidyinvadr and tidysoilr
      if (any(c("abundance", "formula", "treatment") %in% args) ||
            inherits(x, c("inv_occurrence", "soil_profile", "soil_spectra"))) {
        return(FALSE)
      }
      # case counts without locations belong to tidyepidemio
      nm <- tolower(names(x))
      any(c("lon", "lat", "longitude", "latitude", "presence") %in% c(nm, args))
    }
  )
  register_advisor(
    package = "tidyepidemio",
    title = paste(
      "Epidemiology: outbreaks, associations, survival, diagnostic tests,",
      "surveillance, causal effects"
    ),
    questions = c("outbreak", "association", "survival", "diagnostic", "surveillance", "causal"),
    classes = c(
      "epi_result", "tep_rt", "tep_growth", "tep_diagnostic", "tep_mantel_haenszel",
      "tep_surveillance", "tep_causal", "tep_survival"
    ),
    advise = "tep_advise",
    interpret = "tep_interpret",
    claims = function(x, args) {
      if (any(c("abundance", "formula", "treatment", "lon", "lat") %in% args)) {
        return(FALSE)
      }
      any(c("exposure", "outcome", "event", "test", "truth", "cases") %in% args)
    }
  )
}

# The stats advisor answers two questions: a regression, or a comparison of
# groups (when a `group` column is given).
tv_advise_stats <- function(x, question = "auto", ...) {
  if (identical(question, "design")) {
    return(tv_advise_design(x, question = "design", ...))
  }
  if (identical(question, "practice")) {
    return(tv_practice(...))
  }
  if (identical(question, "power")) {
    return(tv_advise_power(x, question = "power", ...))
  }
  by_group <- !identical(question, "regression") && "group" %in% dot_names(...)
  if (identical(question, "compare") || by_group) {
    tv_advise_compare(x, question = "compare", ...)
  } else {
    tv_advise_regression(x, question = "regression", ...)
  }
}

tv_interpret_stats <- function(x, ...) {
  if (inherits(x, "htest")) tv_interpret_htest(x, ...) else tv_interpret_regression(x, ...)
}
