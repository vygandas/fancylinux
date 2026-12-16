# OpenCode with the local Harness model

The `fancylinux-devtools` package adds **OpenCode (local)** to the applications
menu. On first launch it creates an empty `~/Documents/Harness/Code` folder for
experiments. Later launches reuse that folder and keep the files you create.
Try asking it to write a short Python function and explain one test case.

To work in an existing trusted repository, open a terminal there and run

```bash
fancy-code
```

The desktop icon runs `fancy-code --workspace`. Running plain `opencode`
starts the upstream client with its own settings. The local profile and
managed model server are available through `fancy-code`.

## Check the connection

Run `fancy-code --check` as your regular user. It opens a temporary example
project, denies tools and asks for a one-word reply. A successful test prints
`Local Qwen3 answered Ready through OpenCode.` This checks inference through
the client. The small bundled Qwen3 0.6B model can still produce incorrect
code and struggle with tool calls. Keep tasks small and review diffs.

Choose a larger tested dense Qwen3 GGUF in **Harness → Models** for more
demanding work. Restart the coding session to pick up a new selection.
The launcher uses Harness's model selection and RAM checks, an 8,192-token
context and the same NVIDIA Vulkan selection and reserve. If GPU startup
fails, it rechecks RAM before attempting CPU inference. To try CPU directly,
run `FANCY_CPU_ONLY=1 fancy-code --check`.

## Privacy and permissions

Each launch starts [llama-server](https://github.com/ggml-org/llama.cpp/blob/b13331/tools/server/README.md)
on a random IPv4 loopback port with a fresh, session-only API key. Both
OpenCode model slots use that [local provider](https://github.com/anomalyco/opencode/blob/v1.19.6/packages/web/src/content/docs/providers.mdx#llamacpp).
There is no cloud fallback. Exiting normally stops the server and removes
the temporary home, session history, credentials and configuration. Files
written to the project remain.

The [pinned OpenCode 1.19.6 profile](https://github.com/anomalyco/opencode/blob/v1.19.6/packages/web/src/content/docs/cli.mdx#environment-variables)
disables project configuration, external plugins, model refresh, automatic
updates, sharing, language-server downloads and web tools. The launcher
requests telemetry opt-out and starts with a restricted environment.
It permits project reads and requests approval for edits and shell commands.

**Use trusted repositories.** These settings do not enforce a network or
filesystem sandbox. Project instructions can influence the model. Approved
commands run with your user permissions, can read files outside the project
and may use the network. Keep secrets out of the workspace, review each
command and disconnect networking when strict offline operation is required.

## Developer verification

Run `python3 -IB tests/test_code.py` for the mocked tests. With cached
OpenCode, CPU server binaries and the prepared assistant payload, the
following Linux test runs a real prompt in a disposable home with only
loopback networking. It requires permission to create user and network
namespaces.

```bash
(
    set -eu
    bash scripts/build-devtools.sh --check
    bash scripts/prepare-runner.sh
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
    temp=$(mktemp -d)
    trap 'rm -rf -- "$temp"' EXIT
    tar -C "$temp" -xzf "$cache/dev-tools/opencode-linux-x64-1.19.6.tgz" package/bin/opencode
    tar -C "$temp" -xzf "$cache/runner/llama-b13331-bin-ubuntu-x64.tar.gz"
    unshare --map-current-user --net --keep-caps bash -c '
        ip link set lo up &&
        python3 -IB tests/test_code.py --smoke "$1" "$2"
    ' _ "$temp/package/bin/opencode" "$temp/llama-b13331/llama-server"
)
```
