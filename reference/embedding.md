# Using the packages in a fork

The packages are public in GitHub Packages, but its npm registry still needs a GitHub token to install anything, even a public package. Point the `@get-ouroboros` scope at it with an `.npmrc` in your project (keep the token itself out of the file):

```ini
@get-ouroboros:registry=https://npm.pkg.github.com
//npm.pkg.github.com/:_authToken=${GITHUB_TOKEN}
```

or the Bun equivalent in `bunfig.toml`:

```toml
[install.scopes]
"@get-ouroboros" = { url = "https://npm.pkg.github.com", token = "$GITHUB_TOKEN" }
```

Any GitHub account's token works as long as it has the `read:packages` scope. Locally, `GITHUB_TOKEN=$(gh auth token) bun install` works once `gh` has that scope (`gh auth refresh -s read:packages`). In GitHub Actions, the workflow's own token can read them: give the job `packages: read` permission and pass the token to the install step, which Actions does not do by itself:

```yaml
- run: bun install
  env:
    GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

Then `bun add @get-ouroboros/ouroboros-server @get-ouroboros/ouroboros-web` (plus `@get-ouroboros/ouroboros-acp` for `agy:` models) and start a server:

```ts
import { createBackend, newSessionId, parseModelSpec, Session, SessionManager, startServer } from "@get-ouroboros/ouroboros-server";
import { webDir } from "@get-ouroboros/ouroboros-web";
import { ACP_BACKENDS } from "@get-ouroboros/ouroboros-acp";

const root = process.cwd();
// The builder's cwd is the session's directory: the root, or a folder inside it opened from the page.
const sessions = new SessionManager(
	(_id, peers, cwd = root) =>
		new Session({
			// Side chats (/btw) and the simplifier run read-only.
			create: (kind, { side, ...opts }) => createBackend(kind, { ...opts, cwd, readOnly: side || opts.role !== "builder" }, ACP_BACKENDS),
			parseSpec: parseModelSpec,
			cwd,
			builder: { spec: "claude:opus" },
			simplifier: { spec: "agy:gemini-4-neon-medium" },
			rounds: 3,
			peers,
		}),
	newSessionId,
	root, // without it, sessions can't be opened in other folders
);
sessions.add(newSessionId());
const server = startServer({ sessions, port: 4390, webDir });
console.log(server.url);
```

To serve several users from one server, pass `authenticate: (req) => userId | undefined` (it may be async). It replaces the `token` check on `/ws`, `/read-image` and `/event-image` (the Host and Origin checks stay); `undefined` or a throw answers 401. The user id it returns, the principal, is kept per connection and passed to `onConnect` and `onMessage` (`ctx.principal`). Sessions then belong to a user: `sessions.create(path, principal)` (or `add`'s fifth argument) sets the owner, a fork keeps its source's owner, the builder gets the owner as its fifth argument (to give each user their own stores or default folder), and `list`, `all`, `get`, `close` and `folders` take the principal and see only that user's sessions (`get` falls back to the user's own first session, never another's). A user sees, opens, closes and fetches images from only their own sessions; peer notes and `wait_for_sessions` never cross users; and each user gets their own terminal per directory. When a user with no session connects, the server calls `onFirstSession(principal)` so you can open one for them, and creates a default one if they still have none. The sessions list goes to each user's own clients, as do settings and feedback when you pass `settingsFor: (principal) => SettingsStore` and `feedbackFor: (principal) => FeedbackStore`, so one user's choices (Loop on/off, ntfy) don't change everyone's; phone notifications use the session owner's settings. `server.publish(msg, principal)` sends to one user's clients, and `server.publish(msg)` still reaches everyone. Without `authenticate`, every client sees everything, as before. With `authenticate`, the served page carries `<meta name="ouroboros-auth" content="server">` and connects without a `?token=`, so a gateway in front of it needs no placeholder token in the URL. `sessions.closeOwner(principal)` closes every session of a user without opening a replacement (`close` opens an empty one when it closes an owner's last session); their next connection gets one through `onFirstSession`. It also closes that user's open connections, so to disable a user, first make `authenticate` refuse them, then call `closeOwner`: their pages are disconnected, and connections that start after the refusal are refused (one already past `authenticate` when `closeOwner` runs may still open, so re-check yourself if that matters). A user `authenticate` still accepts just reconnects and gets a fresh session.

To serve the page through a TLS-terminating reverse proxy on the same machine (such as `tailscale serve`), pass `remote: { hostname }`: the server then also accepts `Host: <hostname>:<port>` with an `https://` origin, and `server.remoteUrl` is the page's URL through the proxy. To let the composer's `/rc` (`/remote-control`) start the proxy, pass `onEnableRemote: async () => url`, which resolves to the page's URL through it (call `server.enableRemote(hostname)` and `server.setRemoteLive(true)` once it serves); to let `/rc off` stop it, pass `onDisableRemote: async () => {}`, which stops the proxy and calls `server.setRemoteLive(false)`. The page shows the error when either rejects, and "Remote control is not available." without them.

