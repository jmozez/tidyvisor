# Set up the tidyvisor MCP server in an AI assistant

**Experimental.** `tv_mcp_config()` prints what to add to an AI
assistant so that it starts
[`tv_mcp_server()`](https://tidyvisor.in4metrix.dev/reference/tv_mcp_server.md),
with the full path to `Rscript` on this computer and your data folder
filled in, and says where it goes on this operating system (Windows,
macOS or Linux).

|  |  |  |
|----|----|----|
| `client` | Assistant | Where the setting goes |
| `"claude_desktop"` | Claude Desktop | `claude_desktop_config.json` (Settings, Developer, Edit Config) |
| `"claude_code"` | Claude Code | a `claude mcp add` command |
| `"vscode"` | VS Code with GitHub Copilot | `.mcp.json` in the workspace |
| `"grok_build"` | Grok Build (formerly Cursor) | `~/.cursor/mcp.json` |
| `"gemini_cli"` | Gemini CLI | `~/.gemini/settings.json` |
| `"posit_assistant"` | Posit Assistant in Positron | `~/.posit/assistant/settings.json` |

These assistants start a local server themselves. ChatGPT accepts only
remote MCP servers reached through a web address, so it cannot start
tidyvisor on your computer.

## Usage

``` r
tv_mcp_config(client = tv_mcp_clients, dir = NULL, rscript = NULL, os = NULL)
```

## Arguments

- client:

  The assistant (see the table).

- dir:

  The data folder the assistant may read files from. By default
  `tidyvisor-data` in your home folder (`USERPROFILE` on Windows).

- rscript:

  Full path to `Rscript`. By default the one of the R session you run
  this in.

- os:

  The operating system the setting is for: `"windows"`, `"macos"` or
  `"linux"`. By default this computer's.

## Value

A list with `file` (where the setting goes) and `text` (what to add),
printed and returned invisibly.

## Examples

``` r
tv_mcp_config("claude_desktop")
#> Add this to claude_desktop_config.json (in Claude Desktop: Settings, Developer, Edit Config):
#> 
#> {
#>   "mcpServers": {
#>     "tidyvisor": {
#>       "command": "/opt/R/4.6.2/lib/R/bin/Rscript",
#>       "args": ["-e", "tidyvisor::tv_mcp_server(dir = '/home/runner/tidyvisor-data')"]
#>     }
#>   }
#> }
#> 
#> If the file already has settings, keep them and add "mcpServers" next to them; if it already has "mcpServers", add only the "tidyvisor" entry inside it. Then restart the assistant.
tv_mcp_config("vscode", dir = "~/tidyvisor-data")
#> Add this to .mcp.json in the workspace folder:
#> 
#> {
#>   "mcpServers": {
#>     "tidyvisor": {
#>       "type": "stdio",
#>       "command": "/opt/R/4.6.2/lib/R/bin/Rscript",
#>       "args": ["-e", "tidyvisor::tv_mcp_server(dir = '/home/runner/tidyvisor-data')"]
#>     }
#>   }
#> }
#> 
#> If the file already has settings, keep them and add "mcpServers" next to them; if it already has "mcpServers", add only the "tidyvisor" entry inside it. Then restart the assistant.
```
