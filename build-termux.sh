#!/data/data/com.termux/files/usr/bin/bash

set -e

echo "=========================================="
echo "  Apollo Kernel Build Script for Termux"
echo "=========================================="

KERNEL_SOURCE="https://github.com/Danda420/kernel_xiaomi_sm8250.git"
KERNEL_BRANCH="bpf"
WORKDIR="$HOME/apollo_kernel_build"
TOOLCHAIN="$WORKDIR/toolchain"
KERNEL_DIR="$WORKDIR/kernel"
AK3_DIR="$WORKDIR/ak3"
CLANG_VERSION="r547379"

DEVICE="${DEVICE:-apollo}"
SYSTEM="${SYSTEM:-AOSP}"
KSU="${KSU:-None}"
BUILD_TYPE="${BUILD_TYPE:-Release}"

mkdir -p "$WORKDIR"

install_proot_ubuntu() {
    echo "[*] Setting up Ubuntu in proot-distro..."

    if ! command -v proot-distro &>/dev/null; then
        pkg update -y && pkg install -y proot-distro git curl wget zip python jq
    fi

    if ! proot-distro login ubuntu -- command -v apt &>/dev/null; then
        echo "[*] Installing Ubuntu in proot-distro..."
        proot-distro install ubuntu
    fi

    echo "[*] Installing build dependencies in Ubuntu..."
    proot-distro login ubuntu -- bash -c '
        set -e
        apt update -y && apt upgrade -y
        apt install -y \
            bc binutils-dev bison build-essential ca-certificates ccache cmake curl file flex \
            git libelf-dev libssl-dev make ninja-build python3-dev texinfo u-boot-tools xz-utils \
            zlib1g-dev libncurses-dev wget zip cpio python3 python3-pip tree gcc clang lld llvm jq
    '
}

download_toolchain() {
    echo "[*] Downloading Clang ${CLANG_VERSION}..."
    mkdir -p "$TOOLCHAIN/clang" "$TOOLCHAIN/gcc64" "$TOOLCHAIN/gcc32"

    cd "$TOOLCHAIN/clang"
    wget -q "https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/main/clang-${CLANG_VERSION}.tar.gz" -O clang.tar.gz
    tar -xzf clang.tar.gz
    rm clang.tar.gz

    echo "[*] Downloading GCC 4.9 (aarch64)..."
    cd "$TOOLCHAIN/gcc64"
    git init
    git remote add origin https://github.com/LineageOS/android_prebuilts_gcc_linux-x86_aarch64_aarch64-linux-android-4.9.git
    git fetch --depth 1 origin
    git checkout FETCH_HEAD

    echo "[*] Downloading GCC 4.9 (arm)..."
    cd "$TOOLCHAIN/gcc32"
    git init
    git remote add origin https://github.com/LineageOS/android_prebuilts_gcc_linux-x86_arm_arm-linux-androideabi-4.9.git
    git fetch --depth 1 origin
    git checkout FETCH_HEAD
}

clone_kernel() {
    echo "[*] Cloning kernel source..."
    if [ -d "$KERNEL_DIR/.git" ]; then
        echo "[!] Kernel directory already exists, pulling latest..."
        cd "$KERNEL_DIR" && git pull
    else
        git clone --depth=1 -b "$KERNEL_BRANCH" "$KERNEL_SOURCE" "$KERNEL_DIR"
    fi
}

configure_kernel() {
    echo "[*] Configuring kernel for ${DEVICE}..."
    cd "$KERNEL_DIR"
    export PATH="$TOOLCHAIN/clang/bin:$PATH"

    MAKE_ARGS="ARCH=arm64 SUBARCH=arm64 LLVM=1 LLVM_IAS=1 \
        CROSS_COMPILE=$TOOLCHAIN/gcc64/bin/aarch64-linux-android- \
        CROSS_COMPILE_COMPAT=$TOOLCHAIN/gcc32/bin/arm-linux-androideabi- \
        CROSS_COMPILE_ARM32=$TOOLCHAIN/gcc32/bin/arm-linux-androideabi- \
        CLANG_TRIPLE=aarch64-linux-gnu- \
        LD=ld.lld HOSTLD=ld.lld \
        KCFLAGS=-Wno-error \
        O=out"

    if [ "$SYSTEM" == "AOSP" ]; then
        if [ -f "aosp.sh" ]; then
            bash aosp.sh "$DEVICE"
        fi
    fi

    make $MAKE_ARGS -j$(nproc) "vendor/${DEVICE}_defconfig"

    if [ "$KSU" == "KernelSU" ]; then
        scripts/config --file out/.config -e KSU
        scripts/config --file out/.config -e KSU_MANUAL_HOOK
        scripts/config --file out/.config -e OVERLAY_FS_REDIRECT_DIR
        scripts/config --file out/.config -e OVERLAY_FS_INDEX
    fi
}

