# nolint start: line_length_linter. Interpretation sentences read better unbroken.
# Interpretations that tidyvisor gives itself, for results whose package
# does not yet explain them. A package that registers an advisor for the
# same class takes precedence, so these step aside once the companion
# explains its own results.
tv_own_interpreters <- function() {
  list(td_hill = tv_interpret_hill)
}

# The interpreter tidyvisor itself has for `x`, or NULL
tv_own_interpreter <- function(x) {
  own <- tv_own_interpreters()
  hit <- intersect(class(x), names(own))
  if (length(hit)) own[[hit[1]]] else NULL
}

# ---- Hill numbers (tidydiversity::div_hill()) --------------------------------------

# Columns of a div_hill() result that are not the site or its groups
tv_hill_meta <- c("q", "n", "diversity", "type", "tau", "reftime")

tv_interpret_hill <- function(x, ...) {
  df <- as.data.frame(unclass(x), stringsAsFactors = FALSE)
  if (!all(c("q", "n", "diversity") %in% names(df))) {
    cli::cli_abort("A Hill-number result needs the columns {.field q}, {.field n} and {.field diversity}.")
  }
  # The site is the last identifying column, as tidydiversity's plots take
  # it; the others (grouping columns, and the dimension when several are
  # stacked) are part of each site's name.
  id_cols <- setdiff(names(df), tv_hill_meta)
  site_col <- if (length(id_cols)) id_cols[length(id_cols)] else NULL
  dims <- if ("type" %in% names(df)) unique(as.character(df$type)) else "TD"
  # Each site is named by its site value, with its groups (and dimension)
  # in brackets: "MW0200 (wet)".
  label_cols <- c(id_cols, if (length(dims) > 1) "type")
  extra <- setdiff(label_cols, site_col)
  df$.label <- if (is.null(site_col)) "the sample" else as.character(df[[site_col]])
  if (length(extra)) {
    df$.label <- sprintf("%s (%s)", df$.label, do.call(paste, c(lapply(df[extra], as.character), sep = ", ")))
  }
  labels <- unique(df$.label)
  dim_of <- vapply(labels, function(l) if ("type" %in% names(df)) as.character(df$type[df$.label == l][1]) else "TD", "", USE.NAMES = FALSE)
  qs <- sort(unique(df$q))
  td <- identical(dims, "TD")
  # Diversity of a site at order q (NA when that order was not computed)
  d_at <- function(lab, q) {
    v <- df$diversity[df$.label == lab & abs(df$q - q) < 1e-8]
    if (length(v)) v[1] else NA_real_
  }
  n_of <- vapply(labels, function(l) df$n[df$.label == l][1], 0)
  has <- function(q) any(abs(qs - q) < 1e-8)

  s <- list()

  # Overview
  what <- if (td) {
    c(
      "Hill numbers give diversity as an effective number of species: a value of 10 means as diverse as a community of 10 equally common species, so every order is in the same unit and can be compared.",
      "The order q sets how much common species count: q = 0 is species richness, where every species counts the same, however rare; q = 1 is the exponential of Shannon entropy, where species count in proportion to their abundance; q = 2 is the inverse Simpson index, which counts mainly the dominant species."
    )
  } else {
    c(
      sprintf(
        "Hill numbers of %s diversity, as effective numbers (Chao, Chiu and Jost 2014): at every order they are on the same scale as species richness, so they can be compared.",
        paste(c(TD = "taxonomic", PD = "phylogenetic", FD = "functional")[dims], collapse = ", ")
      ),
      "The order q sets how much common species count: q = 0 counts every species the same, q = 1 weighs them by abundance and q = 2 counts mainly the dominant ones."
    )
  }
  s$Overview <- c(
    sprintf(
      "Observed Hill numbers for %d %s%s, at order%s q = %s.",
      sum(dim_of == dims[1]), if (sum(dim_of == dims[1]) == 1) "site" else "sites",
      if (length(id_cols) > 1) sprintf(" (in groups of %s)", paste(id_cols[-length(id_cols)], collapse = ", ")) else "",
      if (length(qs) > 1) "s" else "", paste(tv_q(qs), collapse = ", ")
    ),
    what,
    "These are the values observed in the samples, not estimates of the true diversity: observed values, richness above all, grow with the number of individuals sampled."
  )

  # One line per site
  site_line <- function(lab) {
    parts <- character()
    if (has(0)) {
      parts <- c(parts, sprintf("%s %s", tv_whole(d_at(lab, 0)), if (td) "species" else "effective species at q = 0"))
    }
    if (has(1)) {
      d1 <- d_at(lab, 1)
      parts <- c(parts, if (td) {
        sprintf("Shannon diversity %s (Shannon index H = %s)", tv_num(d1), tv_num(log(d1)))
      } else {
        sprintf("%s at q = 1", tv_num(d1))
      })
    }
    if (has(2)) {
      d2 <- d_at(lab, 2)
      parts <- c(parts, if (td) {
        sprintf("inverse Simpson diversity %s (Gini-Simpson index %s)", tv_num(d2), tv_num(1 - 1 / d2))
      } else {
        sprintf("%s at q = 2", tv_num(d2))
      })
    }
    other <- qs[!vapply(qs, function(q) any(abs(q - c(0, 1, 2)) < 1e-8), TRUE)]
    for (q in other) parts <- c(parts, sprintf("%s at q = %s", tv_num(d_at(lab, q)), tv_q(q)))
    sprintf("%s: %s; n = %s.", lab, paste(parts, collapse = ", "), tv_whole(n_of[[lab]]))
  }
  shown <- labels
  if (length(labels) > 20) shown <- labels[seq_len(20)]
  s$`By site` <- c(
    vapply(shown, site_line, "", USE.NAMES = FALSE),
    if (length(labels) > 20) sprintf("And %d more sites; the table of the result has them all.", length(labels) - 20),
    if (td && has(1) && has(2)) "Shannon's H is the natural log of the q = 1 value; the Gini-Simpson index is the chance that two individuals drawn at random are of different species. Report the Hill numbers, which are effective numbers of species, rather than these indices."
  )

  # Comparing sites, within each dimension when several are stacked
  dim_name <- c(TD = "Taxonomic diversity", PD = "Phylogenetic diversity", FD = "Functional diversity")
  cmp <- unlist(lapply(dims, function(d) {
    labs <- labels[dim_of == d]
    if (length(labs) < 2) return(character())
    out <- tv_hill_compare(labs, qs, d_at, d == "TD")
    if (length(dims) > 1) paste0(dim_name[[d]], ". ", out) else out
  }))
  if (length(cmp)) s$`Comparing the sites` <- cmp

  # Evenness, for taxonomic diversity
  even <- tv_hill_evenness(labels[dim_of == "TD"], d_at, has, TRUE)
  if (length(even)) s$Evenness <- even

  # Sampling effort and uncertainty
  first <- labels[dim_of == dims[1]]
  s$Cautions <- tv_hill_cautions(first, qs, d_at, n_of[first], has)

  s$`How to read the figure` <- c(
    "plot_result (or autoplot() of the result) draws a diversity profile: diversity on the vertical axis against the order q, one line per site.",
    "A steep fall from q = 0 to q = 2 means that a few species are common and many are rare; a flat line means that the species are about equally common.",
    "Lines that cross show that which site is more diverse depends on q, so no single diversity index ranks those sites."
  )

  s$`What to do next` <- tv_hill_next(attr(x, "tv_columns") %||% list(site = site_col), td)
  s$`For the paper` <- tv_hill_paper(labels[dim_of == dims[1]], qs, d_at, n_of, has, dims[1] == "TD")

  tab <- df[, c(label_cols, "q", "n", "diversity"), drop = FALSE]
  structure(list(sections = s, tables = list(diversity = tibble::as_tibble(tab))), class = "tv_interpretation")
}

