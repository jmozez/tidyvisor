# nolint start: line_length_linter. Tool descriptions and R calls read better unbroken.

# ---- The table of analysis tools -------------------------------------------------
#
# Each analysis tool of the MCP server is one entry of this table. An entry
# names the tool, the package that does the work, the description the
# assistant reads, and `call`: the R code the tool runs, written as a
# template. In the template
#
# * `{name}` is replaced by the column or the value given for argument `name`;
# * `[| ... |]` is left out when an argument inside it was not given;
# * `{!name}` puts in the bare value of a choice (for a function name);
# * `{?name}` puts in nothing, but keeps its `[| ... |]` only when `name` was
#   given.
#
# Columns are checked against the data and written as names, and values are
# checked against their type and written with deparse(), so the code run is
# exactly the code shown to the user, and nothing the assistant sends is run
# as code. Adding a function is adding an entry.
#
# Other fields: `columns` and `options` (the arguments), `input` ("data", or
# "result" for a tool that works on a stored result of `classes`), `plot` (a
# template for plot_result, when the result has no autoplot() method),
# `summary` (what the assistant sees instead of the result table), `show`
# (which of the result table and glance() to show) and `note` (a line added
# to every answer).

tv_mcp_col <- function(description, required = TRUE, multiple = FALSE, as = c("names", "formula")) {
  list(kind = "column", description = description, required = required, multiple = multiple, as = match.arg(as))
}
tv_mcp_enum <- function(values, description, required = FALSE) {
  list(kind = "enum", values = values, description = description, required = required)
}
tv_mcp_num <- function(description, required = FALSE, integer = FALSE, min = -Inf) {
  list(kind = if (integer) "integer" else "number", description = description, required = required, min = min)
}
tv_mcp_str <- function(description, required = FALSE, multiple = FALSE) {
  list(kind = "string", description = description, required = required, multiple = multiple)
}
tv_mcp_nums <- function(description, required = FALSE) {
  list(kind = "numbers", description = description, required = required)
}

tv_mcp_spec <- function(name, package, title, description, call, columns = list(), options = list(),
                        input = "data", classes = NULL, plot = NULL, summary = NULL,
                        show = c("table", "glance"), note = NULL, needs = NULL, explain = NULL,
                        table_rows = NULL) {
  list(
    name = name, package = package, title = title, description = description, call = call,
    columns = columns, options = options, input = input, classes = classes, plot = plot,
    summary = summary, show = show, note = note, needs = needs, explain = explain,
    table_rows = table_rows
  )
}

# Health records stay on the computer: these tools return estimates and
# counts per group only.
tv_mcp_health_note <- "Only aggregate estimates and counts per group are returned; no individual records."

# The effect-size columns shared by the meta-analysis tools
tv_mcp_meta_columns <- list(
  m1 = tv_mcp_col("SMD, MD: column of group 1 (treatment) means.", FALSE),
  sd1 = tv_mcp_col("SMD, MD: column of group 1 standard deviations.", FALSE),
  n1 = tv_mcp_col("SMD, MD, RR, OR: column of group 1 sizes (for RR and OR, the total in the group, not the non-events).", FALSE),
  m2 = tv_mcp_col("SMD, MD: column of group 2 (control) means.", FALSE),
  sd2 = tv_mcp_col("SMD, MD: column of group 2 standard deviations.", FALSE),
  n2 = tv_mcp_col("SMD, MD, RR, OR: column of group 2 sizes.", FALSE),
  event1 = tv_mcp_col("RR, OR, IRR: column of events in group 1.", FALSE),
  event2 = tv_mcp_col("RR, OR, IRR: column of events in group 2.", FALSE),
  time1 = tv_mcp_col("IRR: column of person-time in group 1.", FALSE),
  time2 = tv_mcp_col("IRR: column of person-time in group 2.", FALSE),
  r = tv_mcp_col("ZCOR: column of correlations.", FALSE),
  n = tv_mcp_col("ZCOR, PLO: column of sample sizes.", FALSE),
  event = tv_mcp_col("PLO: column of events.", FALSE),
  yi = tv_mcp_col("GEN: column of precomputed effect sizes.", FALSE),
  vi = tv_mcp_col("GEN: column of their sampling variances.", FALSE),
  study = tv_mcp_col("Column of study labels, for tables and the forest plot.", FALSE)
)
tv_mcp_meta_measures <- c("SMD", "MD", "RR", "OR", "IRR", "ZCOR", "PLO", "GEN")
tv_mcp_meta_es <- paste0(
  "tidymetr::meta_effect_size(data, measure = {measure}",
  paste0("[|, ", names(tv_mcp_meta_columns), " = {", names(tv_mcp_meta_columns), "}|]", collapse = ""),
  ")"
)

