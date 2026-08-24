Place your **stock** `boot.img` here as `boot/boot.img` if you want the
repacked flashable image to inherit every header field from your own device's
image instead of being reconstructed from scratch.

It is optional. zahedan's boot partition is pure GKI (header v4, kernel only,
`ramdisk_size = 0`, empty cmdline, no boot signature), so the workflow builds a
byte-equivalent header without a template. Supply one only if you have reason
to believe your image differs.

`workflow_dispatch` also accepts a `boot_img_url` input, which does the same
thing without committing a 40 MiB binary.
