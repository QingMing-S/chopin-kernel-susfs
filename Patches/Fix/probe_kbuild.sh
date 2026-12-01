#!/bin/sh
# Decisive probe for the "Cannot use CONFIG_CC_STACKPROTECTOR_STRONG" failure.
#
# kbuild's cc-option test runs:
#   $(CC) $(KBUILD_CPPFLAGS) $(CC_OPTION_CFLAGS) <flag> -c -x c /dev/null -o $TMP
# with output discarded. CC_OPTION_CFLAGS is the WHOLE KBUILD_CFLAGS, so a single
# flag that clang-13 rejects makes every probe fail, and the blame lands on the
# first option kbuild happens to test (-fstack-protector-strong).
#
# This script prints the resolved flag set and re-runs the probe with stderr visible.
set -u

K="${1:-$GITHUB_WORKSPACE/device_kernel}"
cd "$K" || exit 1

T=/tmp/kcflags.txt
make CC="clang" O=out ARCH=arm64 \
  CLANG_TRIPLE=aarch64-linux-gnu- \
  LD=ld.lld STRIP=llvm-strip AS=llvm-as AR=llvm-ar NM=llvm-nm \
  OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump CONFIG_NO_ERROR_ON_MISMATCH=y \
  CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
  --eval 'pf: ; @echo "$(KBUILD_CPPFLAGS) $(CC_OPTION_CFLAGS)"' pf \
  >"$T" 2>/tmp/kcflags.err

echo "=== make-probe rc=$?"
echo "=== kbflags:"
tail -1 "$T" | head -c 3000
echo
echo "=== kbflags-err:"
tail -3 /tmp/kcflags.err
echo

FLAGS=$(tail -1 "$T")
if [ -z "$FLAGS" ]; then
  echo "=== empty flag set, skipping direct probe"
  exit 0
fi

echo "=== direct probe (stderr visible):"
# shellcheck disable=SC2086
clang $FLAGS -fstack-protector-strong -c -x c /dev/null -o /tmp/kp.o >/tmp/kp.log 2>&1
echo "rc=$?"
head -8 /tmp/kp.log

echo "=== probe without kbflags:"
clang -fstack-protector-strong -c -x c /dev/null -o /tmp/kp2.o >/tmp/kp2.log 2>&1
echo "rc=$?"
head -3 /tmp/kp2.log
