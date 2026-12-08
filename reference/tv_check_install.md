# Check the tidyvisor installation and R environment

Checks your R version, platform, library permissions, installed
ecosystem packages, key dependencies and optional spatial packages, and
prints the exact R commands to install or update anything missing or
outdated.

By default `tv_check_install()` works offline (`online = FALSE`),
checking which packages are installed locally. Set `online = TRUE` to
query `repos` with
[`utils::available.packages()`](https://rdrr.io/r/utils/available.packages.html)
and also flag installed packages that have a newer version available.

## Usage

``` r
tv_check_install(
  packages = NULL,
  online = FALSE,
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"),
  quiet = FALSE
)
```

## Arguments

- packages:

  Character vector of ecosystem packages to check, or `NULL` (the
  default) to check all nine packages in the ecosystem: `tidyvisor`,
  `tidydiversity`, `tidymapr`, `tidyepidemio`, `tidymetr`, `tidybiotek`,
  `tidysoilr`, `tidyinvadr` and `tidypopr`.

- online:

  Logical; if `TRUE`, query `repos` for the latest available versions so
  outdated packages are flagged. If the repositories cannot be reached,
  a warning is issued and the check continues offline.

- repos:

  Character vector of repository URLs used in fix commands and, when
  `online = TRUE`, queried for available versions.

- quiet:

  Logical; if `TRUE`, suppress the printed report and only return the
  result tibble invisibly.

## Value

Invisibly, a
[`tibble::tibble()`](https://tibble.tidyverse.org/reference/tibble.html)
with one row per checked package and columns:

- `package`: package name.

- `role`: `"ecosystem"`, `"dependency"` or `"optional"`.

- `installed`: logical, whether the package is installed.

- `version`: installed version string, or `NA` when not installed.

- `latest`: latest version available from `repos`, or `NA` when
  `online = FALSE` or the package is not listed in `repos`.

- `status`: `"ok"`, `"missing"`, `"outdated"` or
  `"optional, not installed"`.

- `fix`: exact R command to install or update the package, or `""` when
  `"ok"`.

## See also

[`advisors()`](https://tidyvisor.in4metrix.dev/reference/advisors.md)

## Examples

``` r
res <- tv_check_install()
#> 
#> ── tidyvisor: installation check ───────────────────────────────────────────────
#> ✔ R version: 4.6.2 (meets minimum 4.1.0)
#> ℹ Platform: x86_64-pc-linux-gnu
#> ✔ First library path is writable: /home/runner/work/_temp/Library
#> 
#> ── Ecosystem packages ──
#> 
#> ✔ tidyvisor (0.2.0)
#> ✔ tidydiversity (0.3.0)
#> ✔ tidymapr (0.3.0)
#> ✔ tidyepidemio (1.2.0.9000)
#> ✖ tidymetr (missing)
#> ✖ tidybiotek (missing)
#> ✖ tidysoilr (missing)
#> ✖ tidyinvadr (missing)
#> ✖ tidypopr (missing)
#> 
#> ── Key dependencies ──
#> 
#> ✔ ggplot2 (4.0.5)
#> ✔ dplyr (1.2.1)
#> ✔ rlang (1.3.0)
#> ✔ cli (3.6.6)
#> ✔ Rcpp (1.1.2)
#> ✔ recipes (1.4.0)
#> ✔ parsnip (1.7.0)
#> 
#> ── Optional spatial packages ──
#> 
#> ℹ sf (optional, not installed)
#> ℹ terra (optional, not installed)
#> 
#> ── Problems and fixes ──
#> 
#> ! tidymetr (missing): `install.packages("tidymetr", repos =
#>   c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))`
#> ! tidybiotek (missing): `install.packages("tidybiotek", repos =
#>   c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))`
#> ! tidysoilr (missing): `install.packages("tidysoilr", repos =
#>   c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))`
#> ! tidyinvadr (missing): `install.packages("tidyinvadr", repos =
#>   c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))`
#> ! tidypopr (missing): `install.packages("tidypopr", repos =
#>   c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))`
#> Run this command to install or update all missing and outdated packages:
#> install.packages(c("tidymetr", "tidybiotek", "tidysoilr", "tidyinvadr", "tidypopr"), repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"))
#> ℹ Keep packages up to date automatically with `tv_update(auto = TRUE)`, or update now with `tv_update()`.
res
#> # A tibble: 18 × 7
#>    package       role       installed version    latest status             fix  
#>    <chr>         <chr>      <lgl>     <chr>      <chr>  <chr>              <chr>
#>  1 tidyvisor     ecosystem  TRUE      0.2.0      NA     ok                 ""   
#>  2 tidydiversity ecosystem  TRUE      0.3.0      NA     ok                 ""   
#>  3 tidymapr      ecosystem  TRUE      0.3.0      NA     ok                 ""   
#>  4 tidyepidemio  ecosystem  TRUE      1.2.0.9000 NA     ok                 ""   
#>  5 tidymetr      ecosystem  FALSE     NA         NA     missing            "ins…
#>  6 tidybiotek    ecosystem  FALSE     NA         NA     missing            "ins…
#>  7 tidysoilr     ecosystem  FALSE     NA         NA     missing            "ins…
#>  8 tidyinvadr    ecosystem  FALSE     NA         NA     missing            "ins…
#>  9 tidypopr      ecosystem  FALSE     NA         NA     missing            "ins…
#> 10 ggplot2       dependency TRUE      4.0.5      NA     ok                 ""   
#> 11 dplyr         dependency TRUE      1.2.1      NA     ok                 ""   
#> 12 rlang         dependency TRUE      1.3.0      NA     ok                 ""   
#> 13 cli           dependency TRUE      3.6.6      NA     ok                 ""   
#> 14 Rcpp          dependency TRUE      1.1.2      NA     ok                 ""   
#> 15 recipes       dependency TRUE      1.4.0      NA     ok                 ""   
#> 16 parsnip       dependency TRUE      1.7.0      NA     ok                 ""   
#> 17 sf            optional   FALSE     NA         NA     optional, not ins… "ins…
#> 18 terra         optional   FALSE     NA         NA     optional, not ins… "ins…
```