build_kernel() {
    echo "[*] Building kernel..."
    cd "$KERNEL_DIR"
    export PATH="$TOOLCHAIN/clang/bin:$PATH"

    MAKE_ARGS="ARCH=arm64 SUBARCH=arm64 LLVM=1 LLVM_IAS=1 \
        CROSS_COMPILE=$TOOLCHAIN/gcc64/bin/aarch64-linux-android- \
        CROSS_COMPILE_COMPAT=$TOOLCHAIN/gcc32/bin/arm-linux-androideabi- \
        CROSS_COMPILE_ARM32=$TOOLCHAIN/gcc32/bin/arm-linux-androideabi- \
        CLANG_TRIPLE=aarch64-linux-gnu- \
        LD=ld.lld HOSTLD=ld.lld \
        KCFLAGS=-Wno-error \
        O=out"

    if make $MAKE_ARGS -j$(nproc) 2>&1 | tee build.log; then
        echo "=========================================="
        echo "  Build successful!"
        echo "=========================================="
    else
        echo "=========================================="
        echo "  Build failed!"
        echo "=========================================="
        tail -n 100 build.log
        exit 1
    fi
}

package_zip() {
    echo "[*] Packaging AnyKernel3 zip..."
    cd "$WORKDIR"
    if [ -d "$AK3_DIR" ]; then
        rm -rf "$AK3_DIR"
    fi
    git clone --depth=1 https://github.com/osm0sis/AnyKernel3.git "$AK3_DIR"
    cd "$AK3_DIR"
    rm -rf .github README.md

    cp "$KERNEL_DIR/out/arch/arm64/boot/Image" ./

    COMMIT=$(git -C "$KERNEL_DIR" rev-parse --short=6 HEAD)
    DATE=$(date +%Y%m%d)
    ZIP="${DEVICE}_${SYSTEM}_${KSU}_${DATE}_${COMMIT}_${BUILD_TYPE}.zip"

    zip -r "$ZIP" .
    mv "$ZIP" "$WORKDIR/"

    echo "[*] Zip file: $WORKDIR/$ZIP"
}

main() {
    echo "[*] Device: $DEVICE"
    echo "[*] System: $SYSTEM"
    echo "[*] KernelSU: $KSU"
    echo "[*] Build type: $BUILD_TYPE"
    echo ""

    if [ ! -d "$WORKDIR/.ubuntu" ]; then
        read -p "Ubuntu proot not found. Set it up now? (y/n): " setup
        if [[ "$setup" =~ ^[Yy]$ ]]; then
            install_proot_ubuntu
        else
            echo "[!] Exiting."
            exit 1
        fi
    fi

    echo ""
    echo "=========================================="
    echo "  Building inside Ubuntu proot"
    echo "=========================================="
    echo ""

    proot-distro login ubuntu -- bash -c "
        set -e
        export WORKDIR=\"$WORKDIR\"
        export TOOLCHAIN=\"$TOOLCHAIN\"
        export KERNEL_DIR=\"$KERNEL_DIR\"
        export AK3_DIR=\"$AK3_DIR\"
        export DEVICE=\"$DEVICE\"
        export SYSTEM=\"$SYSTEM\"
        export KSU=\"$KSU\"
        export BUILD_TYPE=\"$BUILD_TYPE\"

        mkdir -p \"\$WORKDIR\"

        if [ ! -d \"\$TOOLCHAIN/clang\" ]; then
            download_toolchain
        fi

        if [ ! -d \"\$KERNEL_DIR/.git\" ]; then
            clone_kernel
        fi

        configure_kernel
        build_kernel
        package_zip
    "

    echo ""
    echo "[*] Done! Output: $WORKDIR"
}

main