# Highest and lowest sites at each order, and whether the ranking changes
tv_hill_compare <- function(labels, qs, d_at, td) {
  name_q <- function(q) {
    if (!td) return(sprintf("diversity at q = %s", tv_q(q)))
    if (abs(q) < 1e-8) "richness" else if (abs(q - 1) < 1e-8) "Shannon diversity (q = 1)" else if (abs(q - 2) < 1e-8) "inverse Simpson diversity (q = 2)" else sprintf("diversity at q = %s", tv_q(q))
  }
  out <- character()
  vals <- lapply(qs, function(q) vapply(labels, d_at, 0, q = q))
  for (i in seq_along(qs)) {
    v <- vals[[i]]
    if (all(is.na(v))) next
    hi <- names(v)[v == max(v, na.rm = TRUE) & !is.na(v)]
    lo <- names(v)[v == min(v, na.rm = TRUE) & !is.na(v)]
    fmt <- if (td && abs(qs[i]) < 1e-8) tv_whole else tv_num
    fold <- max(v, na.rm = TRUE) / min(v, na.rm = TRUE)
    out <- c(out, if (max(v, na.rm = TRUE) - min(v, na.rm = TRUE) < 1e-8) {
      sprintf("%s: the same at every site, %s.", tv_cap(name_q(qs[i])), fmt(max(v, na.rm = TRUE)))
    } else {
      sprintf(
        "%s: highest at %s, with %s; lowest at %s, with %s%s.",
        tv_cap(name_q(qs[i])), paste(hi, collapse = " and "), fmt(max(v, na.rm = TRUE)),
        paste(lo, collapse = " and "), fmt(min(v, na.rm = TRUE)),
        if (is.finite(fold) && fold >= 1.05) {
          txt <- sprintf("%.1f", fold)
          # read aloud: "an 8.7-fold", "an 11.3-fold", "an 18.0-fold"
          sprintf("; %s %s-fold range", if (grepl("^(8|11\\.|18\\.)", txt)) "an" else "a", txt)
        } else {
          ""
        }
      )
    })
  }
  if (length(qs) > 1) {
    first <- vals[[1]]
    last <- vals[[length(vals)]]
    # pairs of sites whose order is reversed between the lowest and highest q
    pairs <- character()
    for (a in seq_along(labels)) for (b in seq_along(labels)) {
      crossed <- !anyNA(c(first[a], first[b], last[a], last[b])) &&
        sign(first[a] - first[b]) * sign(last[a] - last[b]) < 0
      if (a < b && crossed) {
        lead <- if (first[a] > first[b]) c(a, b) else c(b, a)
        pairs <- c(pairs, sprintf("%s has more %s than %s but lower diversity at q = %s",
                                  labels[lead[1]], if (td && abs(qs[1]) < 1e-8) "species" else sprintf("diversity at q = %s", tv_q(qs[1])),
                                  labels[lead[2]], tv_q(qs[length(qs)])))
      }
    }
    out <- c(out, if (length(pairs)) {
      c(
        sprintf("The ranking of the sites changes with q (their profiles cross): %s%s.",
                paste(utils::head(pairs, 3), collapse = "; "),
                if (length(pairs) > 3) sprintf("; and %d more such %s", length(pairs) - 3, if (length(pairs) == 4) "pair" else "pairs") else ""),
        "Where profiles cross, one site has more species but is dominated by a few of them. Say which order you compare at, and report more than one."
      )
    } else {
      "The ranking of the sites is the same at every order, so the sites differ consistently in diversity, whether rare or common species are weighted."
    })
  }
  out
}

