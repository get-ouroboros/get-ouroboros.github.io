#!/bin/sh
# Ouroboros installer: https://get-ouroboros.github.io/
#   curl -fsSL https://get-ouroboros.github.io/install.sh | sh
# Env: OUROBOROS_VERSION (e.g. 0.17.0), OUROBOROS_INSTALL_DIR (default ~/.local/bin)
set -eu

REPO="get-ouroboros/ouroboros"
DOCS="https://get-ouroboros.github.io"

say() { printf '%s\n' "$*"; }
err() { printf 'error: %s\n' "$*" >&2; }
die() { err "$*"; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "$1 is required but was not found"; }

main() {
  case "$(uname -s)" in
    Darwin) os="darwin" ;;
    Linux) os="linux" ;;
    *) unsupported ;;
  esac
  case "$(uname -m)" in
    arm64 | aarch64) arch="arm64" ;;
    x86_64 | amd64) arch="x64" ;;
    *) unsupported ;;
  esac
  if [ "$os" = "darwin" ] && [ "$arch" = "x64" ] && [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = "1" ]; then
    arch="arm64" # shell is running under Rosetta on an Apple Silicon Mac
  fi
  platform="$os-$arch"
  case "$platform" in
    darwin-arm64 | linux-x64) ;;
    *) unsupported ;;
  esac
  # Trust ldd when present: glibc systems may also have musl's loader installed (e.g. the musl package).
  if [ "$os" = "linux" ] && {
    if command -v ldd >/dev/null 2>&1; then
      ldd --version 2>&1 | grep -qi musl
    else
      [ -e /lib/ld-musl-x86_64.so.1 ] && [ ! -e /lib64/ld-linux-x86-64.so.2 ]
    fi
  }; then
    err "The Linux binary needs glibc; this system uses musl (for example Alpine)."
    err "To build from source, see $DOCS/guide/getting-started"
    exit 1
  fi

  need curl
  need tar
  if command -v shasum >/dev/null 2>&1; then
    sha256() { shasum -a 256 "$1"; }
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256() { sha256sum "$1"; }
  else
    die "shasum or sha256sum is required but was not found"
  fi

  if [ -n "${OUROBOROS_VERSION:-}" ]; then
    tag="v${OUROBOROS_VERSION#v}"
  else
    say "Looking up the latest release..."
    url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest")" ||
      die "could not resolve the latest release"
    case "$url" in
      */tag/*) tag="${url##*/tag/}" ;;
      *) die "could not resolve the latest release (no releases published yet?)" ;;
    esac
  fi
  case "$tag" in
    v[0-9]*) ;;
    *) die "invalid version: $tag" ;;
  esac
  case "$tag" in
    *[!A-Za-z0-9._-]*) die "invalid version: $tag" ;;
  esac

  asset="ouroboros-$tag-$platform.tar.gz"
  base="https://github.com/$REPO/releases/download/$tag"
  install_dir="${OUROBOROS_INSTALL_DIR:-$HOME/.local/bin}"
  while [ "$install_dir" != "/" ] && [ "${install_dir%/}" != "$install_dir" ]; do
    install_dir="${install_dir%/}"
  done

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/ouroboros-install.XXXXXX")"
  staged=""
  trap 'rm -rf "$tmp" ${staged:+"$staged"}' EXIT
  trap 'exit 130' INT HUP TERM

  say "Downloading Ouroboros $tag ($platform)..."
  progress="-sS"
  [ -t 2 ] && progress="--progress-bar"
  curl -fL $progress -o "$tmp/$asset" "$base/$asset" ||
    die "download failed: $base/$asset (does release $tag exist? see https://github.com/$REPO/releases)"

  # Only a 404 means "no checksum published" (older releases); any other failure stops the install.
  http_code="$(curl -sSL -o "$tmp/$asset.sha256" -w '%{http_code}' "$base/$asset.sha256")" ||
    die "could not fetch the checksum for $asset"
  case "$http_code" in
    200)
      expected="$(awk 'NR==1 {print $1}' "$tmp/$asset.sha256")"
      actual="$(sha256 "$tmp/$asset" | awk '{print $1}')"
      [ -n "$expected" ] && [ "$expected" = "$actual" ] ||
        die "checksum mismatch for $asset (expected $expected, got $actual)"
      say "Checksum verified."
      ;;
    404) say "Note: no checksum published for $tag; skipping verification." ;;
    *) die "could not fetch the checksum for $asset (HTTP $http_code)" ;;
  esac

  mkdir -p "$install_dir"
  dest="$install_dir/ouroboros"
  staged="$install_dir/.ouroboros.$$"
  tar -xzOf "$tmp/$asset" ouroboros > "$staged" || die "could not extract $asset"
  chmod 755 "$staged"
  if [ "$os" = "darwin" ]; then
    xattr -d com.apple.quarantine "$staged" >/dev/null 2>&1 || true
  fi
  mv -f "$staged" "$dest"
  staged=""

  say ""
  say "Installed $("$dest" --version 2>/dev/null || echo "ouroboros $tag") to $dest"

  case ":$PATH:" in
    *":$install_dir:"*) ;;
    *)
      case "${SHELL:-}" in
        */zsh) profile="~/.zshrc" ;;
        */bash)
          if [ "$os" = "linux" ]; then profile="~/.bashrc"; else profile="~/.bash_profile"; fi
          ;;
        *) profile="your shell profile" ;;
      esac
      say ""
      say "$install_dir is not on your PATH. Add it to $profile:"
      say ""
      say "  export PATH=\"$install_dir:\$PATH\""
      ;;
  esac

  say ""
  say "Next steps"
  say "  1. Sign in to Claude Code (or set ANTHROPIC_API_KEY)."
  say "  2. For Antigravity models, install agy and sign in."
  say "  3. cd into a project and run: ouroboros"
  say ""
  say "Docs: $DOCS/guide/getting-started"
}

unsupported() {
  err "Ouroboros binaries are only published for macOS on Apple Silicon (darwin-arm64) and Linux on x86-64 (linux-x64)."
  err "To build from source, see $DOCS/guide/getting-started"
  exit 1
}

main "$@"
