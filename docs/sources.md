# Release sources and notices

Open the [release](https://github.com/vygandas/fancylinux/releases) matching
your image. Its source archives contain the FancyLinux desktop, installer,
build scripts and tests under [GPLv3 only](../LICENSE). The
[build guide](self-hosting.md) explains how to rebuild from that checkout.
Third-party components retain their own licenses.

## Ubuntu and Python packages

The image assembler uses the original [Kubuntu 26.04.1 amd64
image](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/).
The [base preparation script](../scripts/prepare-base.sh) records its
SHA-256 digest. The edition's `-sources.tsv` covers the Ubuntu packages
added to the installer archive and the SDK wheels. Its hashes identify
the binary inputs.

- For an Ubuntu package, follow `source_page` to the matching Launchpad
  version. Download the `.dsc` and every source archive named in it. The
  `dsc_url` column links directly to the descriptor. For license details
  see `/usr/share/doc/<package>/copyright` on the installed system.
- For a Python wheel, follow `source_page` to the matching PyPI release.
  The [wheel lock](../scripts/deepagents-wheels.lock) lists the exact
  downloads. The SDK keeps the packages' `.dist-info` notices under
  `/usr/share/fancylinux/sdk/`.

To generate the table locally, run this from the checkout used to build
the ISO. It reads the ISO package index with xorriso and the SDK lock.

```bash
python3 scripts/make-sources.py /path/to/FancyLinux.iso > sources.tsv
```

## Other components

| Component and source | License and packaging |
| --- | --- |
| [OBS Source Record 0.5.0](https://github.com/exeldro/obs-source-record/tree/0.5.0) | [GPLv2](https://github.com/exeldro/obs-source-record/blob/0.5.0/LICENSE). The [OBS script](../scripts/stage-obs.sh) copies the upstream plugin and resources. |
| [llama.cpp b13331](https://github.com/ggml-org/llama.cpp/tree/b13331) | [MIT](https://github.com/ggml-org/llama.cpp/blob/b13331/LICENSE). See the [CPU](../scripts/prepare-runner.sh) and [Vulkan](../scripts/stage-gpu.sh) inputs. |
| [Qwen3 0.6B GGUF](https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/tree/23749fefcc72300e3a2ad315e1317431b06b590a) | [Apache 2.0](https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/blob/23749fefcc72300e3a2ad315e1317431b06b590a/LICENSE). The [model script](../scripts/prepare-assistant.sh) selects Q8_0. |
| [Node.js 24.24.0](https://github.com/nodejs/node/tree/v24.24.0), including npm and Corepack | [Node.js license and bundled notices](https://github.com/nodejs/node/blob/v24.24.0/LICENSE) |
| [pnpm 10.33.0](https://github.com/pnpm/pnpm/tree/v10.33.0) and [Yarn 1.22.22](https://github.com/yarnpkg/yarn/tree/v1.22.22) | [MIT](https://github.com/pnpm/pnpm/blob/v10.33.0/LICENSE) and [BSD 2-Clause](https://github.com/yarnpkg/yarn/blob/v1.22.22/LICENSE), respectively |
| [OpenCode 1.19.6](https://github.com/anomalyco/opencode/tree/v1.19.6) | [MIT](https://github.com/anomalyco/opencode/blob/v1.19.6/LICENSE) |

The [Workstation script](../scripts/build-devtools.sh) pins Node.js, pnpm,
Yarn and OpenCode. [ArtCraft](artcraft.md) comes from its own repository
during online setup. Check the version installed on your machine for its
applicable notices.
