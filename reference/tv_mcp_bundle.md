# Make a one-click Claude Desktop extension for the tidyvisor MCP server

**Experimental.** `tv_mcp_bundle()` writes `tidyvisor.mcpb`, an [MCP
Bundle](https://github.com/modelcontextprotocol/mcpb) that installs the
tidyvisor MCP server in Claude Desktop with a double click, so that no
setting has to be edited by hand. Run it once in R on the computer where
Claude Desktop runs, then open the file:

    tidyvisor::tv_mcp_bundle()

Claude Desktop shows the tools, asks for the data folder (the one folder
the assistant may read files from) and starts the server with this
computer's R. R and the packages stay on the computer: the bundle holds
only a two-line script that starts
[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md),
the settings and the icon, so it does not replace installing R,
tidyvisor and the packages its tools need (see
[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md)).
The bundle names the R found on this computer, so make it again after
installing a new version of R.

Other assistants do not open `.mcpb` files;
[`tv_mcp_config()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_config.md)
gives their settings.

## Usage

``` r
tv_mcp_bundle(file = "tidyvisor.mcpb", dir = NULL, rscript = NULL)
```

## Arguments

- file:

  Where to write the bundle. A name ending in `.mcpb`.

- dir:

  The data folder Claude Desktop suggests; it can be changed when the
  extension is installed and later in its settings. Defaults to a folder
  `tidyvisor-data` in the home folder.

- rscript:

  The R that runs the server, as a full path to `Rscript` (used as
  given). Defaults to the `Rscript` of the R running this function.

## Value

The path of the bundle, invisibly.

## See also

[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md),
[`tv_mcp_config()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_config.md)

## Examples

``` r
bundle <- tv_mcp_bundle(file.path(tempdir(), "tidyvisor.mcpb"))
#> ✔ Wrote /tmp/RtmpgH8brs/tidyvisor.mcpb.
#> ℹ Open it to install tidyvisor in Claude Desktop, and choose the data folder
#>   when asked.
#> ℹ The extension runs /opt/R/4.6.2/lib/R/bin/Rscript; make the bundle again
#>   after installing a new version of R.
# Open the file to install it in Claude Desktop
utils::unzip(bundle, list = TRUE)
#>                        Name Length       Date
#> 1             manifest.json  14866 1980-01-01
#> 2 server/tidyvisor-server.R    188 1980-01-01
#> 3                  icon.png  26098 1980-01-01
```
