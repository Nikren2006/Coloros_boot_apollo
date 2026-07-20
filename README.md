# Apollo Kernel CI

GitHub Actions workflow for building kernel for Xiaomi Mi 10T / Mi 10T Pro / Redmi K30S Ultra (apollo).

## Kernel Source

Based on [Danda420/kernel_xiaomi_sm8250](https://github.com/Danda420/kernel_xiaomi_sm8250) — CLO based kernel for MI 10T/Pro, POCO F3, POCO F4.

Other useful sources:
- [LineageOS/android_kernel_xiaomi_sm8250](https://github.com/LineageOS/android_kernel_xiaomi_sm8250) — upstream
- [yspbwx2010/kernel_xiaomi_sm8250_mod](https://github.com/yspbwx2010/kernel_xiaomi_sm8250_mod) — modded with KernelSU/SUSFS

## How to build

### GitHub Actions
1. Fork this repo
2. Go to Actions → Build Kernel
3. Click "Run workflow"
4. Select options:
   - Device: `apollo`
   - System: `AOSP` (for ColorOS) or `MIUI`
   - KernelSU: `None` or `KernelSU`
   - Build type: `Release` or `Dev`
5. Download the zip from Actions artifacts

### Termux (local build)
1. Install Termux from F-Droid
2. Install dependencies:
   ```bash
   pkg update && pkg install -y proot-distro git curl wget zip python jq
   ```
3. Run the build script:
   ```bash
   bash build-termux.sh
   ```
4. The script will automatically set up Ubuntu in proot, download toolchains, build the kernel, and package the zip.
5. Output zip will be in `~/apollo_kernel_build/`

Environment variables (optional):
- `DEVICE` - target device (default: `apollo`)
- `SYSTEM` - `AOSP` or `MIUI` (default: `AOSP`)
- `KSU` - `None` or `KernelSU` (default: `None`)
- `BUILD_TYPE` - `Release` or `Dev` (default: `Release`)

## Flash

Flash the zip via recovery (TWRP) or KernelFlasher app.

## ColorOS Port context

This kernel is intended for ColorOS ports on apollo. Use `AOSP` system variant for ColorOS builds.

## Credits

- Danda420 for the kernel source
- liyafe1997/yspbwx2010 for the build workflow reference