tv_mcp_analyses <- function() {
  col <- tv_mcp_col
  list(
    # ---- tidysoilr ----
    tv_mcp_spec(
      "soil_texture", "tidysoilr", "Texture classes from sand, silt and clay",
      "Texture class of each soil sample from its sand, silt and clay percentages with tidysoilr::soil_texture_class() (USDA or FAO triangle). Returns the number of samples in each class and the mean sand, silt and clay. plot_result draws the texture triangle. For statistics on texture, advise (question \"texture\") recommends log-ratio coordinates.",
      "tidysoilr::soil_texture_class(data, sand = {sand}, silt = {silt}, clay = {clay}[|, system = {system}|])",
      columns = list(sand = col("Column of sand (%)."), silt = col("Column of silt (%)."), clay = col("Column of clay (%).")),
      options = list(system = tv_mcp_enum(c("usda", "fao"), "Texture system. Default \"usda\".")),
      summary = function(res, a) tv_mcp_texture_summary(res, a),
      plot = "tidysoilr::soil_texture_triangle(res, sand = {sand}, silt = {silt}, clay = {clay}[|, system = {system}|])"
    ),
    tv_mcp_spec(
      "soil_water_retention", "tidysoilr", "Water retention curves and available water",
      "Fits the van Genuchten water retention curve to measured water contents at several pressure heads with tidysoilr::soil_vg_fit(), one curve per sample, then the water held at field capacity and wilting point and the available water (tidysoilr::soil_awc()). interpret explains the fits; plot_result draws the curves.",
      "tidysoilr::soil_vg_fit(data, h = {h}, theta = {theta}[|, .by = {sample}|][|, fix_theta_r = {fix_theta_r}|]) |> tidysoilr::soil_awc([|fc = {fc}|][|, pwp = {pwp}|][|, thickness = {thickness}|])",
      columns = list(
        h = col("Column of pressure heads (suction) in cm of water, positive, such as 0, 10, 100, 330, 15000."),
        theta = col("Column of volumetric water content (m3/m3, a fraction such as 0.35)."),
        sample = col("Column naming the sample, one curve each; omit for a single curve.", FALSE)
      ),
      options = list(
        fix_theta_r = tv_mcp_num("Fix the residual water content at this value instead of fitting it."),
        fc = tv_mcp_num("Head at field capacity in cm. Default 330 (33 kPa); 100 (10 kPa) suits sandy soils.", min = 0),
        pwp = tv_mcp_num("Head at the permanent wilting point in cm. Default 15000 (1500 kPa).", min = 0),
        thickness = tv_mcp_num("Thickness of the layer in cm, to give the available water in mm.", min = 0)
      )
    ),
    tv_mcp_spec(
      "soil_carbon_stock", "tidysoilr", "Soil organic carbon stocks to a fixed depth",
      "Soil organic carbon stock of each profile to a fixed depth (default 0 to 30 cm, as IPCC) from horizon data: organic carbon, bulk density and coarse fragments per layer, with tidysoilr::soil_carbon_stock() and soil_carbon_total(). One row per horizon in the data. Returns the stock in Mg C per ha for each profile and how much of the depth the layers cover. interpret explains the stocks; plot_result draws them.",
      "tidysoilr::soil_profile(data, id = {profile}, top = {top}, bottom = {bottom}) |> tidysoilr::soil_carbon_stock(oc = {oc}, bulk_density = {bulk_density}[|, coarse = {coarse}|][|, oc_units = {oc_units}|][|, coarse_units = {coarse_units}|]) |> tidysoilr::soil_carbon_total(soc_stock[|, from = {from}|][|, to = {to}|])",
      columns = list(
        profile = col("Column naming the profile (pit or core)."),
        top = col("Column of the top depth of each horizon (cm)."),
        bottom = col("Column of the bottom depth of each horizon (cm)."),
        oc = col("Column of organic carbon."),
        bulk_density = col("Column of bulk density (g/cm3)."),
        coarse = col("Column of coarse fragments; omit if there are none.", FALSE)
      ),
      options = list(
        oc_units = tv_mcp_enum(c("g_kg", "percent"), "Units of organic carbon. Default \"g_kg\"."),
        coarse_units = tv_mcp_enum(c("percent", "fraction"), "Units of coarse fragments. Default \"percent\"."),
        from = tv_mcp_num("Top of the depth interval in cm. Default 0.", min = 0),
        to = tv_mcp_num("Bottom of the depth interval in cm. Default 30.", min = 0)
      ),
      summary = function(res, a) tv_mcp_with_mean(res, "soc_stock", "Mean stock across profiles")
    ),

    # ---- tidyepidemio ----
    tv_mcp_spec(
      "epi_association", "tidyepidemio", "Risk ratio or odds ratio",
      "Risk ratio (cohort studies, outbreaks) or odds ratio (case-control studies) between a binary exposure and a binary outcome, both coded 1 and 0, with tidyepidemio::epi_risk_ratio() or epi_odds_ratio(), with the 2 x 2 counts. Returns aggregates only.",
      "tidyepidemio::epi_{!measure}(data, exposure = {exposure}, outcome = {outcome}[|, conf_level = {conf_level}|])",
      columns = list(exposure = col("Column of the exposure, 1 = exposed, 0 = not."), outcome = col("Column of the outcome, 1 = case, 0 = not.")),
      options = list(
        measure = tv_mcp_enum(c("risk_ratio", "odds_ratio"), "\"risk_ratio\" for cohorts and outbreaks, \"odds_ratio\" for case-control studies.", required = TRUE),
        conf_level = tv_mcp_num("Confidence level. Default 0.95.")
      ),
      show = "table", note = tv_mcp_health_note
    ),
    tv_mcp_spec(
      "epi_stratified", "tidyepidemio", "Mantel-Haenszel odds ratio across strata",
      "Odds ratio adjusted for a confounder by Mantel-Haenszel pooling across its strata (such as age group or sex), with the Breslow-Day test of whether the odds ratio differs between strata, using tidyepidemio::epi_mantel_haenszel(). Exposure and outcome coded 1 and 0. Returns aggregates only.",
      "tidyepidemio::epi_mantel_haenszel(data, exposure = {exposure}, outcome = {outcome}, strata = {strata}[|, conf_level = {conf_level}|])",
      columns = list(
        exposure = col("Column of the exposure, 1 = exposed, 0 = not."), outcome = col("Column of the outcome, 1 = case, 0 = not."),
        strata = col("Column of the confounder's strata, such as age group.")
      ),
      options = list(conf_level = tv_mcp_num("Confidence level. Default 0.95.")),
      show = "table", note = tv_mcp_health_note
    ),
    tv_mcp_spec(
      "diagnostic_accuracy", "tidyepidemio", "Sensitivity, specificity and predictive values",
      "Accuracy of a diagnostic or screening test against a reference standard with tidyepidemio::epi_diagnostic(): the 2 x 2 counts, sensitivity, specificity, predictive values, likelihood ratios and Youden's index. Test and truth coded 1 (positive, diseased) and 0. Returns aggregates only.",
      "tidyepidemio::epi_diagnostic(data, test = {test}, truth = {truth})",
      columns = list(test = col("Column of the test result, 1 = positive, 0 = negative."), truth = col("Column of the reference standard, 1 = diseased, 0 = not.")),
      show = "table", note = tv_mcp_health_note
    ),
    tv_mcp_spec(
      "survival_curve", "tidyepidemio", "Kaplan-Meier survival",
      "Kaplan-Meier survival curve, by group if given, with tidyepidemio::epi_kaplan_meier(): one row per subject with the follow-up time and whether the event happened (1) or the subject was censored (0). Returns, per group, the numbers, events, median survival and survival at a few times (aggregates only). plot_result draws the curves.",
      "tidyepidemio::epi_kaplan_meier(data, time = {time}, event = {event}[|, strata = {strata}|][|, conf_level = {conf_level}|])",
      columns = list(
        time = col("Column of follow-up time."), event = col("Column of the event indicator, 1 = event, 0 = censored."),
        strata = col("Column of groups to compare; omit for one curve.", FALSE)
      ),
      options = list(
        times = tv_mcp_nums("Times at which to report survival. Default: the quartiles of follow-up."),
        conf_level = tv_mcp_num("Confidence level. Default 0.95.")
      ),
      summary = function(res, a) tv_mcp_km_summary(res, a$times),
      plot = "ggplot2::ggplot(res, ggplot2::aes(time, estimate[|{?strata}, colour = strata|])) + ggplot2::geom_step() + ggplot2::coord_cartesian(ylim = c(0, 1)) + ggplot2::labs(x = \"Time\", y = \"Survival\"[|{?strata}, colour = NULL|])",
      show = "table", note = tv_mcp_health_note
    ),

    # ---- tidymetr ----
    tv_mcp_spec(
      "meta_analysis", "tidymetr", "Random-effects meta-analysis",
      "Meta-analysis of studies, one row per study: computes the effect size with tidymetr::meta_effect_size() and pools it with tidymetr::meta_pool() (random effects, REML by default). Give the columns that the measure needs: SMD or MD need m1, sd1, n1, m2, sd2, n2; RR or OR need event1, n1, event2, n2; IRR needs event1, time1, event2, time2; ZCOR needs r and n; PLO needs event and n; GEN needs yi and vi. Ratios and z are on the log or z scale. interpret explains heterogeneity; plot_result draws the forest plot; publication_bias checks small-study effects.",
      paste0(tv_mcp_meta_es, " |> tidymetr::meta_pool([|method = {method}|])"),
      columns = tv_mcp_meta_columns,
      options = list(
        measure = tv_mcp_enum(tv_mcp_meta_measures, "Effect size: SMD (Hedges' g), MD, RR, OR, IRR (log ratios), ZCOR (Fisher's z), PLO (logit proportion) or GEN (precomputed).", required = TRUE),
        method = tv_mcp_enum(c("REML", "DL", "PM", "ML", "EE"), "Estimator of between-study variance; \"EE\" for a common-effect model. Default \"REML\".")
      ),
      show = c("table", "glance")
    ),
    tv_mcp_spec(
      "meta_regression", "tidymetr", "Meta-regression on study moderators",
      "Meta-regression: whether study-level moderators (such as latitude, year, dose or design) explain differences between studies, with tidymetr::meta_regress(). Same effect-size columns as meta_analysis, plus the moderator columns. interpret explains the moderators.",
      paste0(tv_mcp_meta_es, " |> tidymetr::meta_regress(mods = {moderators}[|, method = {method}|])"),
      columns = c(tv_mcp_meta_columns, list(moderators = col("Columns of study-level moderators.", multiple = TRUE, as = "formula"))),
      options = list(
        measure = tv_mcp_enum(tv_mcp_meta_measures, "Effect size, as for meta_analysis.", required = TRUE),
        method = tv_mcp_enum(c("REML", "DL", "PM", "ML"), "Estimator of residual between-study variance. Default \"REML\".")
      ),
      show = c("table", "glance")
    ),
    tv_mcp_spec(
      "meta_subgroup", "tidymetr", "Subgroup meta-analysis",
      "Pools the studies within each level of a categorical moderator (such as region, design or species) with tidymetr::meta_subgroup() and tests whether the subgroups differ. Same effect-size columns as meta_analysis, plus the group column. By default each subgroup has its own between-study variance; tau2 = \"common\" assumes one. interpret explains the subgroups and the test; plot_result draws them.",
      paste0(tv_mcp_meta_es, " |> tidymetr::meta_subgroup(group = {group}[|, method = {method}|][|, tau2 = {tau2}|])"),
      columns = c(tv_mcp_meta_columns, list(group = col("Column of the subgroup each study belongs to."))),
      options = list(
        measure = tv_mcp_enum(tv_mcp_meta_measures, "Effect size, as for meta_analysis.", required = TRUE),
        method = tv_mcp_enum(c("REML", "DL", "PM", "ML", "EE"), "Estimator of between-study variance. Default \"REML\"."),
        tau2 = tv_mcp_enum(c("separate", "common"), "Between-study variance in each subgroup (\"separate\", the default) or one for all (\"common\").")
      ),
      show = c("table", "glance")
    ),
    tv_mcp_spec(
      "publication_bias", "tidymetr", "Small-study effects and trim-and-fill",
      "Checks a stored meta_analysis result for small-study effects (publication bias): Egger's regression test with tidymetr::meta_egger(), then the trim-and-fill estimate with tidymetr::meta_trimfill(), which is stored as a new result. With fewer than 10 studies the tests have little power: say so.",
      "egger <- tidymetr::meta_egger(res)\ntidymetr::meta_trimfill(res)",
      input = "result", classes = "meta_fit",
      summary = function(res, a) tv_mcp_bias_summary(res, a)
    ),

    # ---- tidypopr ----
    tv_mcp_spec(
      "population_growth", "tidypopr", "Population growth models",
      "Fits exponential, logistic and Gompertz growth to a count time series by maximum likelihood with tidypopr::pop_growth() and compares them by AIC: growth rate r, carrying capacity K and doubling time. One row per census. interpret explains the fits; plot_result draws them.",
      "tidypopr::pop_growth(data, time = {time}, count = {count}[|, model = {model}|][|, .by = {population}|])",
      columns = list(
        time = col("Column of the census time (year)."), count = col("Column of the counts."),
        population = col("Column naming separate populations, fitted one by one; omit for one.", FALSE)
      ),
      options = list(model = tv_mcp_enum(c("exponential", "logistic", "gompertz"), "One model only. Default: all three, compared by AIC."))
    ),
    tv_mcp_spec(
      "population_viability", "tidypopr", "Population viability (quasi-extinction risk)",
      "Population viability analysis from a count time series (diffusion approximation, Dennis et al. 1991) with tidypopr::pop_pva(): the mean and variance of the growth rate and the probability of falling below a quasi-extinction threshold within the horizon, with bootstrap intervals. interpret explains it; plot_result draws the risk over time.",
      "tidypopr::pop_pva(data, time = {time}, count = {count}, threshold = {threshold}[|, horizon = {horizon}|], nboot = {nboot}, seed = {seed})",
      columns = list(time = col("Column of the census time (year)."), count = col("Column of the counts.")),
      options = list(
        threshold = tv_mcp_num("Quasi-extinction threshold: the count below which the population counts as lost.", required = TRUE, min = 0),
        horizon = tv_mcp_num("Years ahead. Default 50.", min = 1),
        nboot = tv_mcp_num("Bootstrap samples for the intervals. Default 1000.", integer = TRUE, min = 0),
        seed = tv_mcp_num("Random seed, so the intervals can be repeated. Default 1.", integer = TRUE)
      ),
      summary = function(res, a) tv_mcp_pva_summary(res),
      show = c("glance", "table")
    ),
    tv_mcp_spec(
      "hardy_weinberg", "tidypopr", "Hardy-Weinberg tests per locus",
      "Hardy-Weinberg equilibrium test for each locus (and population) from genotypes in long format, one row per individual and locus with genotypes such as \"108/112\", using tidypopr::pop_hwe(): observed and expected heterozygosity, Fis and an exact (Monte Carlo) p-value. interpret explains it.",
      "tidypopr::pop_hwe(data, genotype = {genotype}, locus = {locus}[|, .by = {population}|][|, sep = {sep}|], nsim = {nsim}, seed = {seed})",
      columns = list(
        genotype = col("Column of genotypes, two alleles joined by sep, such as \"108/112\"."), locus = col("Column naming the locus."),
        population = col("Column naming the population, tested separately; omit for one.", FALSE)
      ),
      options = list(
        sep = tv_mcp_str("Separator between the alleles. Default \"/\"."),
        nsim = tv_mcp_num("Monte Carlo simulations for the p-values. Default 2000.", integer = TRUE, min = 100),
        seed = tv_mcp_num("Random seed. Default 1.", integer = TRUE)
      )
    ),
    tv_mcp_spec(
      "genetic_differentiation", "tidypopr", "Fst between populations",
      "Genetic differentiation between populations (Weir and Cockerham Fst, with Fit and Fis) per locus and overall, from genotypes in long format, with tidypopr::pop_fst(). interpret explains it.",
      "tidypopr::pop_fst(data, genotype = {genotype}, locus = {locus}, pop = {population}[|, sep = {sep}|])",
      columns = list(
        genotype = col("Column of genotypes, two alleles joined by sep, such as \"108/112\"."), locus = col("Column naming the locus."),
        population = col("Column naming the population.")
      ),
      options = list(sep = tv_mcp_str("Separator between the alleles. Default \"/\"."))
    ),

    # ---- tidybiotek ----
    tv_mcp_spec(
      "dose_response", "tidybiotek", "Dose-response (EC50 and IC50)",
      "Four-parameter log-logistic dose-response curve with tidybiotek::bio_dose_response(): bottom, top, EC50 or IC50 with its interval, and the Hill slope, one curve per compound if given. interpret explains the fits; plot_result draws the curves.",
      "tidybiotek::bio_dose_response(data, dose = {dose}, response = {response}[|, .by = {compound}|])",
      columns = list(
        dose = col("Column of doses or concentrations (0 allowed for the control)."), response = col("Column of responses."),
        compound = col("Column naming the compound or curve; omit for one.", FALSE)
      )
    ),
    tv_mcp_spec(
      "enzyme_kinetics", "tidybiotek", "Michaelis-Menten enzyme kinetics",
      "Michaelis-Menten kinetics, Vmax and Km, from reaction rates at several substrate concentrations with tidybiotek::bio_enzyme_kinetics(), by nonlinear least squares (or a linearisation for teaching). interpret explains the fits; plot_result draws them.",
      "tidybiotek::bio_enzyme_kinetics(data, substrate = {substrate}, rate = {rate}[|, .by = {condition}|][|, method = {method}|])",
      columns = list(
        substrate = col("Column of substrate concentrations."), rate = col("Column of initial reaction rates."),
        condition = col("Column naming the enzyme or condition, fitted separately; omit for one.", FALSE)
      ),
      options = list(method = tv_mcp_enum(c("nls", "lineweaver_burk", "eadie_hofstee", "hanes_woolf"), "Fitting method. Default \"nls\", the one to report."))
    ),
    tv_mcp_spec(
      "qpcr_expression", "tidybiotek", "qPCR relative expression (delta-delta Ct)",
      "Relative gene expression from qPCR Ct values by the delta-delta Ct method with tidybiotek::bio_qpcr_ddct(): normalised to reference genes and to the control group. One row per well (technical replicates are averaged). Returns the mean fold change per group and gene, then each sample. interpret explains it; plot_result draws it.",
      "tidybiotek::bio_qpcr_ddct(data, ct = {ct}, gene = {gene}, sample = {sample}, group = {group}, reference_genes = {reference_genes}, control = {control}[|, efficiency = {efficiency}|])",
      columns = list(
        ct = col("Column of Ct (Cq) values."), gene = col("Column naming the gene."),
        sample = col("Column naming the biological sample."), group = col("Column of the treatment group.")
      ),
      options = list(
        reference_genes = tv_mcp_str("Reference (housekeeping) gene names, as written in the gene column.", required = TRUE, multiple = TRUE),
        control = tv_mcp_str("The control group, as written in the group column.", required = TRUE),
        efficiency = tv_mcp_num("Amplification factor per cycle; 2 means 100% efficiency. Default 2.", min = 1)
      ),
      summary = function(res, a) tv_mcp_qpcr_summary(res, a)
    ),
    tv_mcp_spec(
      "microbial_growth", "tidybiotek", "Microbial growth curves",
      "Growth curve of a culture (optical density, biomass or counts over time) with tidybiotek::bio_growth_curve(): maximum specific growth rate mu_max, lag time, asymptote and doubling time, by Gompertz, logistic, Richards or Baranyi models fitted to log values. interpret explains the fits; plot_result draws them.",
      "tidybiotek::bio_growth_curve(data, time = {time}, value = {value}[|, .by = {culture}|][|, model = {model}|])",
      columns = list(
        time = col("Column of time."), value = col("Column of the measure of growth, such as OD600 or biomass."),
        culture = col("Column naming the culture or reactor, fitted separately; omit for one.", FALSE)
      ),
      options = list(model = tv_mcp_enum(c("gompertz", "logistic", "richards", "baranyi"), "Growth model. Default \"gompertz\"."))
    ),
    tv_mcp_spec(
      "qpcr_efficiency", "tidybiotek", "qPCR efficiency from a standard curve",
      "Amplification efficiency of qPCR primers from a dilution series (a standard curve) with tidybiotek::bio_qpcr_efficiency(): Ct against log10 of the template amount, one curve per gene. Returns the slope, R squared, efficiency with its interval and whether it is acceptable (90% to 110%, as MIQE). Use its amplification factor as efficiency in qpcr_expression. interpret explains it.",
      "tidybiotek::bio_qpcr_efficiency(data, ct = {ct}, quantity = {quantity}[|, .by = {gene}|])",
      columns = list(
        ct = col("Column of Ct (Cq) values."),
        quantity = col("Column of the template amount in each standard (copies, ng or the dilution), positive."),
        gene = col("Column naming the gene or primer pair, one curve each; omit for one.", FALSE)
      )
    ),

    # ---- tidyinvadr ----
    tv_mcp_spec(
      "invasion_spread", "tidyinvadr", "Spread rate of an invasion",
      "Rate of range expansion of an invading species from dated occurrence records (longitude, latitude, year) with tidyinvadr::inv_spread_rate(): the distance of the invasion front (or the first record, or the area) from the origin regressed on time, in km per time unit. interpret explains it; plot_result draws the front over time.",
      "tidyinvadr::inv_spread_rate(data, time = {time}, lon = {lon}, lat = {lat}[|, method = {method}|])",
      columns = list(time = col("Column of the year of each record."), lon = col("Column of longitude (decimal degrees)."), lat = col("Column of latitude (decimal degrees).")),
      options = list(method = tv_mcp_enum(c("front", "first_record", "area"), "\"front\" (furthest record each year), \"first_record\" or \"area\" (square root of the occupied area). Default \"front\".")),
      show = c("glance", "table"), table_rows = 15
    ),
    tv_mcp_spec(
      "lag_phase", "tidyinvadr", "Lag phase before an invasion takes off",
      "Whether an invasion had a lag phase before it expanded, from counts of records (or occupied sites) per year, with tidyinvadr::inv_lag_phase(): a two-phase growth model against a single one, compared by AIC, with the year the lag ended. Without a count column each row counts as one record. interpret explains it; plot_result draws it.",
      "tidyinvadr::inv_lag_phase(data, time = {time}[|, count = {count}|])",
      columns = list(time = col("Column of the year."), count = col("Column of counts per year; omit if each row is one record.", FALSE)),
      show = c("glance", "table")
    ),
    tv_mcp_spec(
      "establishment", "tidyinvadr", "Establishment against propagule pressure",
      "How the chance that an introduction establishes rises with the number of individuals released (propagule pressure), with tidyinvadr::inv_establishment_prob(): one row per introduction event. Returns the fitted model and n50, the number released for a 50% chance. interpret explains it; plot_result draws the curve.",
      "tidyinvadr::inv_establishment_prob(data, established = {established}, propagules = {propagules}[|, model = {model}|])",
      columns = list(established = col("Column of whether the introduction established (TRUE/FALSE or 1/0)."), propagules = col("Column of the number of individuals introduced.")),
      options = list(model = tv_mcp_enum(c("exponential", "weibull", "logistic"), "Dose-response model. Default \"exponential\" (Leung et al. 2004).")),
      show = c("glance", "table")
    ),
    tv_mcp_spec(
      "dispersal_kernel", "tidyinvadr", "Dispersal kernels",
      "Fits dispersal kernels (Weibull, gamma, lognormal, exponential, half-normal) to observed dispersal distances with tidyinvadr::inv_dispersal_kernel() and compares them by AIC, with the mean and 99th percentile distances. interpret explains it; plot_result draws the kernels.",
      "tidyinvadr::inv_dispersal_kernel(data, distance = {distance}[|, family = {family}|][|, weights = {weights}|])",
      columns = list(distance = col("Column of dispersal distances (positive)."), weights = col("Column of weights, such as counts of seeds at each distance; omit if none.", FALSE)),
      options = list(family = tv_mcp_enum(c("weibull", "gamma", "lognormal", "exponential", "halfnormal"), "One family only. Default: all, compared by AIC.")),
      show = c("glance", "table")
    )
  )
}

