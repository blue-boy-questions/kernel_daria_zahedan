# zahedan GKI kernel

An Android 15 GKI kernel for the **Daria Bond 1** (codename `zahedan`,
MediaTek MT6877 / `k6877v1_64_k419`), built on GitHub Actions from AOSP
sources.

One variant, deliberately: a **plain, unmodified GKI kernel**. No DroidSpaces,
no permissive-SELinux patch, no in-kernel root.

## What it is built from

| | |
|---|---|
| Manifest | `https://android.googlesource.com/kernel/manifest` `-b common-android15-6.6` |
| Pinned to | `kernel/common` @ `refs/tags/android15-6.6.50_r00` |
| Kernel | 6.6.50, KMI generation 8, `CONFIG_LOCALVERSION="-4k"` |
| Defconfig | `arch/arm64/configs/gki_defconfig`, unmodified |
| Build system | Kleaf / Bazel — `//common:kernel_aarch64_dist` |

The stock zahedan kernel is `6.6.50-android15-8-gf4d86b214f24-ab13441063-4k`.
Commit `f4d86b214f24` sits some way past the `_r00` tag, but both have
`SUBLEVEL = 50` and `KMI_GENERATION = 8`, which is what the KMI — and therefore
module compatibility — is keyed on. `scripts/setup-workspace.sh` refuses to
continue if the tree it synced disagrees with any of the three values above,
and the workflow re-checks the built kernel afterwards.

## Why the stock vendor modules keep loading

zahedan's `vendor_dlkm` holds 167 MediaTek modules (`mali_kbase_mt6877_r49.ko`
and friends) built against the OEM's exact kernel. They still load here:

- `CONFIG_MODVERSIONS=y`, and `same_magic()` in `kernel/module/version.c` skips
  everything up to the first space of the vermagic string when CRCs are
  present. So the differing part of the release string is ignored, and only
  `SMP preempt mod_unload modversions aarch64` plus the per-symbol CRCs have to
  match — and those follow from the pinned KMI generation.
- `CONFIG_MODULE_SIG_PROTECT=y` makes `sig_enforce` a compile-time `false`
  (`kernel/module/signing.c`), so unsigned and foreign-signed modules load.

Nothing outside the `boot` partition is touched, so `vendor_boot`,
`init_boot`, `dtbo`, `system_dlkm` and `vendor_dlkm` all stay stock.

## Building

Actions → **Build zahedan kernel** → *Run workflow*.

| Input | Default | Notes |
|---|---|---|
| `gki_tag` | `android15-6.6.50_r00` | Must keep `SUBLEVEL=50` / KMI 8, or the stock modules stop loading. |
| `lto` | `default` | `thin` links ~2× faster and still boots. |
| `stamp` | off | On: embeds the git SHA in the release string. Off: it ends in `-maybe-dirty`. |
| `relax_kmi_checks` | off | Escape hatch for the KMI symbol-list checks. A pristine tag passes them. |
| `boot_img_url` | empty | See below. |
| `publish_release` | on | Cuts a release with every asset attached. |
| `disable_sandbox` | off | Adds `--config=local`. |

A cold run is roughly 60–90 minutes: the `repo sync` alone pulls ~10 GB
(`prebuilts/clang` is most of it), and the full-LTO link is the other half.

Pushes to `main` that touch the workflow or the scripts also build, but never
release.

### The `boot.img` it produces

zahedan's boot partition is pure GKI — header v4, kernel only
(`ramdisk_size = 0`), empty cmdline, no boot signature; the ramdisk lives in
`vendor_boot`. So the workflow reconstructs the image from scratch rather than
patching yours, and `boot_img_url` (or a committed `boot/boot.img`) is only
needed if you want the repack to inherit some field from *your* stock image.

The AVB hash footer is **unsigned** — re-signing needs Daria's private key.
Stock is SHA256_RSA2048; this is not. An unlocked bootloader is required, which
flashing any custom kernel already implies.

## Flashing

zahedan is A/B. Flash both slots:

```bash
fastboot --set-active=b && fastboot flash boot boot.img && fastboot --set-active=a && fastboot flash boot boot.img
```

Or flash `AK3-zahedan-*.zip` from a custom recovery — AnyKernel3 replaces only
the kernel and repacks the rest of the partition byte-for-byte, so an existing
Magisk patch survives.

To roll back, flash your stock `boot.img` to both slots. That is a complete
rollback; nothing else was modified.

## Layout

```
.github/workflows/build-kernel.yml   the build
scripts/setup-workspace.sh           repo init + sync + pin verification
scripts/release-notes.sh             renders the release body
local_manifests/zahedan.xml          pins kernel/common to the release tag
anykernel3/anykernel.sh              AK3 installer config (OG-AK mode)
boot/                                optional stock boot.img template
```

## Related

The device tree lives in
[blue-boy-questions/device_daria_zahedan](https://github.com/blue-boy-questions/device_daria_zahedan)
on branch `Itis_Sajjad/testing/lineage-22.2-6.6`.
