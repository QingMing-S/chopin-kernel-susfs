#!/usr/bin/env python3
"""Neutralise clang driver flags that push Xiaomi's 4.14 kernel onto an
external GNU assembler, and force clang's integrated assembler instead.

1) The vendor Makefile does, inside `ifeq ($(cc-name),clang)`:

       CLANG_FLAGS += -no-integrated-as
       KBUILD_CFLAGS += $(CLANG_FLAGS)
       KBUILD_AFLAGS += $(CLANG_FLAGS)

   With an external assembler, clang hands it the endianness flag `-EL`
   (derived from `-mlittle-endian`), and the aarch64 GNU `as` shipped in
   proton-clang rejects it:

       clang-custom/bin/as: unrecognized option '-EL'

   Every `-c` invocation then fails, which makes *every* kbuild probe that
   compiles a file (`cc-option`, `as-instr`, `try-run`) return empty. The first
   option kbuild tests happens to be `-fstack-protector-strong`, so the build
   dies with the misleading:

       Cannot use CONFIG_CC_STACKPROTECTOR_STRONG: -fstack-protector-strong
       not supported by compiler

2) After dropping the flag, a few arch files still reached GNU as (a/kernels
   rule mix) where 4.14-era assembly trips it. Pin `-integrated-as` explicitly
   so every clang invocation assembles in-process. Idempotent.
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

DROP = re.compile(r"^(\s*)CLANG_FLAGS\s*\+=\s*-no-integrated-as\s*$")
AFLAGS = re.compile(r"^\s*KBUILD_AFLAGS\s*\+=\s*\$\(CLANG_FLAGS\)\s*$")

did_drop = "dropped -no-integrated-as" in text
did_force = ("KBUILD_CFLAGS += -integrated-as" in text)

if did_drop and did_force:
    print("fix_clang_flags: already patched")
    sys.exit(0)

out = []
dropped = False
forced = False
for line in lines:
    s = line.rstrip("\n")

    if not dropped and DROP.match(s):
        indent = DROP.match(s).group(1)
        out.append(
            "%s# [chopin-kernel-susfs] dropped -no-integrated-as: external as in\n"
            "%s# proton-clang rejects '-EL', which broke every kbuild cc-option probe.\n"
            % (indent, indent))
        dropped = True
        continue

    out.append(line)

    if not forced and AFLAGS.match(s):
        out.append("KBUILD_CFLAGS += -integrated-as\n")
        out.append("KBUILD_AFLAGS += -integrated-as\n")
        forced = True

if not dropped and not did_drop:
    print("fix_clang_flags: no '-no-integrated-as' line found (continuing)")
if not forced and not did_force:
    print("fix_clang_flags: KBUILD_AFLAGS += $(CLANG_FLAGS) not found (continuing)")

open(path, "w", encoding="utf-8", newline="\n").write("".join(out))
print("fix_clang_flags: -no-integrated-as removed=%s, -integrated-as forced=%s"
      % (dropped or did_drop, forced or did_force))