# ---- Summaries the assistant sees instead of a long table --------------------------

tv_mcp_texture_summary <- function(res, a) {
  cl <- res[["texture"]]
  num <- function(v) round(mean(res[[v]], na.rm = TRUE), 1)
  tab <- as.data.frame(table(texture = as.character(cl), useNA = "ifany"), stringsAsFactors = FALSE)
  names(tab)[2] <- "samples"
  tab <- tab[tab$samples > 0, ]
  tab <- tab[order(-tab$samples), ]
  c(
    sprintf("%d samples classified; mean sand %s%%, silt %s%%, clay %s%%.", nrow(res), num(a$sand), num(a$silt), num(a$clay)),
    if (anyNA(cl)) "Samples with missing or impossible fractions have no class (NA).",
    "",
    tv_mcp_table(tab)
  )
}

tv_mcp_with_mean <- function(res, column, label) {
  v <- res[[column]]
  gaps <- sum(is.na(v))
  c(
    if (gaps) sprintf("%d of %d profiles have no stock: a value (often bulk density) is missing in a layer, or the layers do not reach the depth. Tell the user; they can fill bulk density with a pedotransfer function (advise, question \"carbon\").", gaps, length(v)),
    sprintf("%s: %s (median %s, range %s to %s, %d profiles).", label, signif(mean(v, na.rm = TRUE), 4),
            signif(stats::median(v, na.rm = TRUE), 4), signif(min(v, na.rm = TRUE), 4), signif(max(v, na.rm = TRUE), 4), sum(!is.na(v))),
    "",
    tv_mcp_table(res)
  )
}