To serve the page on your tailnet with Tailscale instead, as ouroboros does, pass a `RemoteControl` to `startServer`. The composer's `/rc` then runs a foreground `tailscale serve` for the server's port, and `/rc off` stops it. It never changes the saved serve config:

```ts
import { RemoteControl } from "@get-ouroboros/ouroboros-server";

const remote = new RemoteControl();
const server = startServer({ sessions, port: 4390, webDir, remoteControl: remote });
// Optional: hear about it in your own UI. An unexpected `live: false` means `tailscale serve` exited on its own.
remote.subscribe((e) => e.type === "live" && console.log(e.live ? `Remote: ${server.remoteUrl}` : e.unexpected ? "tailscale serve exited" : "Remote off"));
// The proxy is a child process: stop it on every way out. An unhandled SIGINT or SIGTERM exits without "exit".
process.on("exit", () => remote.kill());
for (const signal of ["SIGINT", "SIGTERM"] as const) process.on(signal, () => void remote.stop().finally(() => process.exit(0)));
```

Turning it on finds the `tailscale` CLI (on `PATH`, else inside the macOS app) and checks that the machine is signed in, MagicDNS is on and the tailnet issues HTTPS certificates. It rejects with a `TailscaleError` that says what to fix, which the page shows. Concurrent requests share one attempt, and turning it off waits for an attempt in flight. To turn it on from your own code, call `remote.enable(server.port)`. To fail fast at startup, as `ouroboros rc` does, call `findTailnet()` first and pass its result: `remote.enable(server.port, tailnet)`. `server.stop()` leaves the proxy running. To shut down or restart, `await remote.stop()`: it stops the proxy, including one still starting, and waits (up to `stopTimeoutMs`, default 5 s) for it to exit, and later `enable()` calls reject. `kill()` stops it without waiting, for an `exit` handler. With `remoteControl`, the server ignores `onEnableRemote` and `onDisableRemote`.

To show the Phone URL as a QR code in the terminal, as ouroboros does, print `qrCode(server.remoteUrl)`. It returns the code as half-block text, pinned to white on black so the terminal theme can't invert it (plain with `NO_COLOR`, `FORCE_COLOR=0` or `TERM=dumb`), or `undefined` when stdout is not a terminal or the code would not fit its width. Pass a stream as the second argument to size it for another one.

To offer the composer's `/restart`, pass `onRestart: async () => { /* get ready, e.g. rebuild the web UI */ return () => restartMyProcess(); }` to `startServer`. The server sends the page `{ type: "restartable", boot, available, version }` on connect, so the page offers `/restart` while `available` is true (and reloads on the next connect when `boot` changed, even without `version`). `available` is the result of your optional `canRestart()` (default: always) and false while an `updater` installs an update. It is sent again whenever it changes with the updater's status, and `version` is the updater's `downloaded` version, which the page names in its "Restarting into…" note. For example, a binary that only restarts into a downloaded update passes `canRestart: () => !!updater.get().downloaded`. `onRestart` still makes the final call. A restart request calls `onRestart`, replies `{ type: "restarted" }`, and about 100 ms later calls the function it resolved to, which should restart the process on the same host, port and `token` so open pages reconnect. If `onRestart` rejects, the page shows the error instead. The server runs one restart at a time (another request is refused until `onRestart` rejects or the process goes), and `server.stop()` cancels a pending one. With an `updater`, a restart is also refused while an update is being installed (including one that began while `onRestart` ran), since restarting would relaunch the old executable mid-install, and the page's update install is refused once a restart is under way. Without it the page does not offer `/restart`.