tv_hill_evenness <- function(labels, d_at, has, td) {
  if (!has(0) || !(has(1) || has(2))) return(character())
  qe <- if (has(2)) 2 else 1
  ratio <- vapply(labels, function(l) d_at(l, qe) / d_at(l, 0), 0)
  ok <- is.finite(ratio)
  if (!any(ok)) return(character())
  if (all(abs(ratio[ok] - 1) < 1e-6)) {
    return("Every species has the same weight at every site, as when each row counts as one record of a species (presence-only data): the orders q then do not differ, and evenness cannot be judged. Give a column of counts to compare common and rare species.")
  }
  if (sum(ok) == 1) {
    return(sprintf(
      "Evenness as the ratio of diversity at q = %d to richness (from 1 when all species are equally common, towards 0 when one dominates) is %s.",
      qe, tv_num(ratio[ok])
    ))
  }
  out <- sprintf(
    "Evenness as the ratio of diversity at q = %d to richness (from 1 when all species are equally common, towards 0 when one dominates) ranges from %s at %s to %s at %s.",
    qe, tv_num(min(ratio[ok])), names(ratio)[ok][which.min(ratio[ok])],
    tv_num(max(ratio[ok])), names(ratio)[ok][which.max(ratio[ok])]
  )
  if (td && has(1)) {
    j <- vapply(labels, function(l) {
      d0 <- d_at(l, 0)
      if (is.na(d0) || d0 <= 1) NA_real_ else log(d_at(l, 1)) / log(d0)
    }, 0)
    if (any(is.finite(j))) {
      jo <- j[is.finite(j)]
      out <- c(out, sprintf(
        "Pielou's evenness J (Shannon's H divided by the log of richness) ranges from %s at %s to %s at %s.",
        tv_num(min(jo)), names(jo)[which.min(jo)], tv_num(max(jo)), names(jo)[which.max(jo)]
      ))
    }
  }
  c(out, "Evenness measures depend on richness and on sample size; compare them between sites only at similar sample sizes.")
}