tv_mcp_km_summary <- function(res, times = NULL) {
  if (is.null(times)) {
    times <- unique(signif(stats::quantile(res$time, c(0.25, 0.5, 0.75), names = FALSE), 3))
  }
  rows <- lapply(split(res, res$strata), function(s) {
    s <- s[order(s$time), ]
    at <- vapply(times, function(t) {
      i <- which(s$time <= t)
      if (length(i)) s$estimate[max(i)] else 1
    }, 0)
    below <- which(s$estimate <= 0.5)
    out <- data.frame(
      group = s$strata[1], subjects = s$n_risk[1], events = sum(s$n_event),
      median_survival = if (length(below)) s$time[min(below)] else NA_real_
    )
    out[paste0("survival_at_", format(times, trim = TRUE))] <- as.list(round(at, 3))
    out
  })
  tab <- do.call(rbind, rows)
  c(
    "Survival by group (median survival is NA when the curve stays above 0.5):",
    "",
    tv_mcp_table(tab)
  )
}

tv_mcp_pva_summary <- function(res) {
  h <- max(res$time)
  at <- unique(round(seq(0, h, length.out = 6)[-1]))
  keep <- vapply(at, function(t) which.min(abs(res$time - t)), 1L)
  c("Probability of falling below the threshold by each time:", "", tv_mcp_table(res[keep, ]))
}