`createBackend` builds Claude backends itself; other kinds come from the registry passed as its third argument (`ACP_BACKENDS` registers `agy`). A Claude-only app can leave out `@get-ouroboros/ouroboros-acp` and pass `kinds: ["claude"]` to `Session`. The agy backend runs `agy acp`, so the `agy` CLI (1.5.5 or newer) must be installed where the app runs; nothing needs embedding in a single-file executable.

The terminal panel ([Terminal](../guide/terminal.md)) is opt-in and lives in its own package, `@get-ouroboros/ouroboros-terminal`; a server without it has no shells and the page shows no Terminal button and no Run/Paste buttons on code blocks. To offer it, `bun add @get-ouroboros/ouroboros-terminal` and add it on both sides. On the server, pass its extension to `startServer`:

```ts
import { terminalExtension } from "@get-ouroboros/ouroboros-terminal/server";

startServer({ sessions, webDir, extensions: [terminalExtension()] });
```

In the page, import its web entry from your entry file, before or after `main.ts` (see the custom UI paragraph below):

```ts
import "@get-ouroboros/ouroboros-terminal/web";
import "@get-ouroboros/ouroboros-web/src/main.ts";
```

The web half stays dormant until the server sends `{ type: "termAvailable" }`, which the extension does on every connect, so the same page also works against a server without it. `terminalExtension({ shell })` runs `shell` (an argv) instead of the login shell (`$SHELL -l`). The messages the panel and server exchange are typed in `@get-ouroboros/ouroboros-terminal/protocol`.

To reuse the terminal view without the panel, for terminals that aren't the server's shell (say a widget in the transcript attached to a PTY in a Linux VM in a Web Worker), import `@get-ouroboros/ouroboros-terminal/web/view`. It has no side effects: it doesn't register the panel or touch `extend.ts`, and imports nothing from `@get-ouroboros/ouroboros-web`. Load it lazily to keep xterm out of the main bundle:

```ts
const { createTerminalView } = await import("@get-ouroboros/ouroboros-terminal/web/view");

const view = createTerminalView(container, {
  onData: (d) => pty.write(new TextEncoder().encode(d)),
  onResize: ({ cols, rows }) => pty.resize(cols, rows),
});
pty.onOutput((bytes) => view.write(bytes));
// when the widget unmounts:
view.dispose();
```

