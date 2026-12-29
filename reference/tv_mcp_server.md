# Run tidyvisor as an MCP server for Claude and other AI assistants

**Experimental.** `tv_mcp_server()` starts a local [Model Context
Protocol](https://modelcontextprotocol.io) server, so that an AI
assistant such as Claude Desktop or Claude Code can ask tidyvisor for
advice and run a few analyses on data files in one folder on your
computer. R does the statistics, with the same functions you call
yourself; the assistant only chooses the tool and reads what it returns.

The server is meant to be started by the assistant, not typed at the
console. In Claude Code:

    claude mcp add -s user tidyvisor -- Rscript -e "tidyvisor::tv_mcp_server(dir = '~/tidyvisor-data')"

In Claude Desktop,
[`tv_mcp_bundle()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_bundle.md)
writes a file that installs the server as an extension with a double
click. In VS Code, Grok Build (formerly Cursor), Gemini CLI or Posit
Assistant (or Claude Desktop by hand),
[`tv_mcp_config()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_config.md)
prints the setting to add for this computer and says where it goes.

## Usage

``` r
tv_mcp_server(dir = getwd(), max_rows = 50)
```

## Arguments

- dir:

  The folder the assistant may read data files from. Defaults to the
  working directory, which for Claude Desktop is not a useful place, so
  give it.

- max_rows:

  The largest number of table rows a tool returns.

## Value

`tv_mcp_server()` does not return while the server runs.

## Packages the tools need

The server itself needs mcptools and ellmer. The analysis tools need the
companion packages and a few others, all suggested rather than imported,
so install them once:

    install.packages(
      c("mcptools", "ellmer", "jsonlite", "tidydiversity", "tidymapr",
        "vegan", "ggplot2", "ggrepel", "readxl"),
      repos = c("https://jmozez.r-universe.dev", "https://cloud.r-project.org")
    )

tidydiversity does the diversity and ordination tools and needs vegan
for ordinations and for its advice on community data; tidymapr does
`epidemic_growth`; ggplot2 draws `plot_result` and ggrepel keeps its
labels apart; readxl reads Excel files. The analysis tools of the other
companions need their packages: install those you use from the same
repositories, such as `"tidysoilr"`, `"tidyepidemio"`, `"tidymetr"`,
`"tidypopr"`, `"tidybiotek"` or `"tidyinvadr"`.

When a tool needs a package that is missing, it says which one and gives
the
[`install.packages()`](https://rdrr.io/r/utils/install.packages.html)
line, so the assistant can pass it on; after installing, the tool works
without restarting the assistant. The server also lists missing packages
in the assistant's log when it starts.

## Tools

|  |  |
|----|----|
| Tool | What it does |
| `list_advisors` | The advisors, whether each package is installed, and the questions each answers |
| `load_data` | Reads a CSV or Excel file from the data folder and returns its columns, types and missing values (no rows) |
| `advise` | Recommends the analysis for loaded data, with the code to run |
| `interpret` | Explains a stored result in plain sentences |
| `power_analysis` | Sample size or power with [`tv_power()`](https://tidyvisor.in4metrix.dev/reference/power-advisor.md); needs no data |
| `diversity` | Hill numbers with [`tidydiversity::div_hill()`](https://tidydiversity.in4metrix.dev/reference/div_hill.html) |
| `ordination` | An ordination with [`tidydiversity::ord_fit()`](https://tidydiversity.in4metrix.dev/reference/ord_fit.html) |
| `epidemic_growth` | Growth rate, doubling time and R over the growth phase with [`tidymapr::epi_growth_rate()`](https://tidymapr.in4metrix.dev/reference/epi_growth_rate.html) |
| `plot_result` | Draws a stored result, saves it as a PNG file and returns the picture |

The other companions add one tool for each of their main analyses, all
defined in one table inside tidyvisor, so that adding a function is
adding an entry:

|  |  |
|----|----|
| Package | Tools |
| tidysoilr | `soil_texture`, `soil_water_retention`, `soil_carbon_stock` |
| tidyepidemio | `epi_association`, `epi_stratified`, `diagnostic_accuracy`, `survival_curve` |
| tidymetr | `meta_analysis`, `meta_regression`, `meta_subgroup`, `publication_bias` |
| tidypopr | `population_growth`, `population_viability`, `hardy_weinberg`, `genetic_differentiation` |
| tidybiotek | `dose_response`, `enzyme_kinetics`, `qpcr_efficiency`, `qpcr_expression`, `microbial_growth` |
| tidyinvadr | `invasion_spread`, `lag_phase`, `establishment`, `dispersal_kernel` |

Each runs one function of its package with the columns the assistant
names, after checking that they are columns of the data, and returns the
result with the R code that reproduces it.

## What reaches the assistant

Everything a tool returns is sent to the AI provider, so the tools
return summaries, never the rows of your data:

- Files are read only from `dir`; any other path is refused.

- `load_data` returns the column names, types and counts of missing
  values, not the values.

- The epidemiology tools return estimates and counts per group, never a
  person's record.

- Tables are cut to `max_rows` rows and numbers are rounded.

- Plots are saved in the folder `tidyvisor-output` inside `dir`.

- No tool runs R code sent by the assistant: column names are checked
  against the data and values against their type before the call is
  made, and mcptools' own tools for reaching your R sessions are
  switched off.

## Examples

``` r
if (FALSE) { # \dontrun{
# Started by Claude, not at the console:
tidyvisor::tv_mcp_server(dir = "~/tidyvisor-data")
} # }
```
