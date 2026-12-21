SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

VERSION ?= 0.1.0~dev7
SESSION ?=
# Pass the literal values to the scripts, which validate them before use.
override VERSION := $(value VERSION)
override SESSION := $(value SESSION)
export VERSION SESSION

.PHONY: dictation
.PHONY: audio-studio smoke-audio
.PHONY: image-studio image-studio-research smoke-image
.PHONY: help prepare-base prepare test smoke benchmark-gpu packages repo installer preview boot
.PHONY: prepare-artcraft prepare-obs prepare-workstation workstation workstation-repo smoke-workstation
help:
	@printf '%s\n' \
	  'FancyLinux · run from a Linux amd64 checkout as a regular user' \
	  '  make dictation  install local voice typing for this Plasma user' \
	  '  make audio-studio  install podcast cleanup, ACE-Step UI and agent skills' \
	  '  make smoke-audio   check installed audio tools and generate test clips' \
	  '  make image-studio  install local thumbnail tools, ComfyUI and agent skills' \
	  '  make image-studio-research  also install research-only Qwen Image 2.1 Turbo' \
	  '  make smoke-image   verify local generation, edits, cutouts and upscaling' \
	  '  make prepare-base   verify and cache the Kubuntu ISO and filesystem' \
	  '  make prepare    cache assistant dependencies and Source Record' \
	  '  make prepare-artcraft    cache Studio, Launcher, 17 apps and their Ubuntu dependencies' \
	  '  make prepare-obs    cache Ubuntu OBS packages for both installers' \
	  '  make test       run shell syntax checks and unit tests' \
	  '  make smoke      exercise the Qt interfaces offscreen after prepare' \
	  '  make benchmark-gpu  compare installed Qwen3 on NVIDIA Vulkan and CPU' \
	  '  make packages   build Debian packages in .local/packages' \
	  '  make repo       build packages and sign a local test archive' \
	  '  make installer  build an ISO from the pinned Kubuntu image' \
	  '  make prepare-workstation  cache the assistant and developer tools' \
	  '  make workstation          build the developer workstation ISO' \
	  '  make smoke-workstation    verify that ISO and offline package plan' \
	  '  make workstation-repo     sign a local update for workstation users' \
	  '  make preview    install that ISO in a new offline QEMU guest' \
	  '  make boot SESSION=...   boot the preview disk without the ISO' \
	  'Pass the same VERSION to the build and preview. See docs/self-hosting.md.'

# Downloads are explicit. Rebuilding packages and media works offline.
prepare-base:
	bash scripts/prepare-base.sh

prepare:
	bash scripts/prepare-assistant.sh
	bash scripts/prepare-deepagents.sh
	bash scripts/stage-gpu.sh --prepare
	bash scripts/stage-obs.sh --prepare

prepare-obs:
	if [[ -d .local/obs-pack ]]; then bash scripts/prepare-dev-pack.sh --obs --check; else bash scripts/prepare-dev-pack.sh --obs; fi

prepare-artcraft:
	bash scripts/prepare-artcraft.sh --prepare
	if [[ -d .local/artcraft-runtime ]]; then bash scripts/prepare-dev-pack.sh --artcraft --check; else bash scripts/prepare-dev-pack.sh --artcraft; fi

prepare-workstation: prepare prepare-obs prepare-artcraft
	bash scripts/build-devtools.sh --prepare
	if [[ -d .local/dev-pack ]]; then bash scripts/prepare-dev-pack.sh --check; else bash scripts/prepare-dev-pack.sh; fi

test:
	@for script in live/*.sh; do sh -n "$$script"; done
	@for script in scripts/*.sh tests/*.sh live/image-studio/launcher live/audio-studio/bin/ace-step-ui live/audio-studio/studio-start live/fancy-check; do bash -n "$$script"; done
	python3 -B -m unittest discover -s tests -v

smoke:
	python3 -B tests/smoke-launcher.py
	python3 -B tests/smoke-control.py
	python3 -B tests/smoke-browser.py
	python3 -B tests/smoke-updates.py

benchmark-gpu:
	python3 -IB tests/benchmark-gpu.py

packages:
	bash scripts/build-packages.sh .local/packages "$$VERSION"

repo: packages
	FANCY_INSTALL_MEDIA=0 bash scripts/build-repo.sh .local/packages ".local/repo-$$VERSION"

workstation-repo: packages
	bash scripts/build-devtools.sh .local/packages "$$VERSION"
	FANCY_INSTALL_MEDIA=0 FANCY_WORKSTATION=1 bash scripts/build-repo.sh .local/packages ".local/repo-$$VERSION"

installer:
	bash scripts/build-installer.sh "$$VERSION"

workstation:
	FANCY_WORKSTATION=1 bash scripts/build-installer.sh "$$VERSION"

smoke-workstation:
	bash tests/smoke-workstation.sh ".local/iso/FancyLinux-$$VERSION.iso"

preview:
	bash scripts/preview-installer.sh "$$VERSION"

boot:
	bash scripts/preview-installer.sh --boot "$$SESSION"

dictation:
	bash scripts/install-dictation.sh

audio-studio:
	bash scripts/install-audio-studio.sh

smoke-audio:
	bash tests/smoke-audio.sh

image-studio:
	bash scripts/install-image-studio.sh

image-studio-research:
	bash scripts/install-image-studio.sh --research

smoke-image:
	bash tests/smoke-image.sh
