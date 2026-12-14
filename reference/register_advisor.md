# Register an advisor with tidyvisor

A package that wants
[`tidyvisor()`](https://tidyvisor.in4metrix.dev/reference/tidyvisor.md)
to advise on its analyses and interpret its results registers an
*advisor*, usually from its `.onLoad()`:

    .onLoad <- function(libname, pkgname) {
      if (requireNamespace("tidyvisor", quietly = TRUE)) {
        tidyvisor::register_advisor(
          package   = pkgname,
          questions = c("explore", "explain"),
          classes   = c("mypkg_fit"),
          advise    = function(x, ...) my_advise(x, ...),
          interpret = function(x, ...) my_interpret(x, ...),
          claims    = function(x, args) "abundance" %in% args
        )
      }
    }

Registering again under the same `package` replaces the earlier advisor,
so a package's own registration takes precedence over the built-in one.

## Usage

``` r
register_advisor(
  package,
  questions,
  classes,
  advise,
  interpret,
  claims = function(x, args) FALSE,
  title = package
)
```

## Arguments

- package:

  Name of the package that provides the advisor.

- questions:

  The questions it answers (used by
  [`advise()`](https://tidyvisor.in4metrix.dev/reference/advise.md) with
  `question = "..."`).

- classes:

  Classes of the results it can interpret.

- advise, interpret:

  Functions `function(x, ...)` returning the advice or the
  interpretation, or names of functions exported by `package`.

- claims:

  A function `function(x, args)` returning `TRUE` when a data frame `x`,
  given with arguments named `args`, is this advisor's kind of data
  (used by
  [`advise()`](https://tidyvisor.in4metrix.dev/reference/advise.md) with
  `question = "auto"`). It must not evaluate the arguments, which may be
  bare column names.

- title:

  A short description shown by
  [`advisors()`](https://tidyvisor.in4metrix.dev/reference/advisors.md).

## Value

The registry entry, invisibly.

## Examples

``` r
# A package registers its advisor, usually from .onLoad(); "utils"
# stands in for that package here (registering a package replaces its
# existing entry, so a real package uses its own name)
register_advisor(
  package = "utils",
  questions = "toy",
  classes = "toy_fit",
  advise = function(x, ...) paste("The data have", nrow(x), "rows."),
  interpret = function(x, ...) "A toy result.",
  title = "A toy advisor"
)
advisors()
#> # A tibble: 16 × 5
#>    package       title                               installed questions classes
#>    <chr>         <chr>                               <lgl>     <list>    <list> 
#>  1 stats         General statistics: study design a… TRUE      <chr [5]> <chr>  
#>  2 lme4          Mixed models: lmer() and glmer()    TRUE      <chr [1]> <chr>  
#>  3 glmmTMB       Mixed models for overdispersed and… TRUE      <chr [1]> <chr>  
#>  4 mgcv          Additive models with smooth effect… TRUE      <chr [1]> <chr>  
#>  5 aods3         Overdispersed proportions and coun… TRUE      <chr [1]> <chr>  
#>  6 vegan         Community ordination and multivari… TRUE      <chr [1]> <chr>  
#>  7 brms          Bayesian regression and multilevel… TRUE      <chr [1]> <chr>  
#>  8 tidydiversity Community ecology: ordination and … TRUE      <chr [5]> <chr>  
#>  9 tidymetr      Meta-analysis: pooled effects, mod… TRUE      <chr [4]> <chr>  
#> 10 tidyinvadr    Invasion biology: lag phases, esta… TRUE      <chr [5]> <chr>  
#> 11 tidybiotek    Biotechnology: dose-response, qPCR… TRUE      <chr [6]> <chr>  
#> 12 tidypopr      Population ecology and genetics: g… TRUE      <chr [6]> <chr>  
#> 13 tidysoilr     Soil analysis: profiles, texture, … TRUE      <chr [6]> <chr>  
#> 14 tidymapr      Spatial ecology: distributions, sp… TRUE      <chr [5]> <chr>  
#> 15 tidyepidemio  Epidemiology: outbreaks, associati… TRUE      <chr [6]> <chr>  
#> 16 utils         A toy advisor                       TRUE      <chr [1]> <chr>  
```