`createTerminalView(container, options?)` fills `container` (give it a size; several views can share a page) with an xterm in the ouroboros theme, following light and dark live, in the page's `--mono` font, refitted when the container resizes. `onData` gets typed input, pastes and xterm's replies to queries; the other options are `onBinary`, `onResize({ cols, rows })`, `passKey(ev)` (return true for keys left to the page's own shortcuts, as the panel does for `` Ctrl+` `` and `Cmd+J`), `fontSize` (13), `scrollback` (5000), `cursorBlink` (true), `readOnly` (false) and `shouldFit()` (gates the automatic fit). The view has `write(data, callback?)` (a string or bytes), `resize()` (fit now), `focus()`, `clear()` (what `Cmd+K` does: the screen and scrollback go, the prompt line stays), `dispose()` (idempotent), `cols`, `rows`, `element` and `terminal`, the xterm instance for anything not wrapped. `terminalTheme()` returns the panel's `{ fontFamily, theme }` from the page's CSS tokens. xterm puts a `.xterm` element in the container, and the sidebar leaves its shortcuts (such as `Ctrl+N`) to a focused element inside it. Predictive local echo and the replay gating stay in the panel: they exist for the round trip to the server shell and its replay on attach. The view works with `script-src 'self'` (no `eval`, and no `'wasm-unsafe-eval'` for the view itself); xterm inserts `<style>` elements, so `style-src` needs `'unsafe-inline'`, which the default page policy has. It loads nothing cross-origin and needs no `SharedArrayBuffer`, so it also works on a page that `pageHeaders` makes cross-origin isolated (see below).

`extensions` takes any `ServerExtension`, a function `(host) => handlers` that `startServer` calls once. `host` has `sessions` and `publish(topic, msg)`, which sends to the clients subscribed to that topic (extension topics never collide with the server's own). All the handlers are optional. `onMessage(m, client)` gets each client message the server doesn't know, before your `onMessage`, and returns true when it handled it. It's called synchronously, so one client's messages arrive in order, and a throw becomes the client's `rejected` reply. The other handlers are `onConnect(client)`, `onDisconnect(client)`, `onSessionRemoved({ id, owner, cwd })` and `stop()` (from `server.stop()`). `client` is the same object for a socket's whole life. It has `sessionId`, `session` and `owner` (all following the session the client shows now), `principal`, `send`, `reply` (adds the request `id`), `subscribe`, `unsubscribe`, `isSubscribed` and `publish` (to the topic's other subscribers).

An extension can also serve HTTP routes on the page's origin. Give its handlers a `name` (one path segment: letters, digits and `-`) and an `onRequest(req, url, client)`, and requests to `/ext/<name>` and `/ext/<name>/…` reach it, whatever their method. They pass the same Host check and identification as `/read-image` first: without `authenticate` the URL needs the page's `?token=`, otherwise a 401 comes back and the handler isn't called, and `client.principal` is what `authenticate` returned. A request whose `Origin` header names another origin (a cross-site form post, say) gets a 403, so cookie-based `authenticate` stays safe for routes that change state. The handler returns a `Response`, or `undefined` for a 404; a throw answers 500 with a generic body. The server adds no headers to it, so set your own (a `Content-Type`, `X-Content-Type-Options: nosniff`, and a `Content-Security-Policy` for anything a browser renders). Other paths under `/ext/` are 404.

A client that builds URLs by appending a path to a fixed base string can't add `?token=`, so without `authenticate` the token can also be the first path segment: `/t/<token>/ext/<name>` and `/t/<token>/ext/<name>/…` reach the same handler, with the same Host and Origin checks and the same 404 for an unknown name. The token is percent-decoded before it is compared; a wrong one gets 401, and a malformed one counts as no token (so `?token=` still works, and without it the request gets 401). With `authenticate` the path token is ignored, as `?token=` is, and `authenticate` decides. The handler's `url` has the `/t/<token>` prefix removed (its `pathname` is `/ext/<name>/…`, the query is unchanged), so it sees one path shape; `req.url` still has the prefix. Any other path under `/t/<token>/` is 404. A token in a path ends up in server and proxy logs, as one in the query does. `startServer` throws when an extension with `onRequest` has no name, an invalid one, or the same name as another.

The page and the web UI's other files are served with a `Content-Security-Policy` that allows only same-origin scripts, styles, images and connections (plus inline styles, `data:` and `blob:` images, and the server's WebSocket origins). To change it, pass `contentSecurityPolicy: (directives) => directives`. It gets the default policy as directive name → sources (a fresh object per response) and returns the policy to send. For example, a page that compiles WebAssembly passes `(d) => ({ ...d, "script-src": [...d["script-src"]!, "'wasm-unsafe-eval'"] })`. A directive with no sources is sent as a bare name. A name or source with whitespace, `;` or `,` fails the response with a 500 (`formatCsp` checks them). It doesn't apply to `/read-image`, `/event-image` or extension routes.

To change the other headers of those responses, pass `pageHeaders: (headers, file) => headers`. It gets the defaults (a fresh object per response: the `Content-Security-Policy` after `contentSecurityPolicy`, `Cache-Control`, `X-Content-Type-Options` and, where the server sets one, `Content-Type`) and the web file's name (`index.html`, `assets/x.js`, `sw.js`), and returns the headers to send. For example, `(h) => ({ ...h, "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp" })` makes the page cross-origin isolated, which `SharedArrayBuffer` needs. Leave a header out of the result to remove it. A throw, or a header name or value that isn't valid, fails the response with a 500. Like the policy, it doesn't apply to `/read-image`, `/event-image`, extension routes or 404s.

To turn on the agents' feedback tool, pass `onFeedback: (report) => void feedback.add({ ...report, sessionId, cwd })` in the non-side branch of `create` (with `const feedback = new FeedbackStore()`), plus `listFeedback: () => feedback.list()` to give agents a `list_feedback` tool that shows what is already filed (newest first, without session or folder fields) so they skip repeats, and `feedback` to `startServer` so the page lists the entries. A fork's `configure` sees the tools in `mcpServers` and `allowedTools`, and the hook that tells which subagent filed an entry in `hooks.PreToolUse`; merge into them rather than replace them. A subagent's entry takes its model from the `agents` that `configure` returns when the subagent's own replies have not reported one yet. The default system prompt has `FEEDBACK_NOTE` appended (followed by `FEEDBACK_LIST_NOTE` when `listFeedback` is given), which tells the agent about the tools; a `configure` that replaces `systemPrompt` drops it (the agent keeps the tool, but nothing in its prompt mentions it), so append `FEEDBACK_NOTE` (and `FEEDBACK_LIST_NOTE`; both exported next to `FEEDBACK_TOOL` and `FEEDBACK_SERVER`) to your own prompt.

To give the builder a `wait_for_sessions` tool, pass `waitForPeers: (ids, timeoutMs, signal, onPending) => sessions.waitForPeers(id, ids, timeoutMs, signal, onPending)` in the builder's branch of `create` (the tool is Claude-only and never offered to the simplifier or a side chat). It resolves with a `PeerWaitResult` (`ended`: `"idle"`, `"timeout"` or `"aborted"`, plus the peers that finished, are still busy, or are waiting behind this session) once the sessions it names (`ids`: ids of other sessions in overlapping directories, as the peer note lists them; an unknown id rejects) are idle, at most `timeoutMs` (the agent picks 1 to 60 minutes, default 10), or when `signal` aborts (stopping or ending the turn aborts it). While it waits, `onPending` gets the labels of the busy sessions it is waiting on, when the wait starts and whenever that list changes; the Claude backend shows them as the tool call's summary. Waits are served in the order they began: a session that started waiting later, and whose waits lead back to this one, is not waited for (it waits for this one), so sessions waiting on each other take turns rather than deadlock. The default system prompt has `WAIT_NOTE` appended; a `configure` that replaces `systemPrompt` drops it, so append `WAIT_NOTE` (exported next to `WAIT_TOOL` and `WAIT_SERVER`) to your own. A `PreToolUse` hook approves `WAIT_TOOL` for the session's own agent and denies it to subagents, whose wait would mark the whole session as waiting while its other agents keep working.

To give the builder a `send_message` tool for messaging other sessions, pass `sendToPeer: (to, text) => sessions.sendMessage(id, to, text, approve)` in the builder's branch of `create` (Claude-only, like `wait_for_sessions`, and on the same `sessions` MCP server). `approve(peer, text)` must resolve to whether the user allows the message; ouroboros passes a call to `o.askPermission` with the tool "Send message", the target and first line as the summary, and the whole message as the detail. That shows a permission prompt in the sender's pane even with YOLO on, and stopping the turn denies it. The target can be any other live session of the same user; an unknown id, the sender's own or another user's rejects without asking. Once approved, `Session.receivePeerMessage(from, text)` delivers it to the target's primary agent: an idle agent starts a turn with it (a `user` event with `source: "peer"` and `from: { id, label }`), and a busy one gets it as a steer carrying `from`. The agent's prompt wraps the text in a note that names the sending session and says it is not from the user. The tool result tells the sender whether the message was declined, started a turn, or arrived mid-turn or queued. The default system prompt has `MESSAGE_NOTE` appended; a `configure` that replaces `systemPrompt` drops it, so append `MESSAGE_NOTE` (exported next to `MESSAGE_TOOL`) to your own. A `PreToolUse` hook approves `MESSAGE_TOOL` for the session's own agent (the user's approval is asked inside the tool) and denies it to subagents.

Agents can suggest starting a new session: `Session` asks for every backend it makes (builder, simplifier and side chats) with `suggestSessions: true`, which gives a Claude agent a `suggest_new_session` tool (`mcp__chat__suggest_new_session`; a `PreToolUse` hook approves it for the main agent and denies it to subagents) and appends the role's note from `SUGGEST_NOTES` (`builder`, `simplifier` or `side`) to its system prompt. Each call comes back in the turn's stream as the agent event `{ type: "suggestion", prompt, title? }`, saved with the transcript, which the web UI shows as a card with a **Chat in a new session** button. A `create` that spreads its options into `createBackend`, as above, passes it through; a `configure` that replaces `systemPrompt` drops the note, so append the matching `SUGGEST_NOTES` entry to your own.

A read-only Claude backend (`readOnly`, or a side chat) gets Read, Grep, Glob and Bash, with a `PreToolUse` hook that lets Bash run only read-only `git` and `gh` commands; the simplifier also gets the Agent tool, limited by another hook to its read-only `reviewer` subagent, and a system prompt note telling it to use them. An app whose `configure` brings its own agents, tools and hooks can leave these out instead of filtering them from the options: `reviewers: false` drops the `reviewer` agent, the Agent tool, its hook and the note, and `readOnlyBash: false` drops Bash and its hook. Both only take tools away, so the backend stays read-only should `configure` not replace them. A read-only backend has no `setImplementer` (it gets no implementer subagents), so a Session whose primary backend is read-only offers no Implementers picker or `/implementer` command.

On current Claude models, prose the agent writes before a tool call in the same response comes back as a thinking block holding a one-line summary (narration). By default the Claude backend holds each of the main agent's thinking blocks until it ends, then emits it whole as a `narration` event or a `thinking` event, so an app that hides thinking can still show narration. The web UI shows narration as faint text where the agent's text goes. Pass `narration: "live"` in the Claude backend's options to stream thinking as it arrives instead. Top-level narration then comes as `thinking` events, while a subagent's narration, which arrives whole, is still a `narration` event.

That prose often comes as ordinary text blocks instead, which stream as `text` events before anything says a tool call follows. Pass `preToolText: "narration"` in the Claude backend's options to tell them apart: the main agent's text in each response is held until the response ends or calls a tool. If it calls a tool, the held text is emitted as one `narration` event, before that tool's event, and is not part of the turn's `text`. Otherwise it is emitted as a `text` event, as is text after the result of a tool the API runs itself (web search, for example), which can be the answer. Final text is then not streamed delta by delta but a response at a time. It complements `narration`, which governs thinking blocks, and does not affect a subagent's text.

An app can send a message to an agent on the user's behalf without showing it in the transcript: pass `{ hidden: true }` as `Session.chat`'s fourth argument or `Session.after`'s fifth, or `hidden: true` on the `chat` and `after` client messages. Use it for instructions meant only for the model. The `user` event is still emitted and saved with the history, so rewind and edit points stay consistent. It carries `hidden: true`, though, so the web UI renders no bubble for it and doesn't use it as the session's title. A hidden `/after` that waits for a running turn is queued like any other.

An app that ships as a compiled executable on GitHub releases can update itself with the same code ouroboros uses. Create an `Updater` and pass it to `startServer`:

```ts
const updater = new Updater({ repo: "owner/app", asset: "app", mode: isCompiled ? "binary" : "source", current: VERSION, restart });
const server = startServer({ sessions, port: 4390, webDir, updater });
updater.start(); // automatic checks (a first one shortly after start, then every 6 hours); skip it to check only on request
```

`repo` is the GitHub repository (`owner/name`) whose latest release is checked. `asset` is the release asset prefix and the executable's name: the release must carry `<asset>-v<version>-<platform>-<arch>.tar.gz` (for example `app-v1.2.0-darwin-arm64.tar.gz`) with a SHA-256 digest (GitHub adds one to uploaded assets), and the archive must contain an `<asset>` executable that prints its version for `--version`. The download is verified against the digest, run with `--version` and then renamed over the running executable (`target`, default `process.execPath`); `restart(version)` then relaunches the app, after the `restarting` status has had `restartDelayMs` (default 100) to reach the open pages. `updater.installing` is true from the moment an install starts (including while it waits for a check already running) until it fails or the app restarts: check it before restarting on your own. With `autoDownload: true` (binary mode only), a check that finds an installable update downloads, verifies and installs it right away in the background, without restarting: `check()` resolves once the check is done, the download's progress shows as `installing`, and on success the status's `available` is cleared and `downloaded` names the version that runs from the next restart (a failure is the status's `error`, with `available` kept so a later check or `install()` can retry). Later checks compare releases with `downloaded` rather than the running version, so only a newer release is downloaded again. The app then restarts on its own terms, for example from its `onRestart`, which can check `updater.get().downloaded`; passing `canRestart: () => !!updater.get().downloaded` to `startServer` makes the page offer `/restart` only once an update is downloaded (see above), and the Settings section shows a line under the progress bar once it is. `mode: "source"` (a checkout) only reports new upstream commits in `root` (default: the directory of the running script), with `sourceHint` as the advice. `product` sets the `User-Agent` name (default `asset`). With `updater` the server handles `{ type: "checkUpdate" }` and `{ type: "installUpdate" }`, sends `{ type: "update", status }` to each page on connect and broadcasts every status change. Setting `<ASSET>_NO_UPDATE_CHECK` (for `asset: "app"`, `APP_NO_UPDATE_CHECK`) to anything but `0` disables `updater.start()`; call `updater.stop()` when the user turns automatic checks off (`start()` resumes them), and `updater.dispose()` on shutdown or before restarting: it stops the timers for good, a check still in flight neither publishes its result nor starts a download, and a download in progress is cancelled, leaving the executable as it was.

