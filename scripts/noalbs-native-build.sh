#!/bin/bash
# SPDX-License-Identifier: MIT
# SPDX-FileCopyrightText: 2026 Alexander Wagner
#
# Build NOALBS with the native sls-srtla adapter (`SlsSrtla`).
#
#   noalbs-native-build.sh [work-dir]
#
# Fetches upstream NOALBS at the pinned commit, applies
# integrations/noalbs/0001-add-sls-srtla-stream-server.patch, runs the
# adapter's unit tests and builds the release binary. The binary ends up at
# <work-dir>/target/release/noalbs. NOALBS_TEST=0 skips the tests.
set -euo pipefail

# Pinned upstream commit the patch is made against (v2.21.3 plus one commit).
# CI passes the same value; a bump must regenerate the patch if it no longer applies.
NOALBS_REF=${NOALBS_REF:-0202a7fb015c3f9de757757b976ed8e91685cd81}
WORK=${1:-/tmp/noalbs-native}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
PATCH="$ROOT/integrations/noalbs/0001-add-sls-srtla-stream-server.patch"

if [ ! -d "$WORK/.git" ]; then
  git init -q "$WORK"
fi
git -C "$WORK" fetch -q --depth 1 \
  https://github.com/NOALBS/nginx-obs-automatic-low-bitrate-switching.git "$NOALBS_REF"
git -C "$WORK" checkout -q --force FETCH_HEAD
git -C "$WORK" clean -qfdx -e target
git -C "$WORK" apply --whitespace=nowarn "$PATCH"

if [ "${NOALBS_TEST:-1}" != 0 ]; then
  cargo test --release --manifest-path "$WORK/Cargo.toml" sls_srtla
fi
cargo build --release --manifest-path "$WORK/Cargo.toml"
echo "NOALBS with SlsSrtla: $WORK/target/release/noalbs"
