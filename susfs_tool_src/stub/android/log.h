/* Minimal stand-in for the NDK's <android/log.h>.
 * ksu_susfs only includes it; all output goes through printf(). */
#ifndef _STUB_ANDROID_LOG_H
#define _STUB_ANDROID_LOG_H

typedef enum android_LogPriority {
    ANDROID_LOG_UNKNOWN = 0,
    ANDROID_LOG_DEFAULT,
    ANDROID_LOG_VERBOSE,
    ANDROID_LOG_DEBUG,
    ANDROID_LOG_INFO,
    ANDROID_LOG_WARN,
    ANDROID_LOG_ERROR,
    ANDROID_LOG_FATAL,
    ANDROID_LOG_SILENT,
} android_LogPriority;

#endif
