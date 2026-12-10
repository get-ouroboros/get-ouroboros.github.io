# Model specs

- `claude:<id>`, for example `claude:claude-opus-5-5`, uses the Claude Agent SDK.
- `agy:<id>`, for example `agy:gemini-4-neon-medium`, uses Antigravity over ACP. `agy models` lists the ids; the effort is part of the id.
- `opencode:<provider>/<model>`, for example `opencode:google-ai-plan/gemini-4-neon-high`, runs the model through OpenCode (`opencode acp`) instead of agy, on the same Antigravity backend. For the Google AI plan's models (`google-ai-plan/`) the effort is part of the id, as with agy; other providers' models run at OpenCode's default effort. It needs `opencode` on PATH (or `$OPENCODE_BIN`) and signed in to the provider. The page's model picker and `/model` list only the Google AI plan's OpenCode models (from `opencode models`); type the full `opencode:` id to use another provider's model. A read-only agent such as the simplifier is sandboxed to Google's APIs, so of OpenCode's models it can run only Google's (providers `google-ai-plan`, `google` for a Gemini API key, and `google-vertex`).
- A bare id goes to Antigravity if it starts with `gemini-`, otherwise to Claude.

## Fallback for Antigravity

When an Antigravity turn fails before producing anything because the model is out of quota (`RESOURCE_EXHAUSTED`, 429) or unavailable, Ouroboros can run it again on the next model of a fallback chain. Set the chain as `agyFallbacks` in `~/.ouroboros/settings.json`; it is empty by default:

```json
{ "agyFallbacks": ["opencode:google-ai-plan"] }
```

Each entry is one of:

- `opencode:<provider>`: the same model and effort through that OpenCode provider (`gemini-4-neon-high` becomes `opencode:google-ai-plan/gemini-4-neon-high`).
- `opencode:<provider>/<model>[-<effort>]`: a specific OpenCode model.
- an agy model id, such as `claude-opus-5-5-high`, which draws on Antigravity's separate Claude and GPT quota.

The page shows a notice for each switch, and the agent stays on the fallback model for the rest of the session; pick a model again to go back. Switching between agy and OpenCode starts a new conversation, because the earlier one can't carry over. When every entry fails, the original error is shown and the agent stays on its model and conversation. Picking a model on the page clears the chain for that agent.

With OpenCode's **Google AI Ultra plan** provider, the fallback uses the plan's monthly allowance for third-party apps, which is separate from Antigravity's limits (see [Google AI plan in other apps](https://aistudio.google.com/docs/google-ai-plan-in-other-apps)). Connect it once with `opencode auth login`. Those requests fall under Google's terms for unpaid services, so prompts and code may be used to improve Google's products; for confidential code, use a paid Gemini API key provider instead. A read-only agent running through OpenCode is sandboxed like agy: it can write only OpenCode's data, state and cache directories and the temp dirs, and reach only Google's APIs.

