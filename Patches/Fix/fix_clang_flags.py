#!/usr/bin/env python3
"""Disable the unconditional `-no-integrated-as` that Xiaomi's 4.14 Makefile
forces on clang builds.

Why: the vendor Makefile does, inside `ifeq ($(cc-name),clang)`:

    CLANG_FLAGS += -no-integrated-as
    KBUILD_CFLAGS += $(CLANG_FLAGS)
    KBUILD_AFLAGS += $(CLANG_FLAGS)

With an external assembler, clang hands it the endianness flag `-EL` (derived
from `-mlittle-endian`), and the aarch64 GNU `as` shipped in proton-clang
rejects it:

    clang-custom/bin/as: unrecognized option '-EL'
    clang-13: error: assembler command failed with exit code 1

Every `-c` invocation therefore fails, which makes *every* kbuild probe that
compiles a file (`cc-option`, `as-instr`, `try-run`) return empty. The first
option kbuild tests happens to be `-fstack-protector-strong`, so the build dies
with the misleading:

    Cannot use CONFIG_CC_STACKPROTECTOR_STRONG: -fstack-protector-strong
    not supported by compiler

clang's integrated AArch64 assembler handles plain `.inst`/`.rept` fine, so
dropping the external-assembler override is the correct fix. Idempotent.
"""

import os
import re
import sys

srctree = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.environ.get("GITHUB_WORKSPACE", "."), "device_kernel")
path = os.path.join(srctree, "Makefile")

if not os.path.isfile(path):
    print("fix_clang_flags: Makefile not found at %s" % path)
    sys.exit(1)

text = open(path, encoding="utf-8", errors="replace").read()
lines = text.splitlines(True)

pat = re.compile(r"^(\s*)CLANG_FLAGS\s*\+=\s*-no-integrated-as\s*$")
done = False
changed = False
out = []
for line in lines:
    if pat.match(line.rstrip("\n")):
        if done:
            out.append(line)
            continue
        indent = pat.match(line.rstrip("\n")).group(1)
        out.append(
            "%s# [chopin-kernel-susfs] dropped -no-integrated-as: external as in\n"
            "%s# proton-clang rejects '-EL', which broke every kbuild cc-option probe.\n"
            % (indent, indent))
        done = True
        changed = True
    else:
        out.append(line)

if not done:
    if "dropped -no-integrated-as" in text:
        print("fix_clang_flags: already patched")
        sys.exit(0)
    print("fix_clang_flags: no '-no-integrated-as' line found; nothing to do")
    sys.exit(0)

if changed:
    open(path, "w", encoding="utf-8", newline="\n").write("".join(out))
print("fix_clang_flags: -no-integrated-as removed from CLANG_FLAGS")
