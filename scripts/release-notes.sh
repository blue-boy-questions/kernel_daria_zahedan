#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# release-notes.sh - renders the GitHub release body.
#
# Usage: bash scripts/release-notes.sh <release-string> <kver> <gki-tag> \
#          <run-number> <run-url>
# ---------------------------------------------------------------------------
set -euo pipefail

KRELEASE="${1:?release string}"
KVER="${2:?kernel version}"
GKI_TAG="${3:?gki tag}"
RUN="${4:?run number}"
RUN_URL="${5:?run url}"

cat <<MD
# Daria Bond 1 (zahedan) - Android 15 GKI kernel

Plain, unmodified GKI. No DroidSpaces, no SELinux patch, no in-kernel root.

| | |
|---|---|
| Kernel | \`${KRELEASE}\` |
| Base | \`kernel/common\` @ \`${GKI_TAG}\` (${KVER}) |
| Stock kernel | \`6.6.50-android15-8-gf4d86b214f24-ab13441063-4k\` |
| Build | [#${RUN}](${RUN_URL}) |

## What to flash

Pick **one** of these two. Both install the same kernel.

**A. \`boot.img\`** — flash with fastboot. zahedan is A/B, so flash both slots:

\`\`\`
fastboot --set-active=b
fastboot flash boot boot.img
fastboot --set-active=a
fastboot flash boot boot.img
\`\`\`

**B. \`AK3-zahedan-*.zip\`** — flash in a custom recovery, or \`adb sideload\` it.
AnyKernel3 replaces only the kernel and repacks the rest of the partition
byte-for-byte, so it survives (and preserves) a Magisk patch.

Nothing else needs reflashing: \`vendor_boot\`, \`init_boot\`, \`dtbo\` and the
vbmeta partitions are untouched by this kernel.

## Requires an unlocked bootloader

The AVB hash footer on \`boot.img\` is **unsigned**. Re-signing needs Daria's
private AVB key. Stock carries a SHA256_RSA2048 signature; this image cannot,
so a locked bootloader will refuse it. Unlocking is already a prerequisite for
flashing any custom kernel.

If your \`vbmeta\` still has verification enabled, disable it once:

\`\`\`
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
\`\`\`

## Why your stock modules still load

The kernel is built from the release tag whose \`SUBLEVEL\` (50) and
\`KMI_GENERATION\` (8) match stock, so the KMI is the same. On top of that:

- \`CONFIG_MODVERSIONS=y\`, and \`same_magic()\` skips everything up to the first
  space of the vermagic string. The differing part of the release string
  (\`-gf4d86b214f24-ab13441063\` vs. ours) is therefore ignored; only
  \`SMP preempt mod_unload modversions aarch64\` and the per-symbol CRCs matter.
- \`CONFIG_MODULE_SIG_PROTECT=y\` hard-codes \`sig_enforce = false\`, so the stock
  \`vendor_dlkm\` / \`system_dlkm\` modules load unsigned.

## Assets

| File | What it is |
|---|---|
| \`boot.img\` | Flashable boot partition image, header v4, gzip kernel, unsigned AVB footer |
| \`AK3-zahedan-*.zip\` | AnyKernel3 installer (recovery / sideload) |
| \`Image\` | Raw kernel image |
| \`Image.gz\`, \`Image.lz4\` | Compressed kernel images |
| \`System.map\` | Symbol map for this build |
| \`build.config.resolved\` | The \`.config\` this kernel was actually built with |
| \`gki-info.txt\` | Kleaf's GKI build metadata |
| \`SHA256SUMS\` | Checksums of every asset above |

## Recovery

If it does not boot, flash your stock \`boot.img\` back with fastboot (both
slots). Nothing outside the \`boot\` partition was modified, so that is a
complete rollback.
MD