tv_mcp_qpcr_summary <- function(res, a) {
  key <- interaction(res[[a$group]], res[[a$gene]], drop = TRUE, sep = "\r")
  rows <- lapply(split(res, key), function(s) {
    m <- mean(s$log2_fold_change)
    data.frame(
      group = s[[a$group]][1], gene = s[[a$gene]][1], samples = nrow(s),
      mean_log2_fold_change = round(m, 3), sd_log2_fold_change = round(stats::sd(s$log2_fold_change), 3),
      fold_change = round(2^m, 3)
    )
  })
  tab <- do.call(rbind, rows)
  each <- res[intersect(c("sample", a$group, a$gene, "delta_ct", "delta_delta_ct", "log2_fold_change", "fold_change"), names(res))]
  c(
    "Mean per group and gene (fold change is 2 to the mean log2 fold change, the geometric mean):",
    "",
    tv_mcp_table(tab),
    "",
    "Each sample:",
    tv_mcp_table(each)
  )
}

tv_mcp_bias_summary <- function(res, a) {
  egger <- a$.env$egger
  k <- tryCatch(tv_mcp_glance(a$.input)$nobs, error = function(e) NA)
  c(
    if (!is.na(k) && k < 10) sprintf("Caution: only %d studies; the tests of small-study effects have little power below 10, so a non-significant test does not show there is no bias.", k),
    if (!is.null(egger)) c("Egger's regression test (an intercept far from zero suggests small-study effects):", tv_mcp_table(egger), ""),
    "Trim-and-fill adjusted estimate:",
    tv_mcp_table(res),
    "",
    tv_mcp_table(tv_mcp_glance(res)[intersect(c("nobs", "tau2", "I2"), names(tv_mcp_glance(res)))])
  )
}

