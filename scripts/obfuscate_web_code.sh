#!/bin/bash

# SPDX-License-Identifier: Apache-2.0

#
# Copyright (c) 2026 Man Hung-Coeng <udc577@126.com>
# All rights reserved.
#

usage()
{
    printf "\n$(basename $0) - Obfuscate web code\n"
    printf "\nUSAGE: [LCS_CACHE_DIR=<dir>] $(basename $0) [OPTIONS ...] <src> <dest>\n"
    printf "  -h, --help     Show this help message.\n"
    printf "  -v, --version  Show version info.\n"
    printf "\nEXAMPLES:\n"
    printf "  1. $(basename $0) plain.html obfuscated.html\n"
    printf "  2. $(basename $0) plain.html ~/obfuscated.html\n"
    printf "  3. LCS_CACHE_DIR=/dev/shm $(basename $0) plain.html obfuscated.html\n"
    printf "\nNOTES:\n"
    printf "  1. HTML, JavaScript and CSS must be in a single file.\n"
    printf "  2. JavaScript must be surrounded by one and only one <script>-</script> pair.\n"
    printf "\n"
}

version()
{
    grep "^# >>> V[0-9.]\+[ ]*|" "$0" | tail -n 1 | sed 's/.*\(V[0-9.]\+[ ]*|[0-9-]\+\),.*/\1/'
}

printW()
{
    printf "\e[0;33m$*\e[0m\n" >&2
}

printE()
{
    printf "\e[0;31m$*\e[0m\n" >&2
}

eexit()
{
    [ $# -gt 0 ] && printE "$*"
    exit 1
}

DATETIME_CMD="date +%Y-%m-%d_%H:%M:%S.%N"

handle_sigINT()
{
    printW "$(${DATETIME_CMD}): $(basename $0): Script was interrupted."
    exit 1
}

handle_sigQUIT()
{
    printW "$(${DATETIME_CMD}): $(basename $0): Script quit."
    exit 1
}

SIGNAL_ITEMS=(INT QUIT)
for i in ${SIGNAL_ITEMS[@]}
do
    trap "handle_sig${i}" ${i}
done

for i in "$@"
do
    if [ "${i}" = "-h" ] || [ "${i}" = "--help" ]; then
        usage
        exit 0
    elif [ "${i}" = "-v" ] || [ "${i}" = "--version" ]; then
        version
        exit 0
    else
        continue
    fi
done

if [ $# -lt 1 ] || [ ! -e "$1" ]; then
    eexit "*** Source file not specified, or non-existent!\nRun with -h to see the usage first."
fi

if [ $# -lt 2 ] || [ -z "$2" ]; then
    eexit "*** Destination file not specified, or empty!\nRun with -h to see the usage first."
fi

[ -n "${LCS_CACHE_DIR}" ] || LCS_CACHE_DIR=/tmp
CONFIG_FILE="${LCS_CACHE_DIR}/lcs-obfuscator-config.json"
MD5SUM=$(md5sum "$1" | awk '{ print $1 }')
CACHE_PLAIN_JS_FILE="${LCS_CACHE_DIR}/plain_js_${MD5SUM}.js"
CACHE_OBFUSCATED_JS_FILE="${LCS_CACHE_DIR}/obfuscated_js_${MD5SUM}.js"
CACHE_HTML_FILE="${LCS_CACHE_DIR}/${MD5SUM}_$(basename "$1")"

(
    printf '{\n'
    printf '\t"compact": true,\n'
    printf '\t"controlFlowFlattening": true,\n'
    printf '\t"controlFlowFlatteningThreshold": 0.75,\n'
    printf '\t"deadCodeInjection": true,\n'
    printf '\t"deadCodeInjectionThreshold": 0.4,\n'
    printf '\t"stringArray": true,\n'
    printf '\t"stringArrayEncoding": ["rc4"],\n'
    printf '\t"stringArrayThreshold": 0.75,\n'
    printf '\t"rotateStringArray": true,\n'
    printf '\t"shuffleStringArray": true,\n'
    printf '\t"splitStrings": true,\n'
    printf '\t"transformObjectKeys": true,\n'
    printf '\t"disableConsoleOutput": true\n'
    printf '}\n\n'
) > "${CONFIG_FILE}"

sed -n '/<script>/,/<\/script>/{
    /<script>/d
    /<\/script>/d
    p
}' "$1" > "${CACHE_PLAIN_JS_FILE}"

# sudo npm install -g javascript-obfuscator
javascript-obfuscator "${CACHE_PLAIN_JS_FILE}" --config "${CONFIG_FILE}" --output "${CACHE_OBFUSCATED_JS_FILE}" \
    || exit 1

sed -n '1,/<script>/p' "$1" > "${CACHE_HTML_FILE}"
cat "${CACHE_OBFUSCATED_JS_FILE}" >> "${CACHE_HTML_FILE}"
sed -n '/<\/script>/,$p' "$1" >> "${CACHE_HTML_FILE}"

# sudo npm install -g html-minifier-terser
html-minifier-terser "${CACHE_HTML_FILE}" -o "$2" \
  --collapse-whitespace \
  --remove-comments \
  --minify-css true \
  --minify-js true \
  --case-sensitive

rm "${CONFIG_FILE}" "${CACHE_PLAIN_JS_FILE}" "${CACHE_OBFUSCATED_JS_FILE}" "${CACHE_HTML_FILE}"

#
# ================
#   CHANGE LOG
# ================
#
# >>> V1.0.0|2026-12-06, Man Hung-Coeng <udc577@126.com>:
#   01. Initial commit.
#

