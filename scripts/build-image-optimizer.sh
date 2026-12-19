#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Builds the image-optimizer Lambda package: handler + Pillow wheels for the
# python3.13 / x86_64 Lambda runtime. Run as a Terragrunt before_hook with the
# module directory (_modules/image-optimizer) as the working directory, so it
# writes ./build next to main.tf. Safe to run repeatedly.
# -----------------------------------------------------------------------------
set -euo pipefail

PILLOW_SPEC="${PILLOW_SPEC:-pillow>=11,<13}"

rm -rf build
mkdir -p build

python3 -m pip install \
  --quiet --disable-pip-version-check \
  --platform manylinux2014_x86_64 \
  --python-version 3.13 \
  --implementation cp \
  --only-binary=:all: \
  --target build \
  "$PILLOW_SPEC"

cp files/index.py build/index.py
find build -name '__pycache__' -type d -prune -exec rm -rf {} +
find build -name '*.dist-info' -type d -prune -exec rm -rf {} +
