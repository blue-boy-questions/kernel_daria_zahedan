### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers
## Daria Bond 1 (zahedan) - stock Android 15 GKI kernel

### AnyKernel setup
# global properties
properties() { '
kernel.string=Daria Bond 1 (zahedan) GKI kernel
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=zahedan
device.name2=Bond 1
device.name3=daria
device.name4=DM-B50104
device.name5=mt6877
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
## boot files attributes
boot_attributes() {
set_perm_recursive 0 0 755 644 $RAMDISK/*;
set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
} # end attributes

# boot shell variables
# BLOCK=auto detects the boot partition by name; IS_SLOT_DEVICE=auto appends the
# active slot suffix (zahedan is A/B - the user flashes both slots).
BLOCK=auto;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install
# The stock zahedan boot.img is GKI: kernel only, ramdisk_size=0, empty cmdline
# (the ramdisk lives in vendor_boot). split_boot / flash_boot ("OG AK" mode)
# replaces just the kernel and repacks everything else byte-for-byte, so a
# Magisk patch of this partition - if there ever is one - survives the flash.
split_boot;
flash_boot;
## end boot install
