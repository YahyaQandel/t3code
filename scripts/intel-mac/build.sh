#!/bin/sh
# Build and install the T3 Code server for Intel Macs (darwin-x64).
#
# Upstream ships no darwin-x64 CLI archive because Node single-executables
# segfault on x64 macOS. The server itself is plain JavaScript, so this script
# builds it from source and installs a `t3` wrapper that runs it with Node.
# The T3 Code desktop app uses a `t3` on the remote PATH when
# `t3 --version` prints exactly `t3 v<desktop version>`.
#
# Usage: scripts/intel-mac/build.sh <version>     e.g. 0.1.13
# Run it again whenever the T3 Code desktop app updates.
#
# Env overrides:
#   T3_REPO     source checkout             (default: ~/src/t3code)
#   T3_BIN_DIR  where the wrapper goes      (default: ~/.local/bin, must be on
#               PATH for non-interactive SSH, e.g. via ~/.zshenv)
#   T3_OPT_DIR  where Node versions go      (default: ~/.local/opt)

set -eu

main() {
  version="${1:?usage: build.sh <version, e.g. 0.1.13>}"
  version="${version#v}"
  repo="${T3_REPO:-$HOME/src/t3code}"
  bin_dir="${T3_BIN_DIR:-$HOME/.local/bin}"
  opt_dir="${T3_OPT_DIR:-$HOME/.local/opt}"

  case "$(uname -s) $(uname -m)" in
    "Darwin x86_64") ;;
    *) echo "This script is for Intel Macs; upstream archives cover $(uname -s) $(uname -m)." >&2; exit 1 ;;
  esac

  cd "$repo"
  echo "==> Fetching tag v$version from upstream"
  git fetch --quiet https://github.com/pingdotgg/t3code.git "refs/tags/v$version:refs/tags/v$version"
  git checkout --quiet --force --detach "v$version"
  git clean --quiet -fdx -e node_modules

  # The repo pins an exact Node version in engines.node.
  node_version="$(sed -n 's/.*"node": *"\([0-9][0-9.]*\)".*/\1/p' package.json | head -1)"
  node_dir="$opt_dir/node-v$node_version"
  if [ ! -x "$node_dir/bin/node" ]; then
    echo "==> Installing Node v$node_version (darwin-x64)"
    tmp="$(mktemp -d)"
    archive="node-v$node_version-darwin-x64.tar.gz"
    curl -fsSL "https://nodejs.org/dist/v$node_version/$archive" -o "$tmp/$archive"
    (cd "$tmp" && curl -fsSL "https://nodejs.org/dist/v$node_version/SHASUMS256.txt" | grep " $archive\$" | shasum -a 256 -c -)
    mkdir -p "$node_dir"
    tar -xzf "$tmp/$archive" -C "$node_dir" --strip-components=1
    rm -rf "$tmp"
  fi
  export PATH="$node_dir/bin:$PATH" COREPACK_ENABLE_DOWNLOAD_PROMPT=0
  corepack enable --install-directory "$node_dir/bin" pnpm

  echo "==> Installing dependencies"
  pnpm install --frozen-lockfile

  echo "==> Stamping version $version"
  node scripts/update-release-package-versions.ts "$version"

  echo "==> Building web client and server bundle"
  pnpm exec vp run --filter @t3tools/web build
  node apps/server/scripts/cli.ts build

  echo "==> Installing wrapper $bin_dir/t3"
  mkdir -p "$bin_dir"
  cat > "$bin_dir/t3" <<EOF
#!/bin/sh
# T3 Code v$version server for Intel Mac, built from $repo by scripts/intel-mac/build.sh
exec "$node_dir/bin/node" "$repo/apps/server/dist/bin.mjs" "\$@"
EOF
  chmod +x "$bin_dir/t3"

  installed="$("$bin_dir/t3" --version)"
  if [ "$installed" != "t3 v$version" ]; then
    echo "Wrapper reports '$installed', expected 't3 v$version'." >&2
    exit 1
  fi
  echo "==> Done: $installed"
}

# Wrapped in a function so the shell parses the whole script before the
# checkout above replaces this file on disk.
main "$@"