# ---- The engine ---------------------------------------------------------------------

tv_mcp_spec_by_name <- function(name) {
  for (s in tv_mcp_analyses()) if (identical(s$name, name)) return(s)
  NULL
}

# A column as R code: a bare name, or in backticks when it is not syntactic
tv_mcp_name <- function(x) {
  if (identical(make.names(x), x)) x else paste0("`", gsub("`", "\\\\`", x), "`")
}

# Check one argument against its type and write it as R code
tv_mcp_render_arg <- function(name, value, def, data) {
  if (def$kind == "column") {
    value <- as.character(unlist(value))
    if (!length(value) || anyNA(value) || !all(nzchar(value))) cli::cli_abort("{.arg {name}} must name a column.")
    if (!def$multiple && length(value) > 1) cli::cli_abort("{.arg {name}} takes one column.")
    tv_mcp_check_columns(data, value)
    nm <- unname(vapply(value, tv_mcp_name, ""))
    if (def$as == "formula") return(paste("~", paste(nm, collapse = " + ")))
    return(if (length(nm) > 1) sprintf("c(%s)", paste(nm, collapse = ", ")) else nm)
  }
  bad <- function(what) cli::cli_abort("{.arg {name}} must be {what}.")
  switch(def$kind,
    enum = {
      value <- as.character(unlist(value))
      if (length(value) != 1 || !value %in% def$values) bad(paste("one of", paste0("\"", def$values, "\"", collapse = ", ")))
    },
    number = ,
    integer = {
      if (!is.numeric(value) || length(value) != 1 || !is.finite(value)) bad("a number")
      if (value < def$min) bad(paste("at least", def$min))
      if (def$kind == "integer") {
        if (value != round(value)) bad("a whole number")
        value <- as.integer(value)
      }
    },
    numbers = {
      value <- unlist(value)
      if (!is.numeric(value) || !length(value) || !all(is.finite(value))) bad("numbers")
    },
    string = {
      value <- as.character(unlist(value))
      if (!length(value) || anyNA(value) || (!def$multiple && length(value) > 1)) bad(if (def$multiple) "text" else "one piece of text")
    }
  )
  if (is.integer(value)) {
    return(if (length(value) > 1) sprintf("c(%s)", paste(value, collapse = ", ")) else as.character(value))
  }
  paste(deparse(value, width.cutoff = 500L), collapse = "")
}

