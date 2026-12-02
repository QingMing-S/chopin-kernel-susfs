/* Build-time shim so upstream bionic-targeted code compiles against glibc.
 *
 * Upstream ksu_susfs is built with the NDK and therefore uses bionic spellings
 * that glibc does not have:
 *
 *   bionic  : sb->st_atime_nsec / sb->st_atimensec
 *   glibc   : sb->st_atim.tv_nsec
 *
 * Both bionic names are plain object-like macros in bionic's <sys/stat.h>, so
 * redefining them here keeps the source untouched and stays correct on either
 * libc (the __BIONIC__ guard means a real NDK build is unaffected).
 *
 * PATH_MAX lives in <limits.h>, which the source never includes; glibc only
 * exposes it from there, so pull it in and pin a fallback for the case where
 * the libc leaves it undefined.
 */
#ifndef SUSFS_BUILD_COMPAT_H
#define SUSFS_BUILD_COMPAT_H

#include <limits.h>
#include <time.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#ifndef __BIONIC__
#define st_atime_nsec st_atim.tv_nsec
#define st_mtime_nsec st_mtim.tv_nsec
#define st_ctime_nsec st_ctim.tv_nsec
#define st_atimensec   st_atim.tv_nsec
#define st_mtimensec   st_mtim.tv_nsec
#define st_ctimensec   st_ctim.tv_nsec
#endif

#endif /* SUSFS_BUILD_COMPAT_H */
