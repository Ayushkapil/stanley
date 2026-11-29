#!/bin/sh
# Release builds only: hands Sentry the debug symbols it needs to turn a
# crash report's addresses into Stanley's function names and lines.
#
# Run by Xcode as the Stanley target's last build phase (project.yml), after
# the dSYM is made. It does two things:
#
# 1. Makes a dSYM for Sentry.framework, which ships without one. Sentry's
#    package is a static library with no debug information, and Xcode embeds
#    it as a framework of its own, so every archive said "Upload Symbols
#    Failed" for it. `dsymutil` on the embedded binary gives a dSYM with the
#    same UUID: App Store Connect stops warning. It has no symbols in it,
#    because there are none to be had, so Sentry's own frames in a report
#    stay addresses; Stanley's frames are what matter and come from step 2.
#
# 2. Uploads every dSYM in the build to Sentry with sentry-cli, with the
#    source around each frame (--include-sources).
#
# The auth token is never in this repo. sentry-cli finds it on its own in
# SENTRY_AUTH_TOKEN, in ~/.sentryclirc, or in ios/.sentryclirc (gitignored).
# Without one, or without sentry-cli, the upload is skipped with a warning
# and the build goes on: a build should never fail for want of symbols.
# The org and project are the SENTRY_ORG and SENTRY_PROJECT build settings.

set -u

if [ "${CONFIGURATION:-}" != "Release" ]; then
    exit 0
fi

dsyms="${DWARF_DSYM_FOLDER_PATH:?}"

# 1. Sentry.framework's dSYM.
sentry_bin="${TARGET_BUILD_DIR:?}/${FRAMEWORKS_FOLDER_PATH:?}/Sentry.framework/Sentry"
if [ -f "$sentry_bin" ]; then
    rm -rf "$dsyms/Sentry.framework.dSYM"
    if xcrun dsymutil "$sentry_bin" -o "$dsyms/Sentry.framework.dSYM" 2>/dev/null; then
        echo "Made Sentry.framework.dSYM ($(xcrun dwarfdump --uuid "$sentry_bin" | awk '{print $2}' | tr '\n' ' '))"
    else
        echo "warning: couldn't make Sentry.framework.dSYM; the archive will warn that its symbols are missing"
    fi
fi

# 2. The upload.
cli=""
for candidate in "$(command -v sentry-cli 2>/dev/null)" /opt/homebrew/bin/sentry-cli /usr/local/bin/sentry-cli; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
        cli="$candidate"
        break
    fi
done
if [ -z "$cli" ]; then
    echo "warning: sentry-cli isn't installed, so this build's debug symbols weren't sent to Sentry; its crash reports will show addresses, not names"
    exit 0
fi
if [ -z "${SENTRY_ORG:-}" ] || [ -z "${SENTRY_PROJECT:-}" ]; then
    echo "warning: SENTRY_ORG or SENTRY_PROJECT isn't set in project.yml; debug symbols not sent"
    exit 0
fi

# sentry-cli looks for .sentryclirc in the folder it runs in and those above
# it, then in the home folder. PROJECT_DIR is ios/.
cd "${PROJECT_DIR:?}" || exit 0
export SENTRY_ORG SENTRY_PROJECT
if [ -z "${SENTRY_AUTH_TOKEN:-}" ] && [ ! -f "$HOME/.sentryclirc" ] && [ ! -f "$PROJECT_DIR/.sentryclirc" ]; then
    echo "warning: no Sentry auth token (SENTRY_AUTH_TOKEN, ~/.sentryclirc or ios/.sentryclirc), so this build's debug symbols weren't sent to Sentry"
    exit 0
fi

if "$cli" debug-files upload --include-sources "$dsyms"; then
    echo "Sent this build's debug symbols to Sentry"
else
    echo "warning: sentry-cli couldn't send this build's debug symbols; send them later with: sentry-cli debug-files upload --include-sources <the archive's dSYMs folder>"
fi
exit 0
