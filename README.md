# px0-rex

Open [px0](https://github.com/px0-ai/px0), the review workbench for
AI-written code, as a pane in [Rex](https://www.superlogical.com/rex).

One action splits the pane you're in, starts px0 on that directory (or on a
PR URL), and opens it in your browser. px0 runs on loopback only, on a free
port, with self-update and telemetry turned off.

> **Why a pane and not a native block?** Rex can't host non-terminal blocks
> from outside yet ("Today a block is always a terminal"). px0's interface is
> a web page, so the Rex pane runs px0's server and log, and the review
> happens in the browser. If Rex adds a web-view block, this adapter is where
> that support will go.

## Setup

Needs Go 1.24+, Node, and curl. macOS or Linux.

```sh
git clone https://github.com/hunarjain09/px0-rex ~/Desktop/px0-rex
cd ~/Desktop/px0-rex
./scripts/setup.sh
```

`setup.sh` downloads Bun into `.tools/` (checked against its release
checksums; nothing is installed system-wide) and builds `vendor/px0` into
`bin/px0`.

Then add to `~/.config/rex/init.lua`:

```lua
dofile(os.getenv("HOME") .. "/Desktop/px0-rex/rex/px0.lua")
```

and reload: `rex api call server.config_reload`.

## Use

| Action | What it does |
| --- | --- |
| `px0_review` | Splits the focused pane and starts px0 on its directory, then opens it in the browser. Pass `target` for another path or a PR URL. |
| `px0_open` | Opens the browser on the px0 running in the focused pane. |

From Rex's command palette, search "px0". From a shell:

```sh
rex do px0_review
rex do px0_review target=https://github.com/owner/repo/pull/123
```

Optional key binding for `init.lua`:

```lua
rex.bind("ctrl+a>p", "px0_review")
```

Stop px0 with Ctrl-C in its pane.

## How it works

- `rex/px0.lua` defines the actions. px0 starts with
  `-no-open -no-update -no-telemetry -host 127.0.0.1 -port 0`.
- The action reads the new pane's port with the Rex terminal's `ports`
  method and opens `http://127.0.0.1:<port>/`.
- For a session on another Rex host, it runs `rex -S <host> forward open
  <block>` on your Mac instead, so px0 is never exposed on the network.
  **This path is untested.**
- The binary is `$PX0_BIN`, else `bin/px0`, else `~/.local/bin/px0`,
  `/opt/homebrew/bin/px0`, or `/usr/local/bin/px0`.

## The vendored px0

`vendor/px0` is px0 added with `git subtree`, with its full history. It may
carry changes we need before px0 has them; each is a normal commit touching
only `vendor/px0`, written so it can go upstream.

| Change | Why | Upstream? |
| --- | --- | --- |
| Rename `diffMode`/`setDiffMode` in `web/src/reviewwalkthrough.js` | px0's Node fallback bundler refused duplicate top-level names, so px0 didn't build without Bun | Not yet offered |

**Pull new px0 changes:**

```sh
git subtree pull --prefix vendor/px0 https://github.com/px0-ai/px0 main
```

**Offer our px0 changes upstream:** this rebuilds a px0 branch (upstream
history plus our commits) to push to a px0 fork and open a pull request from:

```sh
git subtree split --prefix vendor/px0 -b px0-upstream
```

## Security note

px0 0.1.21, the latest release when this was written, doesn't check the
Origin of requests to `/api/file/save` and `/api/fs/new`, so a web page open
in the browser may be able to write files in px0's workspace. The vendored
px0 (upstream `64e2cc7` or later) has the fix, which is why this adapter
builds from source instead of using the release binary.

## License

MIT, see [LICENSE](LICENSE). px0 is MIT-licensed by its authors; its license
is in [vendor/px0/LICENSE](vendor/px0/LICENSE).
