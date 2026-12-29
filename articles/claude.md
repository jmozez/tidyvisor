# Using tidyvisor from Claude and other AI assistants (experimental)

**Experimental.**
[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md)
and its tools are new in tidyvisor 0.3.0 and may change in later
versions. The analysis tools for the six other companion packages and
the one-click Claude Desktop extension
([`tv_mcp_bundle()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_bundle.md))
are new in tidyvisor 0.4.0.

[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md)
lets an AI assistant such as Claude Desktop, Claude Code, VS Code, Grok
Build, Gemini CLI or Posit Assistant use tidyvisor on your own computer,
on Windows, macOS or Linux. It runs a local [Model Context
Protocol](https://modelcontextprotocol.io) (MCP) server: the assistant
starts it, calls its tools, and reads what they return. R does all the
statistics, with the same functions you call yourself; the assistant
chooses the tool and explains the answer.

## What it can do

| Tool | What it does |
|----|----|
| `list_advisors` | The advisors, whether each package is installed, and the questions each answers |
| `load_data` | Reads a CSV, TSV or Excel file from your data folder and returns its columns, types and missing values |
| `advise` | Recommends the analysis, with the reasons and the R code |
| `interpret` | Explains a result in plain sentences |
| `power_analysis` | Sample size with [`tv_power()`](https://tidyvisor.in4metrix.dev/reference/power-advisor.md); needs no data |
| `diversity` | Hill numbers with [`tidydiversity::div_hill()`](https://tidydiversity.in4metrix.dev/reference/div_hill.html) |
| `ordination` | PCA, CA, DCA, PCoA or NMDS with [`tidydiversity::ord_fit()`](https://tidydiversity.in4metrix.dev/reference/ord_fit.html), with a distance such as Bray-Curtis for PCoA and NMDS |
| `epidemic_growth` | Growth rate and doubling time with [`tidymapr::epi_growth_rate()`](https://tidymapr.in4metrix.dev/reference/epi_growth_rate.html) |
| `plot_result` | Draws a result, saves it as a PNG file and shows the picture in the chat; ordinations get site labels and, if you ask, a site variable such as elevation as contours |

The other companion packages add analysis tools, one for each of their
main analyses:

| Package | Tool | What it does |
|----|----|----|
| tidysoilr | `soil_texture` | USDA or FAO texture classes from sand, silt and clay; draws the texture triangle |
|  | `soil_water_retention` | van Genuchten water retention curves and available water |
|  | `soil_carbon_stock` | Soil organic carbon stock of each profile to a fixed depth; draws the stocks |
| tidyepidemio | `epi_association` | Risk ratio or odds ratio with the 2 x 2 counts |
|  | `epi_stratified` | Mantel-Haenszel odds ratio across the strata of a confounder |
|  | `diagnostic_accuracy` | Sensitivity, specificity, predictive values and likelihood ratios |
|  | `survival_curve` | Kaplan-Meier survival by group, with the median and survival at chosen times |
| tidymetr | `meta_analysis` | Effect sizes and a random-effects meta-analysis; draws the forest plot |
|  | `meta_regression` | Meta-regression on study-level moderators |
|  | `meta_subgroup` | Pooled effects within subgroups and the test of whether they differ |
|  | `publication_bias` | Egger’s test and trim-and-fill for a stored meta-analysis |
| tidypopr | `population_growth` | Exponential, logistic and Gompertz growth, compared by AIC |
|  | `population_viability` | Risk of falling below a quasi-extinction threshold |
|  | `hardy_weinberg` | Hardy-Weinberg tests per locus and population |
|  | `genetic_differentiation` | Fst between populations |
| tidybiotek | `dose_response` | Four-parameter dose-response curves with EC50 or IC50 |
|  | `enzyme_kinetics` | Michaelis-Menten Vmax and Km |
|  | `qpcr_efficiency` | Primer efficiency from a standard curve |
|  | `qpcr_expression` | Relative expression by delta-delta Ct |
|  | `microbial_growth` | Growth rate, lag and doubling time of cultures |
| tidyinvadr | `invasion_spread` | Spread rate of an invasion from dated records |
|  | `lag_phase` | Whether an invasion lagged before it expanded |
|  | `establishment` | Establishment against propagule pressure, with n50 |
|  | `dispersal_kernel` | Dispersal kernels, compared by AIC |

Each runs one function of its package, with the columns you name, and
`interpret` and `plot_result` work on its result where the package can
explain or draw it. Every analysis returns the R code that reproduces
it.

## What stays on your computer

Everything a tool returns is sent to the AI provider, so the tools are
built to return summaries:

- The server reads files only from the one folder you give it. Any other
  path is refused, including `..` and links that point outside.
- `load_data` returns the column names, types and counts of missing
  values, never the values.
- Tables are cut to 50 rows, and numbers are rounded.
- The epidemiology tools return estimates and counts per group (a risk
  ratio with its 2 x 2 table, survival by group), never a person’s
  record.
- Plots are saved in a `tidyvisor-output` folder inside your data
  folder.
- No tool runs R code sent by the assistant, and mcptools’ own tools for
  reaching your R sessions are switched off.

## 1. Install the packages

Run this once in R or RStudio. It installs everything the nine tools
need: the server (mcptools, ellmer, jsonlite), the companion packages
that do the analyses (tidydiversity, tidymapr), vegan for ordinations,
ggplot2 and ggrepel for plots, and readxl for Excel files.

``` r

install.packages(
  c("tidyvisor", "mcptools", "ellmer", "jsonlite", "tidydiversity", "tidymapr",
    "vegan", "ggplot2", "ggrepel", "readxl"),
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
)
```

For the tools of the other companion packages, install those you use:

``` r

install.packages(
  c("tidysoilr", "tidyepidemio", "tidymetr", "tidypopr", "tidybiotek", "tidyinvadr"),
  repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
)
```

If a package is missing later, the tool that needs it says which one and
gives the
[`install.packages()`](https://rdrr.io/r/utils/install.packages.html)
line. Install it and ask again; Claude does not need to restart.

## 2. Make a data folder

The assistant can read files from this folder only. This makes one
called `tidyvisor-data` in your home folder and puts four example files
in it: three Papua New Guinea data sets that come with tidydiversity,
and a short series of weekly cases.

- `frogs.csv`: frog counts at 8 sites from 200 m to 3,700 m on Mt
  Wilhelm.
- `ants.csv`: ants recorded at baits on the same gradient, 5 sites from
  200 m to 2,200 m.
- `butterflies.csv`: butterflies counted on 36 days at Wanang, in the
  lowland forest of Madang Province.

``` r

d <- file.path(Sys.getenv(if (.Platform$OS.type == "windows") "USERPROFILE" else "HOME"), "tidyvisor-data")
dir.create(d, showWarnings = FALSE)
write.csv(tidydiversity::png_frogs, file.path(d, "frogs.csv"), row.names = FALSE)
write.csv(tidydiversity::png_ants, file.path(d, "ants.csv"), row.names = FALSE)
write.csv(tidydiversity::wanang_butterflies, file.path(d, "butterflies.csv"), row.names = FALSE)
write.csv(data.frame(
  week = format(seq(as.Date("2024-01-01"), by = "week", length.out = 12)),
  n = c(2, 3, 5, 4, 9, 12, 15, 24, 30, 41, 60, 77)
), file.path(d, "cases.csv"), row.names = FALSE)
```

## 3. Add tidyvisor to your assistant

### Claude Desktop in one click

For Claude Desktop,
[`tv_mcp_bundle()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_bundle.md)
makes an extension file that installs tidyvisor without editing any
settings. Run this once in R (or RStudio) on the computer where Claude
Desktop runs:

``` r

tidyvisor::tv_mcp_bundle()
```

It writes `tidyvisor.mcpb` in the working folder of R
([`getwd()`](https://rdrr.io/r/base/getwd.html) shows where).
Double-click the file, or drag it onto Claude Desktop, then choose
Install. Claude Desktop lists the tools and asks for the data folder:
choose the `tidyvisor-data` folder you made above. To change the folder
later, open Settings, then Extensions, then tidyvisor.

The extension holds only the settings and a two-line script that starts
the server with the R you ran
[`tv_mcp_bundle()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_bundle.md)
in, so R and the packages must stay installed. After you install a new
version of R, make the file again and install it again. Claude Desktop
may say the extension is not signed: that only means it did not come
from its extension directory.

### Other assistants, or Claude Desktop by hand

Each assistant needs to know how to start the server: the full path to
`Rscript`, and the R code `tidyvisor::tv_mcp_server(dir = "...")` with
your data folder.
[`tv_mcp_config()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_config.md)
writes this for you, for this computer, and says where it goes:

``` r

tv_mcp_config("claude_desktop")   # or "claude_code", "vscode", "grok_build",
                                  # "gemini_cli", "posit_assistant"
```

Run it in the R you want the assistant to use, then follow what it
prints. The sections below show the same thing by hand.

### Windows, macOS and Linux

- **Where `Rscript` is.** In R, `file.path(R.home("bin"), "Rscript")`
  (add `.exe` on Windows). In a terminal on macOS or Linux,
  `which Rscript`; in a Windows command prompt, `where Rscript` if R is
  on your path. Typical places are
  `C:\Program Files\R\R-4.6.2\bin\Rscript.exe` on Windows,
  `/Library/Frameworks/R.framework/Resources/bin/Rscript` on macOS, and
  `/usr/bin/Rscript` or `/usr/local/bin/Rscript` on Linux.
- **Paths in the settings files.** These files are JSON, where a
  backslash must be doubled: write `C:\\Program Files\\R\\...` on
  Windows. In the R code that names your data folder, use forward
  slashes on every system, such as
  `dir = 'C:/Users/you/tidyvisor-data'`.
- **Home folder.** `~` means your home folder on macOS and Linux. On
  Windows, give the full path; in R on Windows `~` is often your
  Documents folder instead.
- **Restart.** Most assistants read their settings when they start, so
  quit and reopen the assistant after a change.

### Claude Desktop

Claude Desktop keeps its settings in `claude_desktop_config.json`.
Settings, then Developer, then Edit Config opens it. If your Settings
have no Developer page, open the file directly:

- **Windows:** `%APPDATA%\Claude\claude_desktop_config.json`. Paste
  `%APPDATA%\Claude` into the address bar of File Explorer, or into the
  Run box (Windows key + R), and open the file in Notepad.
- **macOS:**
  `~/Library/Application Support/Claude/claude_desktop_config.json`.
- **Linux:** use Edit Config, which opens the file wherever it is kept.

``` json
{
  "mcpServers": {
    "tidyvisor": {
      "command": "C:\\Program Files\\R\\R-4.6.2\\bin\\Rscript.exe",
      "args": ["-e", "tidyvisor::tv_mcp_server(dir = 'C:/Users/you/tidyvisor-data')"]
    }
  }
}
```

If the file already holds other settings, keep them, and add
`"mcpServers"` as one more key at the top level, after a comma. If it
already has an `"mcpServers"` section, add only the
`"tidyvisor": { ... }` part inside it. Then quit Claude Desktop fully
(on Windows, right-click its icon by the clock and choose Quit) and open
it again.

If it doesn’t start, the log is `mcp-server-tidyvisor.log`, in
`%APPDATA%\Claude\logs` on Windows or `~/Library/Logs/Claude` on macOS.
The server writes the packages it is missing there when it starts.

### Claude Code

One command adds it for all your projects:

``` sh
claude mcp add --transport stdio --scope user tidyvisor -- Rscript -e "tidyvisor::tv_mcp_server(dir = '~/tidyvisor-data')"
```

On Windows, give the full path to `Rscript.exe` in double quotes, and
the full path of the data folder. `/mcp` inside Claude Code shows
whether it connected.

### VS Code with GitHub Copilot

Add a file `.mcp.json` at the top of your workspace. For every
workspace, run **Chat: Open Customizations**, choose **MCP Servers**,
then **Add Server**, **Command (stdio)**, and give the same command.

``` json
{
  "mcpServers": {
    "tidyvisor": {
      "type": "stdio",
      "command": "/usr/bin/Rscript",
      "args": ["-e", "tidyvisor::tv_mcp_server(dir = '/home/you/tidyvisor-data')"]
    }
  }
}
```

### Grok Build (formerly Cursor)

Cursor’s desktop app is now called Grok Build. It still reads
`~/.cursor/mcp.json` (all projects) or `.cursor/mcp.json` (one project),
with the same `"mcpServers"` entry as Claude Desktop:

``` json
{
  "mcpServers": {
    "tidyvisor": {
      "command": "/usr/bin/Rscript",
      "args": ["-e", "tidyvisor::tv_mcp_server(dir = '/home/you/tidyvisor-data')"]
    }
  }
}
```

### Gemini CLI

Add the same `"mcpServers"` entry as for Grok Build to
`~/.gemini/settings.json` (all projects) or `.gemini/settings.json` (one
project).

### Posit Assistant in Positron

Posit Assistant replaced Positron Assistant in Positron 2026.07. It
reads `~/.posit/assistant/settings.json` (all projects) or
`.posit/assistant/settings.json` (one project). A local server has
`"type": "local"` and the whole command in one list:

``` json
{
  "mcpServers": {
    "tidyvisor": {
      "type": "local",
      "command": ["/usr/bin/Rscript", "-e", "tidyvisor::tv_mcp_server(dir = '/home/you/tidyvisor-data')"]
    }
  }
}
```

### ChatGPT and other web assistants

ChatGPT connects only to remote MCP servers, reached through a web
address (SSE or streaming HTTP). It cannot start tidyvisor on your
computer. A server hosted online would send your data files to that
server, so it is planned only for example data, as a later step.

## A worked example: the PNG frogs

In a new chat, ask:

> Load `frogs.csv` with tidyvisor, ask it how to analyse the frog
> counts, run the ordination it recommends, interpret it and show me the
> plot.

Claude calls `load_data`, then `advise`. The advisor for community data,
which tidydiversity gives tidyvisor, measures the length of the main
gradient with a detrended correspondence analysis: 11.6 SD, far above 4
SD, so species rise and fall along the gradient and a unimodal method
suits the data. It recommends correspondence analysis (CA), or NMDS on
Bray-Curtis dissimilarities. Claude runs `ordination` with
`method = "ca"`, then `interpret`, then `plot_result`, and the plot
appears in the chat.

The same analysis in R, with the plot that `plot_result` draws when you
ask for elevation as contours:

``` r

ord <- tidydiversity::ord_fit(
  tidydiversity::png_frogs,
  site = site, species = species, abundance = abundance, method = "ca"
)
ord
#> CA of 8 sites and 55 species
#> Variation explained: CA1 19.7%, CA2 18.7%, CA3 17.1%
ggplot2::autoplot(ord, site_labels = TRUE, surface = elevation)
```

![Plot of CA2 (18.7%) against CA1
(19.7%).](claude_files/figure-html/frogs-1.png)

The first two axes hold about 20% of the variation each, and the 8 sites
share few species: the two highest sites stand apart with species found
almost nowhere else. The elevation contours show that the first axis
follows elevation. With 8 sites this is a description of the data, not a
test; Claude can run NMDS on Bray-Curtis (`distance = "bray"`) to check
that the groups hold up.

## More questions to try

Each of these was checked against running the R function by hand. The
examples for the six other companions use the data that come with them;
this writes them to your data folder:

``` r

d <- file.path(Sys.getenv(if (.Platform$OS.type == "windows") "USERPROFILE" else "HOME"), "tidyvisor-data")
write.csv(tidysoilr::soil_retention_lab, file.path(d, "retention.csv"), row.names = FALSE)
bcg <- tidymetr::bcg_trials
bcg$n_vacc <- bcg$tpos + bcg$tneg
bcg$n_ctrl <- bcg$cpos + bcg$cneg
write.csv(bcg, file.path(d, "bcg.csv"), row.names = FALSE)
write.csv(tidypopr::grizzly, file.path(d, "grizzly.csv"), row.names = FALSE)
write.csv(tidypopr::reef_fish, file.path(d, "reef_fish.csv"), row.names = FALSE)
write.csv(tidybiotek::qpcr_sim, file.path(d, "qpcr.csv"), row.names = FALSE)
write.csv(tidyinvadr::inv_introductions, file.path(d, "introductions.csv"), row.names = FALSE)
```

- “How much water can each soil sample in `retention.csv` hold for
  plants?” `soil_water_retention` fits a van Genuchten curve to each
  sample (water content in `theta`, head in cm in `h_cm`). The
  fine-textured sample S09 holds the most available water, 0.148 m3/m3
  or 44 mm in 30 cm of soil; the sands hold about 1 mm or less.

- “Does BCG vaccine prevent tuberculosis? Use `bcg.csv`.”
  `meta_analysis` with the risk ratio pools 13 trials: log risk ratio
  -0.71 (a risk ratio of 0.49), with large heterogeneity (I² 92%).
  `meta_regression` on `ablat` explains three quarters of it: trials
  further from the equator found more protection. These match metafor’s
  `rma()`.

- “Is the Yellowstone grizzly population in `grizzly.csv` at risk?”
  `population_growth` prefers exponential growth (r = 0.021 a year,
  doubling in 34 years), and `population_viability` gives a 0.2% chance
  of falling below 20 bears within 50 years, the same as Dennis’s
  formula by hand.

- “Are the reef fish in `reef_fish.csv` in Hardy-Weinberg equilibrium,
  and how different are the reefs?” Five of 48 tests have p \< 0.05, all
  in Milne Bay; Fst over all loci is 0.064.

- “Which genes did heat shock switch on in `qpcr.csv`, with gapA as the
  reference gene?” `qpcr_expression`: ibpA rose 14-fold at 42 °C and
  58-fold at 46 °C.

- “How many individuals must be released for an introduction in
  `introductions.csv` to establish?” `establishment` gives n50 = 17:
  with 17 individuals released, half of introductions establish.

- “How diverse are the frogs at each site in `frogs.csv`? Draw it.” The
  `diversity` tool gives Hill numbers per site: the site at 1,700 m has
  the most species (18), and the two highest sites have 4 and 2.

- “Run an NMDS on Bray-Curtis for the ants in `ants.csv`.” Each species
  at a bait counts once, because worker counts measure activity at the
  bait. With only 5 sites the stress is zero, which says the sites are
  too few for NMDS, not that the fit is excellent. The tool and
  `interpret` pass the warning from R on, so the assistant should say
  so.

- “Which ordination suits the butterflies in `butterflies.csv`, with the
  days as sites?” The gradient is short (1.8 SD), so the advisor
  recommends PCA on Hellinger-transformed counts, or NMDS.

- “How fast are the cases in `cases.csv` growing?” The `epidemic_growth`
  tool gives a growth rate of 0.32 a week, so cases double about every
  2.1 weeks. If the counts in a file rise and then fall, the tool says
  when they peak and which window to fit, because a single rate over a
  rise and a fall comes out near zero.

- “How many trees per forest type do I need to detect a difference of 2
  m in height, with a standard deviation of 4 m?” `power_analysis` needs
  no data: 64 per group, the same as
  [`power.t.test()`](https://rdrr.io/r/stats/power.t.test.html).
