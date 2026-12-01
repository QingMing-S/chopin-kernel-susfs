#!/bin/sh
# Decisive probe v2 for the "Cannot use CONFIG_CC_STACKPROTECTOR_STRONG" failure.
#
# v1 was flawed: it ran before defconfig (so make had to bootstrap scripts/kconfig
# and hit a host-tool error) and used `tail -1`, which picked up make's own noise
# instead of the flag line. v2 runs defconfig first (same state as the real build),
# then asks kbuild itself for the answer.
#
#   $(call cc-option,$(stackp-flag))  -> the exact value prepare-compiler-check tests
#   $(KBUILD_CPPFLAGS) $(CC_OPTION_CFLAGS) -> the exact flag set the probe uses
#
# With those two we can replay the probe by hand with stderr visible.
set -u

K="${1:-$GITHUB_WORKSPACE/device_kernel}"
cd "$K" || exit 1

MK="CC=clang O=outp ARCH=arm64
CLANG_TRIPLE=aarch64-linux-gnu- LD=ld.lld STRIP=llvm-strip AS=llvm-as
AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump
CONFIG_NO_ERROR_ON_MISMATCH=y
CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi-"

# host toolchain presence (step 6 "Install GNU GCC" is skipped by GCC_GNU=false)
echo "=== hostcc: cc=$(command -v cc || echo MISSING) gcc=$(command -v gcc || echo MISSING) hostcc-env=${HOSTCC:-unset}"
echo "=== devnull: $(ls -l /dev/null 2>&1)"

mkdir -p /tmp/kp
# shellcheck disable=SC2086
make $MK chopin_user_defconfig >/tmp/kp_def.log 2>&1
echo "=== defconfig rc=$? (tail: $(tail -1 /tmp/kp_def.log))"

# shellcheck disable=SC2086
make $MK --eval 'pf: ; @echo "PROBE=[$(call cc-option,$(stackp-flag))]"; @echo "CCVAR=[$(CC)]"; @echo "FLAGS=$(KBUILD_CPPFLAGS) $(CC_OPTION_CFLAGS)"' pf \
  >/tmp/kp_out.txt 2>/tmp/kp_err.txt
echo "=== pf rc=$?"

grep '^PROBE=' /tmp/kp_out.txt || echo "=== PROBE line missing"
grep '^CCVAR=' /tmp/kp_out.txt || echo "=== CCVAR line missing"
FLAGS=$(grep '^FLAGS=' /tmp/kp_out.txt | sed 's/^FLAGS=//')
echo "=== FLAGS len=${#FLAGS}"
echo "$FLAGS" | head -c 2500
echo
echo "=== pf stderr: $(tail -3 /tmp/kp_err.txt | tr '\n' ' ')"

if [ -n "$FLAGS" ]; then
  echo "=== replay with kbuild flags (stderr visible):"
  # shellcheck disable=SC2086
  clang $FLAGS -fstack-protector-strong -c -x c /dev/null -o /tmp/kp/x.o >/tmp/kp_r.log 2>&1
  echo "rc=$?"
  head -10 /tmp/kp_r.log
fi

echo "=== outp/.config stackprot: $(grep -s 'CC_STACKPROTECTOR' outp/.config | tr '\n' ' ')"
