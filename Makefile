SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

VERSION ?= 0.1.0~dev4
SESSION ?=
# Pass the literal values to the scripts, which validate them before use.
override VERSION := $(value VERSION)
override SESSION := $(value SESSION)
export VERSION SESSION

.PHONY: help prepare test smoke benchmark-gpu packages repo installer preview boot
.PHONY: prepare-workstation workstation workstation-repo smoke-workstation
help:
	@printf '%s\n' \
	  'FancyLinux · run from a Linux amd64 checkout as a regular user' \
	  '  make prepare    download and verify assistant dependencies' \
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
prepare:
	bash scripts/prepare-assistant.sh
	bash scripts/prepare-deepagents.sh
	bash scripts/stage-gpu.sh --prepare

prepare-workstation: prepare
	bash scripts/build-devtools.sh --prepare
	if [[ -d .local/dev-pack ]]; then bash scripts/prepare-dev-pack.sh --check; else bash scripts/prepare-dev-pack.sh; fi

test:
	@for script in scripts/*.sh tests/*.sh live/fancy-check; do bash -n "$$script"; done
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
