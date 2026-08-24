#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# setup-workspace.sh
#
# Initialises a Daria Bond 1 (zahedan) GKI kernel workspace using `repo`.
#
# Base manifest : https://android.googlesource.com/kernel/manifest
#                 -b common-android15-6.6
# Local manifest: local_manifests/zahedan.xml  (pins kernel/common to a
#                 release tag so SUBLEVEL and KMI_GENERATION match stock)
#
# Usage: bash scripts/setup-workspace.sh <workspace-dir> <zahedan.xml>
#
# Environment:
#   GKI_TAG        kernel/common tag to pin      (default android15-6.6.50_r00)
#   MANIFEST_URL   base manifest URL
#   MANIFEST_BRANCH
#   SYNC_JOBS      repo sync -j                  (default nproc)
#   DEPTH_ARGS     repo init depth flags         (default --depth=1)
# ---------------------------------------------------------------------------
set -euo pipefail

WORKSPACE="${1:?usage: setup-workspace.sh <workspace-dir> <zahedan.xml>}"
LOCAL_MANIFEST_SRC="${2:?usage: setup-workspace.sh <workspace-dir> <zahedan.xml>}"

GKI_TAG="${GKI_TAG:-android15-6.6.50_r00}"
MANIFEST_URL="${MANIFEST_URL:-https://android.googlesource.com/kernel/manifest}"
MANIFEST_BRANCH="${MANIFEST_BRANCH:-common-android15-6.6}"
SYNC_JOBS="${SYNC_JOBS:-$(nproc)}"
# Shallow by default: the GKI tree plus the AOSP prebuilts (clang alone is
# ~6 GB) is already tight on a GitHub-hosted runner's disk.
DEPTH_ARGS="${DEPTH_ARGS:---depth=1}"

LOCAL_MANIFEST_SRC="$(readlink -f "$LOCAL_MANIFEST_SRC")"
mkdir -p "$WORKSPACE"
cd "$WORKSPACE"

if ! command -v repo >/dev/null 2>&1; then
  echo "==> Installing the repo launcher into ~/.bin"
  mkdir -p "$HOME/.bin"
  curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
    -o "$HOME/.bin/repo"
  chmod a+x "$HOME/.bin/repo"
  export PATH="$HOME/.bin:$PATH"
fi

git config --global --get user.email >/dev/null 2>&1 || \
  git config --global user.email "kernel-ci@localhost"
git config --global --get user.name >/dev/null 2>&1 || \
  git config --global user.name "kernel-ci"
git config --global advice.detachedHead false

echo "==> repo init ($MANIFEST_BRANCH)"
# --no-use-superproject: the AOSP kernel manifest declares <superproject>,
# which does not compose with the <remove-project> in the local manifest.
# No --no-tags here: kernel/common is pinned to refs/tags/$GKI_TAG below and
# repo must be allowed to fetch that ref.
repo init -u "$MANIFEST_URL" -b "$MANIFEST_BRANCH" \
  --no-use-superproject --no-clone-bundle $DEPTH_ARGS

echo "==> Installing local manifest (kernel/common -> refs/tags/$GKI_TAG)"
mkdir -p .repo/local_manifests
sed "s|@GKI_TAG@|${GKI_TAG}|g" "$LOCAL_MANIFEST_SRC" \
  > .repo/local_manifests/zahedan.xml
grep -n 'revision=' .repo/local_manifests/zahedan.xml

echo "==> repo sync (-j$SYNC_JOBS)"
repo sync -c -j"$SYNC_JOBS" --no-clone-bundle \
  --optimized-fetch --prune --force-sync --fail-fast

echo "==> Verifying expected project layout"
fail=0
for p in build/kernel common prebuilts/clang/host/linux-x86 \
         prebuilts/build-tools prebuilts/kernel-build-tools \
         prebuilts/jdk/jdk11 tools/mkbootimg; do
  if [ -d "$p" ]; then
    echo "  ok      $p"
  else
    echo "  MISSING $p"
    fail=1
  fi
done
# repo materialises these as <linkfile> entries of build/kernel. Kleaf is
# unusable without them and the failure mode ("no such target //common:...")
# is unhelpful, so check here instead.
for l in tools/bazel WORKSPACE; do
  if [ -e "$l" ]; then
    echo "  ok      $l -> $(readlink -f "$l" 2>/dev/null || echo '?')"
  else
    echo "  MISSING $l (manifest linkfile)"
    fail=1
  fi
done
[ "$fail" -eq 0 ] || { echo "ERROR: workspace layout incomplete"; exit 1; }

echo "==> Verifying the pinned GKI revision"
mk=common/Makefile
kver="$(sed -n 's/^VERSION = //p'    "$mk" | head -1)"
kpat="$(sed -n 's/^PATCHLEVEL = //p' "$mk" | head -1)"
ksub="$(sed -n 's/^SUBLEVEL = //p'   "$mk" | head -1)"
kmi="$(sed -n 's/^KMI_GENERATION=//p' common/build.config.common | head -1)"
lver="$(sed -n 's/^CONFIG_LOCALVERSION="\(.*\)"$/\1/p' \
        common/arch/arm64/configs/gki_defconfig | head -1)"
echo "  kernel          ${kver}.${kpat}.${ksub}"
echo "  KMI_GENERATION  ${kmi}"
echo "  LOCALVERSION    ${lver}"
echo "  common HEAD     $(git -C common rev-parse --short HEAD)"

# Stock zahedan runs 6.6.50-android15-8-...-4k. A mismatch in SUBLEVEL or
# KMI_GENERATION means the stock vendor_dlkm/system_dlkm modules will be
# rejected (same_magic() still compares everything after the first space, and
# the per-symbol CRCs come from the KMI generation), so stop here rather than
# spend 40 minutes producing an unbootable kernel.
: "${EXPECT_SUBLEVEL:=50}"
: "${EXPECT_KMI:=8}"
: "${EXPECT_LOCALVERSION:=-4k}"
if [ "$ksub" != "$EXPECT_SUBLEVEL" ] || [ "$kmi" != "$EXPECT_KMI" ] \
   || [ "$lver" != "$EXPECT_LOCALVERSION" ]; then
  echo "ERROR: pinned tree does not match stock zahedan:"
  echo "  expected SUBLEVEL=$EXPECT_SUBLEVEL KMI_GENERATION=$EXPECT_KMI LOCALVERSION=$EXPECT_LOCALVERSION"
  echo "  got      SUBLEVEL=$ksub KMI_GENERATION=$kmi LOCALVERSION=$lver"
  exit 1
fi

echo "==> Workspace ready: $(pwd)"
