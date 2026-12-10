# Environment variables

- `OUROBOROS_ACP_CMD`: the command that starts the ACP server, instead of the default `agy acp` (agy's built-in ACP server). It doesn't apply to `opencode:` models.
- `OPENCODE_BIN`: the `opencode` executable for `opencode:` models and the [Antigravity fallback](/guide/models#fallback-for-antigravity), instead of the one on PATH.
- `OUROBOROS_HOME`: the base directory for saved sessions and the settings file (global settings), instead of `~/.ouroboros`. Embedders get the same `<APP>_HOME` convention from `appHome(appName)`.
- `OUROBOROS_SESSIONS_DIR`: where saved sessions for `--resume` go, instead of `<home>/sessions`.
- `OUROBOROS_SETTINGS_FILE`: the global settings file (keep-awake, update-check, ntfy notification and session retention options), instead of `<home>/settings.json`.
- `OUROBOROS_FEEDBACK_FILE`: where agents' harness feedback is appended, instead of `<home>/feedback.jsonl`.
- `OUROBOROS_DEBUG`: set to show backend debug output, including the ACP server's stderr.
- `OUROBOROS_NO_UPDATE_CHECK`: set to anything but `0` to turn off the automatic update checks (see [Updates](/guide/updates)).