The same updater can back an `update` command in the app's own CLI, like `ouroboros update`. Build it with a `restart` that does nothing (the command exits instead of relaunching) and run it without starting the server:

```ts
import { runUpdateCommand, Updater } from "@get-ouroboros/ouroboros-server";

if (process.argv[2] === "update") {
  const updater = new Updater({ repo: "owner/app", asset: "app", mode: isCompiled ? "binary" : "source", current: VERSION, restart: async () => {} });
  process.exit(await runUpdateCommand(updater, { name: "app", check: process.argv.includes("--check") }));
}
```

`runUpdateCommand` checks now (ignoring `<ASSET>_NO_UPDATE_CHECK`) and, for a binary with an installable update, downloads and installs it, showing the download progress as one rewritten line on a terminal, then prints that the running app needs a restart. `check: true` only reports what is available. A source checkout only reports new upstream commits with `sourceHint`. It resolves to the exit code: 0 when up to date, updated or reported, 1 when the check or install failed or the update can't be installed automatically (the reason is printed). `name` is used in its messages. Output goes to `console.log` and `console.error` unless you pass `out: { info?, error?, progress? }`. `progress(line)` replaces the progress line and must end it itself before the next message; on a terminal (`isTTY`, default `process.stdout.isTTY`) without one, the line is drawn on stdout, unless `info` is custom, in which case `info` gets a single "Downloading…" line as it does off a terminal.

