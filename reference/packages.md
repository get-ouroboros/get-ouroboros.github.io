# Packages

The code is split into seven Bun workspace packages, published as public packages to GitHub Packages (installing them needs a GitHub token; see [Using the packages in a fork](./embedding)). They ship TypeScript source and run on Bun with no compile step. Each has a small set of entry points and no deep imports: a module that isn't one of its `exports` is internal.

| Package | Directory | Contents |
| --- | --- | --- |
| `@get-ouroboros/ouroboros-protocol` | `packages/protocol` | Types, session events and pure helpers shared by the server and the page, including the messages each side sends (`ClientMessage`, `ServerMessage`). No Bun, node or DOM imports. |
| `@get-ouroboros/ouroboros-core` | `packages/core` | The domain, with no HTTP: sessions (`Session`, `SessionManager`), the builder/simplifier loop, the Claude backend and the backend registry (`createBackend`), the agents' tools, persistence and the settings, feedback and image stores. Needs Bun 1.4 or later. `./compiled` has the compiled binary's assets on their own. |
| `@get-ouroboros/ouroboros-server` | `packages/server` | The HTTP/WebSocket server (`startServer`) and the transport-agnostic application layer under it (`createApp`), plus host utilities: updates (`Updater`, `runUpdateCommand`), remote control over Tailscale, the wake lock and `qrCode`. Needs Bun 1.4 or later. `./compile-entry` is for build scripts. |
| `@get-ouroboros/ouroboros-acp` | `packages/acp` | The backend for Google Antigravity (`agy:` models) over the Agent Client Protocol: `ACP_BACKENDS` to pass to `createBackend`, and `AcpBackend`, whose `instructions` and `mcpServers` options give agy an app's own system prompt and MCP tools. Needs the `agy` CLI 1.5.5 or later on `PATH`. Optional for Claude-only apps. |
| `@get-ouroboros/ouroboros-client` | `packages/client` | The browser client without a UI: the connection, the message bus, the shared state, storage preferences and the page's pure logic. Never touches the DOM. |
| `@get-ouroboros/ouroboros-web` | `packages/web` | The browser UI on top of the client: `./page` (the page entry), `./extend` (extension points), `./ui` (the UI kit), its Vite config and the built `dist/`. `webDir` is the path of `dist`. |
| `@get-ouroboros/ouroboros-terminal` | `packages/terminal` | The opt-in terminal: `./server` (the extension), `./web` (the panel), `./web/view` (the reusable xterm view) and `./protocol`. |

The root package (`src/`) is the `ouroboros` CLI; it is not published. Each package keeps its tests in its own `test/` directory; `bun run test` runs every test in the repository.