# Fill in a template: drop the optional parts whose arguments are missing,
# then put in the rest.
tv_mcp_fill <- function(template, code, raw = list()) {
  given <- names(code)
  opt <- gregexpr("\\[\\|.*?\\|\\]", template)
  parts <- regmatches(template, opt)[[1]]
  keep <- vapply(parts, function(p) {
    used <- regmatches(p, gregexpr("\\{[!?]?([A-Za-z_.][A-Za-z0-9_.]*)\\}", p))[[1]]
    all(gsub("[{}!?]", "", used) %in% given)
  }, TRUE)
  regmatches(template, opt) <- list(ifelse(keep, substr(parts, 3, nchar(parts) - 2), ""))
  for (nm in names(raw)) template <- gsub(paste0("{!", nm, "}"), raw[[nm]], template, fixed = TRUE)
  for (nm in given) {
    template <- gsub(paste0("{?", nm, "}"), "", template, fixed = TRUE)
    template <- gsub(paste0("{", nm, "}"), code[[nm]], template, fixed = TRUE)
  }
  left <- regmatches(template, gregexpr("\\{[!?]?[A-Za-z_.][A-Za-z0-9_.]*\\}", template))[[1]]
  if (length(left)) cli::cli_abort("Missing {.arg {gsub('[{}!?]', '', left)}}.")
  gsub("\\(\\s*,\\s*", "(", template)
}

# Defaults that make results repeatable: a seed for anything random
tv_mcp_defaults <- function(spec, args) {
  if ("seed" %in% names(spec$options) && is.null(args$seed)) args$seed <- 1L
  if ("nsim" %in% names(spec$options) && is.null(args$nsim)) args$nsim <- 2000L
  if ("nboot" %in% names(spec$options) && is.null(args$nboot)) args$nboot <- 1000L
  args
}

tv_mcp_run_analysis <- function(spec, args) {
  tv_mcp_need(c(spec$package, spec$needs), sprintf("for the %s tool", spec$name))
  if (spec$input == "result") {
    stored <- tv_mcp_get(args$result_id, "results")
    if (!inherits(stored$value, spec$classes)) {
      cli::cli_abort("{.val {args$result_id}} is not a result this tool can use: it needs a result of {.fn {spec$classes}}, such as one from meta_analysis.")
    }
    data_id <- stored$data_id
    data <- NULL
    input <- stored$value
    prior <- stored$code
  } else {
    data_id <- args$data_id
    data <- tv_mcp_get(data_id)$value
    input <- NULL
    prior <- NULL
  }
  args <- tv_mcp_defaults(spec, args)
  defs <- c(spec$columns, spec$options)
  missing <- names(defs)[vapply(defs, function(d) isTRUE(d$required), TRUE) & !names(defs) %in% names(args)]
  if (length(missing)) cli::cli_abort("Give {.arg {missing}}.")
  code <- list()
  raw <- list()
  for (nm in intersect(names(args), names(defs))) {
    code[[nm]] <- tv_mcp_render_arg(nm, args[[nm]], defs[[nm]], data)
    if (defs[[nm]]$kind == "enum") raw[[nm]] <- as.character(args[[nm]])
  }
  call <- tv_mcp_fill(spec$call, code, raw)
  # The call is the package's own template: columns were checked against the
  # data and written as names, values were checked and written with deparse(),
  # so no text from the assistant is run as code.
  env <- new.env(parent = baseenv())
  env$data <- data
  env$res <- input
  exprs <- parse(text = call, keep.source = FALSE)
  for (e in exprs) res <- eval(e, env)
  # every line but the last is a step of its own; the last makes the result
  lines <- strsplit(call, "\n", fixed = TRUE)[[1]]
  lines[length(lines)] <- paste("res <-", lines[length(lines)])
  steps <- c(prior, lines)
  plot <- if (!is.null(spec$plot)) tv_mcp_fill(spec$plot, code, raw)
  id <- tv_mcp_store(res, "results", list(data_id = data_id, code = steps, plot = plot, tool = spec$name))
  a <- lapply(args, function(v) v)
  a$.input <- input
  a$.env <- env
  body <- if (!is.null(spec$summary)) spec$summary(res, a) else tv_mcp_show(res, spec$show, spec$table_rows)
  can_interpret <- spec$explain %||% tv_mcp_explains(res)
  tv_mcp_text(
    sprintf(
      "%s stored as %s.%s",
      spec$title, id,
      paste0(
        if (can_interpret) " Call interpret with this id to explain it",
        if (can_interpret && tv_mcp_can_plot(res, plot)) ", or plot_result to draw it." else if (can_interpret) "." else if (tv_mcp_can_plot(res, plot)) " Call plot_result with this id to draw it." else ""
      )
    ),
    spec$note,
    "",
    body,
    "",
    tv_mcp_steps_code(data_id, steps)
  )
}

