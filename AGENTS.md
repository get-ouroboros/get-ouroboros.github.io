# Agent instructions

Use **Bun only** in this repository: `bun install`, `bun add` / `bun remove`, `bun run <script>`, and `bunx` for
one-off tools. Do not use npm, pnpm, yarn, or npx, and do not commit their lockfiles. `bun.lock` is the only lockfile.

This repository is the `docs` submodule of [get-ouroboros/ouroboros](https://github.com/get-ouroboros/ouroboros).
Commit and push docs changes here first, then commit the new submodule pointer in ouroboros.
