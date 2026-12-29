# Keep your installed packages up to date

`tv_update()` keeps the packages you have installed up to date. There is
no need to uninstall anything first: installing a newer version of a
package replaces the old one.

- `tv_update()` (or `auto = NULL`) updates your installed packages now
  with
  [`utils::update.packages()`](https://rdrr.io/r/utils/update.packages.html),
  then tells you which packages were updated, from which version to
  which version.

- `tv_update(auto = TRUE)` turns on a weekly automatic check. It adds a
  short, clearly marked block to your `.Rprofile`. Each time you start R
  in an interactive session, the block checks whether a week has passed
  since the last check and, if so, updates your packages.

- `tv_update(auto = FALSE)`, or `tv_update_off()`, turns the weekly
  check off again. It removes the block and nothing else from your
  `.Rprofile`.

The `.Rprofile` used is the one R reads at start up: the file named in
the `R_PROFILE_USER` environment variable if it is set, otherwise
`~/.Rprofile` (the same file that `usethis::edit_r_profile()` opens).

## Usage

``` r
tv_update(
  auto = NULL,
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org"),
  ask = interactive()
)

tv_update_off(ask = interactive())
```

## Arguments

- auto:

  `NULL` (the default) to update packages now, `TRUE` to turn on the
  weekly automatic check, or `FALSE` to turn it off.

- repos:

  Character vector of repository URLs to update from. The default uses
  r-universe (binaries of the tidyvisor packages) and CRAN.

- ask:

  Logical; if `TRUE` (the default in interactive sessions), ask before
  changing your `.Rprofile`.

## Value

- With `auto = NULL`, invisibly, a
  [`tibble::tibble()`](https://tibble.tidyverse.org/reference/tibble.html)
  with one row per updated package and columns `package`, `old` (the
  version before) and `new` (the version after). It has no rows if
  nothing was updated.

- With `auto = TRUE` or `auto = FALSE`, invisibly, `TRUE` if the
  `.Rprofile` was changed and `FALSE` if it was not.

## Asking first

`tv_update()` never changes your `.Rprofile` without asking. In an
interactive session it shows you the file and the lines it will add or
remove, and asks you to confirm (unless you set `ask = FALSE`). Outside
an interactive session it does not touch your `.Rprofile` at all; it
prints the block instead, so you can paste it into the file yourself.

## Windows and loaded packages

On Windows, R cannot replace a package that is loaded in the current
session, because its files (DLLs) are locked. If this happens,
`tv_update()` lists the packages that could not be updated. Close and
restart R (or RStudio), do not load any packages, and run `tv_update()`
again.

## See also

[`tv_check_install()`](https://tidyvisor.in4metrix.dev/reference/tv_check_install.md)
to check your installation.

## Examples

``` r
if (FALSE) { # \dontrun{
# Update all installed packages now
tv_update()

# Check for updates once a week, each time R starts
tv_update(auto = TRUE)

# Turn the weekly check off again
tv_update(auto = FALSE)
} # }
```