# The code to reproduce a result, from reading the file on
tv_mcp_steps_code <- function(data_id, steps) {
  file <- if (!is.null(data_id)) tv_mcp_get(data_id)$file
  c(
    "R code to reproduce this:",
    "```r",
    if (!is.null(file)) sprintf("data <- %s", tv_mcp_read_call(file)),
    steps,
    "```"
  )
}

# A result as text: its table and its one-row summary from glance()
tv_mcp_show <- function(res, show = c("table", "glance"), rows = NULL) {
  out <- character()
  for (part in show) {
    if (part == "glance") {
      g <- tryCatch(tv_mcp_glance(res), error = function(e) NULL)
      if (is.data.frame(g) && nrow(g)) out <- c(out, "Summary:", tv_mcp_table(g), "")
    } else {
      tab <- if (is.data.frame(res)) res else tryCatch(tv_mcp_tidy(res), error = function(e) NULL)
      if (is.data.frame(tab)) out <- c(out, if ("glance" %in% show) "Estimates:", if (is.null(rows)) tv_mcp_table(tab) else tv_mcp_table(tab, rows), "")
    }
  }
  if (!length(out)) out <- tv_text(res)
  out
}

# glance() and tidy() come with the companions (through generics), which
# tidyvisor does not import
tv_mcp_glance <- function(x) {
  if (!tv_mcp_is_installed("generics")) cli::cli_abort("glance() needs the generics package.")
  getExportedValue("generics", "glance")(x)
}
tv_mcp_tidy <- function(x) {
  if (!tv_mcp_is_installed("generics")) cli::cli_abort("tidy() needs the generics package.")
  getExportedValue("generics", "tidy")(x)
}

tv_mcp_can_interpret <- function(x) {
  cls <- class(x)
  any(vapply(tv_registry(), function(r) any(r$classes %in% cls), TRUE)) ||
    !is.null(tv_own_interpreter(x))
}

# Whether interpret() works on this result with the installed companion:
# an older companion may register the class but not yet explain every kind
# of result in it (such as growth curves before tidybiotek 0.1.0.9000).
tv_mcp_explains <- function(x) {
  tv_mcp_can_interpret(x) &&
    tryCatch({
      suppressMessages(suppressWarnings(interpret(x)))
      TRUE
    }, error = function(e) FALSE)
}

tv_mcp_has_autoplot <- function(x) {
  if (!tv_mcp_is_installed("ggplot2")) {
    return(FALSE)
  }
  any(vapply(class(x), function(cl) {
    !is.null(utils::getS3method("autoplot", cl, optional = TRUE, envir = asNamespace("ggplot2")))
  }, TRUE))
}

tv_mcp_can_plot <- function(x, plot = NULL) !is.null(plot) || tv_mcp_has_autoplot(x)

# ---- From the table to tools ---------------------------------------------------------

tv_mcp_ellmer_type <- function(def) {
  req <- isTRUE(def$required)
  switch(def$kind,
    column = if (def$multiple) {
      ellmer::type_array(ellmer::type_string(), def$description, required = req)
    } else {
      ellmer::type_string(def$description, required = req)
    },
    enum = ellmer::type_enum(def$values, def$description, required = req),
    number = ellmer::type_number(def$description, required = req),
    integer = ellmer::type_integer(def$description, required = req),
    numbers = ellmer::type_array(ellmer::type_number(), def$description, required = req),
    string = if (isTRUE(def$multiple)) {
      ellmer::type_array(ellmer::type_string(), def$description, required = req)
    } else {
      ellmer::type_string(def$description, required = req)
    }
  )
}

# A function with the tool's arguments, all defaulting to NULL, that runs it
tv_mcp_analysis_fun <- function(spec) {
  first <- if (spec$input == "result") "result_id" else "data_id"
  arg_names <- c(first, names(spec$columns), names(spec$options))
  f <- function() NULL
  formals(f) <- stats::setNames(rep(list(NULL), length(arg_names)), arg_names)
  body(f) <- substitute({
    args <- as.list(environment())
    args <- args[!vapply(args, is.null, TRUE)]
    tv_mcp_run_analysis(tv_mcp_spec_by_name(NAME), args)
  }, list(NAME = spec$name))
  f
}

tv_mcp_analysis_tools <- function() {
  lapply(tv_mcp_analyses(), function(spec) {
    first <- if (spec$input == "result") {
      list(result_id = ellmer::type_string("Id of a stored result, such as \"result1\"."))
    } else {
      list(data_id = ellmer::type_string("Id returned by load_data."))
    }
    defs <- c(spec$columns, spec$options)
    arguments <- c(first, lapply(defs, tv_mcp_ellmer_type))
    ellmer::tool(
      tv_mcp_safely(tv_mcp_analysis_fun(spec)),
      name = spec$name,
      description = paste0(spec$description, " Column arguments take column names from load_data."[spec$input == "data"]),
      arguments = arguments,
      annotations = ellmer::tool_annotations(read_only_hint = TRUE, open_world_hint = FALSE)
    )
  })
}

# nolint end
