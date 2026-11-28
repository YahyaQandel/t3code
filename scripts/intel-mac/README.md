# T3 Code server on Intel Macs

Upstream T3 Code publishes no `darwin-x64` CLI archive, because Node
single-executables segfault on x64 macOS (see the `desktop_mac_x64` job in
`.github/workflows/release.yml`). The desktop app therefore cannot start a
server on an Intel Mac over SSH.

The server is plain JavaScript, so it runs fine on an Intel Mac with Node.
`build.sh` builds it from source and installs a `t3` wrapper on the PATH. The
desktop app's SSH launcher (`packages/ssh/src/tunnel.ts`) uses a `t3` already on
the remote PATH when `t3 --version` prints exactly `t3 v<desktop version>`.

## Setup on the Intel Mac

1. Make `~/.local/bin` visible to non-interactive SSH shells, e.g. in `~/.zshenv`:

   ```sh
   export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
   ```

2. Clone this fork and build the version that matches your desktop app:

   ```sh
   git clone https://github.com/YahyaQandel/t3code.git ~/src/t3code
   cp ~/src/t3code/scripts/intel-mac/build.sh ~/t3-intel-build.sh
   sh ~/t3-intel-build.sh 0.1.13
   ```

   Keep the copy of the script outside the repo: it checks out the upstream
   release tag, which does not contain this folder.

3. In the T3 Code desktop app, add the Mac as an SSH environment
   (Settings > Environments > Add environment).

## After a desktop app update

The versions must match exactly. Rebuild for the new version:

```sh
sh ~/t3-intel-build.sh <new version>
```

## Requirements

Xcode Command Line Tools (git), curl, and network access to nodejs.org and
github.com. The script installs the exact Node version the release pins.
