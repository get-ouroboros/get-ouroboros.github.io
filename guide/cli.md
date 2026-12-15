# CLI options

Commands:

| Command | Meaning |
| --- | --- |
| `ouroboros [options] [task...]` | Start the server and open the loop, optionally with a first task |
| `ouroboros rc [options] [task...]` | Same, and also serve the page to your tailnet over HTTPS through `tailscale serve`, for a phone; prints the Phone URL and a QR code. Long form: `ouroboros remote-control`. Takes the same options and task, for example `ouroboros rc --yolo "fix the flaky test"`. See [Remote access](./remote-access) |
| `ouroboros resume [--all] [options] [id]` | List saved sessions, newest first, with when each was last used, and pick one to resume: ↑/↓ to select, type to filter by title, directory or id, Enter to resume, Esc to cancel. Each entry is a launch's workspace (all its sessions, shown as `+N`) or an older standalone session. Lists the sessions launched from the current directory (or `--cwd`), or every directory when there are none there; `--all` always lists every directory. Other options apply to the resumed launch, like with `--resume`, for example `ouroboros resume --yolo`. With an id, the same as `--resume <id>`. Without a terminal, prints the list with ids |
| `ouroboros update [--check]` | Update the executable to the latest release: downloads it with progress, verifies it and replaces the running executable, then exits; restart any running ouroboros to use the new version. `--check` only reports whether an update is available. A source checkout only reports new upstream commits. See [Updates](./updates) |

Options:

| Flag | Meaning |
| --- | --- |
| `--builder-model <spec>` | Builder model, default `claude:claude-opus-5-5` |
| `--builder-effort <level>` | `low`, `medium`, `high`, `xhigh` or `max`; default `medium` (Claude only) |
| `--simplifier-model <spec>` | Simplifier model, default `agy:gemini-4-neon-medium` |
| `--simplifier-effort <level>` | Only valid when the simplifier uses a Claude model |
| `--implementer-model <model>` | Model of the Claude builder's `implementer` subagents: `sonnet` (default), `opus`, `haiku`, `fable`, `inherit` (the builder's own model) or a Claude model id such as `claude-sonnet-5-5` (an optional `claude:` prefix is ignored). Ignored when the builder is not a Claude model |
| `--implementer-effort <level>` | Effort of the implementer subagents: `low`, `medium` (default), `high`, `xhigh` or `max` |
| `--rounds <n>` | Review/apply rounds per loop, default 2 |
| `--finish <multi\|pr\|custom>` | What the builder does when a loop finishes: `multi` (default) commits the changes as a series of independent, atomic commits, one concern each; `pr` creates a feature branch if on the default branch, commits the changes as atomic commits (or one commit if they form a single concern), pushes and opens a pull request with `gh` (or, after a follow-up message, pushes to the pull request it already opened instead of opening another); `custom` delivers the changes however the task itself says (for example "open a PR against `develop`" or "don't commit"), and does nothing if it doesn't say |
| `--cwd <dir>` | Launch directory, default the current directory: the first session runs here, and folders inside it can be opened as workspaces |
| `--port <n>` | Port. Without it the server tries 4317 and falls back to a free port if 4317 is taken; with it, the server exits with an error if that port is taken |
| `-r`, `--resume <id>` | Resume a saved workspace (every session of a launch, printed on exit) or a single saved session. For a session (a workspace's first one): both agents' conversations, models, effort, rounds and working directory, plus the implementer settings, finish mode and Loop on/off. A session opened in a workspace resumes under its original launch directory, so the other workspaces stay available. Flags given alongside override the saved settings (`--cwd` makes the given directory the launch directory; the session keeps its saved directory if it is inside it, otherwise the given directory becomes the session's too); a role whose backend kind or cwd changes starts a new conversation |
| `--yolo` | Skip permission prompts in every chat of this launch. The `/yolo` command turns them off or on for a single chat; see the [composer](./composer) |
| `--open` | Open the browser at startup (or press `b` while running) |
| `--all` | With `resume`: list sessions from every directory, not just the current one |
| `--check` | With `update`: only check for an update, don't install it |
| `-v`, `--version` | Print the version and exit |
| `-h`, `--help` | Show help |