tv_hill_cautions <- function(labels, qs, d_at, n_of, has) {
  out <- character()
  if (length(labels) > 1 && all(is.finite(n_of)) && min(n_of) > 0) {
    ratio <- max(n_of) / min(n_of)
    lo <- names(n_of)[which.min(n_of)]
    hi <- names(n_of)[which.max(n_of)]
    out <- c(out, sprintf(
      "Sample sizes (n, individuals or records, or sampling units for incidence data) range from %s at %s to %s at %s%s.",
      tv_whole(min(n_of)), lo, tv_whole(max(n_of)), hi,
      if (ratio >= 1.5) sprintf(", a %s-fold difference", tv_num(ratio)) else ""
    ))
    if (ratio >= 1.5) {
      out <- c(out, "Observed richness rises with the number of individuals sampled, so the sites with more individuals look richer partly because more was sampled there. Before saying that sites differ, compare them at the same sample coverage or estimate their asymptotic diversity (see What to do next). Diversity at q = 2 depends least on sample size, richness most.")
    }
  }
  small <- names(n_of)[is.finite(n_of) & n_of < 20]
  if (length(small)) {
    out <- c(out, sprintf("Fewer than 20 individuals or records at %s: diversity there is poorly known, and richness is almost certainly underestimated.", paste(small, collapse = "; ")))
  }
  c(out, "These are single values with no confidence interval or test, so they cannot show on their own whether two sites differ; the intervals come from bootstrapping (div_estimate()) or, with replicate samples per habitat, from a model of the replicate values.")
}

tv_hill_next <- function(cols, td) {
  # The columns the result was made from, when the MCP diversity tool kept
  # them; otherwise the site column and the usual names.
  known <- !is.null(cols$species)
  args <- sprintf(
    "data, site = %s, species = %s%s", cols$site %||% "site", cols$species %||% "species",
    if (known && is.null(cols$abundance)) "" else sprintf(", abundance = %s", cols$abundance %||% "abundance")
  )
  c(
    if (!known) "Use the same columns as for div_hill() (leave out abundance for presence-only records).",
    "Compare the sites at the same sample coverage (Chao and Jost 2012), the fair comparison when sample sizes differ:",
    sprintf("tidydiversity::div_standardise(%s)", args),
    "Estimate the asymptotic diversity of each site, with bootstrap confidence intervals; sites whose intervals do not overlap differ:",
    sprintf("tidydiversity::div_estimate(%s)", args),
    "See how complete each sample is (its sample coverage); below about 0.9, more sampling would still add species:",
    sprintf("tidydiversity::div_coverage(%s)", args),
    if (td) "For how evenly abundance is shared, tidydiversity::div_evenness() gives Chao and Ricotta's five evenness classes, which do not depend on richness."
  )
}

tv_hill_paper <- function(labels, qs, d_at, n_of, has, td) {
  range_txt <- function(q, fmt = tv_num) {
    v <- vapply(labels, d_at, 0, q = q)
    if (max(v, na.rm = TRUE) - min(v, na.rm = TRUE) < 1e-8) {
      return(sprintf("was %s at every site", fmt(v[1])))
    }
    sprintf("ranged from %s at %s to %s at %s", fmt(min(v, na.rm = TRUE)), names(v)[which.min(v)],
            fmt(max(v, na.rm = TRUE)), names(v)[which.max(v)])
  }
  parts <- character()
  if (length(labels) > 1) {
    if (has(0)) {
      parts <- c(parts, sprintf("observed %s %s", if (td) "species richness" else "diversity at q = 0",
                                range_txt(0, if (td) tv_whole else tv_num)))
    }
    if (has(1)) parts <- c(parts, sprintf("%s %s", if (td) "Shannon diversity (Hill number of order 1)" else "diversity at q = 1", range_txt(1)))
    if (has(2)) parts <- c(parts, sprintf("%s %s", if (td) "inverse Simpson diversity (order 2)" else "diversity at q = 2", range_txt(2)))
  }
  c(
    if (length(parts)) {
      sprintf("Example: \"Across %d sites, %s, in effective numbers of species (Hill 1973; Chao, Chiu and Jost 2014).\"",
              length(labels), tv_and(parts))
    },
    "Report the number of individuals (or sampling units) at each site, whether the data are abundances or incidences, and whether diversity was compared at equal sample coverage or as asymptotic estimates.",
    "Cite tidydiversity for the computation, with its version (citation(\"tidydiversity\"))."
  )
}

# "a, b and c"
tv_and <- function(x) if (length(x) < 2) x else paste(paste(x[-length(x)], collapse = ", "), "and", x[length(x)])

tv_q <- function(q) format(q, trim = TRUE, drop0trailing = TRUE)

tv_cap <- function(x) paste0(toupper(substring(x, 1, 1)), substring(x, 2))

# nolint end
