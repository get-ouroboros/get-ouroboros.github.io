# get-ouroboros.github.io

The documentation site for [Ouroboros](https://github.com/get-ouroboros/ouroboros), published at <https://get-ouroboros.github.io/>. It is a [VitePress](https://vitepress.dev) site and is checked out as the `docs` submodule of the ouroboros repository.

```sh
bun install
bun run dev     # local preview with hot reload
bun run build   # static site in .vitepress/dist
```

Pushing to `main` builds the site and deploys it to GitHub Pages (`.github/workflows/deploy.yml`). After changing the docs here, commit and push in this repository, then commit the updated `docs` submodule pointer in ouroboros.