See `src/index.ts` for the full setup (saved sessions, settings, feedback, the wake lock and titles). Without `webDir` the server still runs its WebSocket API, but `/` answers that the web UI is not built.

To build a custom UI, depend on `@get-ouroboros/ouroboros-web` and `vite`, and import the modules you want from `@get-ouroboros/ouroboros-web/src/*` (for example `@get-ouroboros/ouroboros-web/src/main.ts`). Copy `@get-ouroboros/ouroboros-web/index.html` as a starting point: the modules look up the elements with the ids `top`, `modes`, `flash`, `conn`, `cwd`, `sessions` and `panes`. Each UI module wires itself to the page when first imported, so import it once per page. Build with Vite and pass the output directory as `webDir`. The types the page and server exchange are in `@get-ouroboros/ouroboros-protocol`. A plugin package such as the terminal registers itself through `@get-ouroboros/ouroboros-web/src/extend.ts` (`onServerMessage`, `onState`, `onConnection`, `setCommandRunner` for the code blocks' Run/Paste buttons, `leaveSettings`), so import it from the same entry file. The generic page in `@get-ouroboros/ouroboros-web/dist` has no plugins.

`extend.ts` also lets a custom UI take over parts of a pane:

- `setToolRenderer(name, render)` replaces the rows of a tool's calls with your own element. It is called for each of the main agent's calls of that tool, live and on replay, and again whenever the call's input, output or status changes, with `{ role, id, name, input, output, status, replay }`; `status` is `started`, `completed`, `failed`, or `stopped` when the turn ended without a result. Subagents' calls keep the default row, and the subagent, hand-back and question tools can't be taken over. Don't animate, scroll or take focus when `replay` is true. The element it returns sits in the turn as a direct child, outside the grouped and summarized tool rows. Returning another element on a later call replaces it in place, and returning nothing (`undefined`, `null` or `false`) leaves no row, while any other non-element (such as a Promise) counts as a failed render (an element first returned on a later call goes at the end of the turn). A renderer that throws on a call's first event gets the default row; one that throws later keeps the element it returned before. Setting or removing a renderer affects calls that appear afterwards.
- `setPaneBanner(role, element | undefined)` keeps an element at the top of a pane's transcript across session switches and replays. While the transcript holds only the banner, the pane stays at the top instead of following the bottom.
- An element inside a pane marked with a `data-drop-target` attribute is its own drop area: the pane's file drop zone neither highlights nor attaches files dragged over or dropped on it, so the element's own handlers (which should call `preventDefault`, and may stop propagation) decide.

