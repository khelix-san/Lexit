#!/usr/bin/env bash
#
# Lexit - debloat Amazon Alexa tablets and remove lock screen ads via ADB. No root needed.
# macOS / Linux version of Lexit.ps1. Same packages, same options.
#
# Tested on the Alexa Tablet 8 (2026). Other Alexa tablets running Android with Google Play
# will probably work but are untested. Not for old Fire OS tablets or non-Amazon devices.
#
# Usage:
#   ./lexit.sh              run the cleanup
#   ./lexit.sh --extra      also disable optional extras (Kindle leftovers, Miracast, Appstore)
#   ./lexit.sh --dry-run    print the commands without running them
#   ./lexit.sh --revert     undo everything
#   ./lexit.sh --serial X   target a specific device (serial or IP:port)
#   ./lexit.sh --version    print the version
#
# Compatible with the bash 3.2 that ships with macOS.

set -u

# ---------------------------------------------------------------- package lists

# Uninstalled for the active user (the APK stays on the system, restorable).
UNINSTALL_PACKAGES=(
    com.amazon.tahoe                        # Amazon Kids
    com.amazon.tahoe.grownups               # Amazon Kids parent dashboard
    com.amazon.cloud9.kids                  # Kids browser
    com.amazon.cloud9                       # Silk browser
    com.amazon.mp3                          # Amazon Music
    com.amazon.avod                         # Prime Video
    com.amazon.clouddrive.photos            # Amazon Photos
    com.amazon.dags.tableteducation         # Tips / tutorials
    com.amazon.csapp                        # Customer service app
    com.amazon.alexa.calendar.app           # Alexa calendar
    com.amazon.kindle                       # Kindle
    com.audible.application.kindle          # Audible
    com.google.android.apps.youtube.kids    # YouTube Kids
    com.google.android.apps.youtube.music   # YouTube Music
    com.google.android.apps.tachyon         # Google Meet
)

# Disabled for the active user.
DISABLE_PACKAGES=(
    com.amazon.kindle.kso                   # Special offers (ads)
    com.amazon.adidmanager                  # Amazon advertising ID
    com.amazon.client.metrics               # Telemetry
    com.amazon.metrics                      # Telemetry
    com.amazon.device.logmanager            # Log upload
    com.amazon.tablet.chameleon             # Fire OS -> Play migration tool
)

# Disabled for system user 0 (runs in the background even if you never use it).
DISABLE_PACKAGES_USER0=(
    com.amazon.client.metrics
)

# Only with --extra.
EXTRA_DISABLE_PACKAGES=(
    com.amazon.ods.kindleconnect            # Kindle leftover
    com.amazon.kindle.magpie                # Kindle leftover
    com.amazon.miracast.source              # Screen mirroring to TV
    com.amazon.venezia                      # Amazon Appstore
)

# Only if Gboard is the default keyboard.
AMAZON_KEYBOARD=com.amazon.firekeyboard
GBOARD_IME_PREFIX=com.google.android.inputmethod.latin/

# Global settings that control lock screen ads (value 0 = ads off, 1 = default).
AD_SETTINGS=(
    LOCKSCREEN_AD_ENABLED
    com.amazon.systemui.kso.mode
)

# ---------------------------------------------------------------- arguments

LEXIT_VERSION="0.3.0"

REVERT=0; EXTRA=0; DRYRUN=0; SERIAL=""

while [ $# -gt 0 ]; do
    case "$1" in
        --revert)  REVERT=1 ;;
        --extra)   EXTRA=1 ;;
        --dry-run) DRYRUN=1 ;;
        --serial)  shift; SERIAL="${1:-}" ;;
        --version) echo "Lexit $LEXIT_VERSION"; exit 0 ;;
        -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (see --help)"; exit 1 ;;
    esac
    shift
done

# ---------------------------------------------------------------- helpers

if [ -t 1 ]; then
    C_OK=$'\033[32m'; C_SKIP=$'\033[33m'; C_FAIL=$'\033[31m'; C_HEAD=$'\033[36m'; C_DIM=$'\033[90m'; C_OFF=$'\033[0m'
else
    C_OK=""; C_SKIP=""; C_FAIL=""; C_HEAD=""; C_DIM=""; C_OFF=""
fi

OK=0; SKIPPED=0; FAILED=0

adb_cmd() {
    if [ -n "$SERIAL" ]; then adb -s "$SERIAL" "$@"; else adb "$@"; fi
}

# Changes something: skipped in dry-run.
run_adb() {
    if [ "$DRYRUN" -eq 1 ]; then
        echo "  ${C_DIM}[dry-run] adb ${SERIAL:+-s $SERIAL }$*${C_OFF}" >&2
        echo "Success"
        return
    fi
    adb_cmd "$@" 2>&1 | tr -d '\r'
}

# Read-only query: always runs.
get_adb() {
    adb_cmd "$@" 2>/dev/null | tr -d '\r' | sed -e 's/[[:space:]]*$//'
}

head_line() { printf '\n%s-- %s%s\n' "$C_HEAD" "$1" "$C_OFF"; }

# result <package> <output> <ok-regex> <skip-regex>
result() {
    if echo "$2" | grep -Eq "$3"; then
        echo "  ${C_OK}[OK]${C_OFF}   $1"; OK=$((OK + 1))
    elif echo "$2" | grep -Eq "$4"; then
        echo "  ${C_SKIP}[SKIP]${C_OFF} $1  ($2)"; SKIPPED=$((SKIPPED + 1))
    else
        echo "  ${C_FAIL}[FAIL]${C_OFF} $1  ($2)"; FAILED=$((FAILED + 1))
    fi
}

uninstall_pkg() { result "$1" "$(run_adb shell pm uninstall --user "$2" "$1")" 'Success' 'not installed|Unknown package'; }
restore_pkg()   { result "$1" "$(run_adb shell cmd package install-existing --user "$2" "$1")" 'installed for user|Success' "doesn't exist|not found|Unknown package"; }
disable_pkg()   { result "$1" "$(run_adb shell pm disable-user --user "$2" "$1")" 'disabled-user|Success' 'Unknown package|not found'; }
enable_pkg()    { result "$1" "$(run_adb shell pm enable --user "$2" "$1")" 'new state: enabled|Success' 'Unknown package|not found'; }

# ---------------------------------------------------------------- pre-flight

echo
echo "${C_HEAD}=== Lexit $LEXIT_VERSION - Alexa tablet cleanup ===${C_OFF}"
echo "${C_DIM}Not affiliated with Amazon. Use at your own risk - see the Legal notice in README.md.${C_OFF}"
[ "$DRYRUN" -eq 1 ] && echo "${C_SKIP}Dry run: nothing will be changed.${C_OFF}"

if ! command -v adb >/dev/null 2>&1; then
    echo "${C_FAIL}adb was not found. Install it first:${C_OFF}"
    echo "  macOS:          brew install --cask android-platform-tools"
    echo "  Debian/Ubuntu:  sudo apt install adb"
    echo "  Fedora:         sudo dnf install android-tools"
    echo "  Arch:           sudo pacman -S android-tools"
    exit 1
fi

DEVICES=$(adb devices 2>/dev/null | tr -d '\r' | tail -n +2 | grep -v '^[[:space:]]*$')
READY=$(echo "$DEVICES" | grep -E $'\tdevice$' || true)
READY_COUNT=$(printf '%s' "$READY" | grep -c . || true)

if echo "$DEVICES" | grep -q unauthorized; then
    echo "${C_FAIL}The tablet is connected but NOT authorized. Accept the \"Allow USB debugging\" prompt on the tablet (tick \"Always allow\") and run the script again.${C_OFF}"
    exit 1
fi
if [ "$READY_COUNT" -eq 0 ]; then
    echo "${C_FAIL}No device found. Check the cable / wireless connection and run \"adb devices\".${C_OFF}"
    exit 1
fi
if [ "$READY_COUNT" -gt 1 ] && [ -z "$SERIAL" ]; then
    echo "${C_FAIL}More than one device is connected. Unplug one, or pass --serial <serial or IP:port>:${C_OFF}"
    echo "$READY" | sed 's/^/  /'
    exit 1
fi

MODEL=$(get_adb shell getprop ro.product.model)
USER_ID=$(get_adb shell am get-current-user)
if ! echo "$USER_ID" | grep -Eq '^[0-9]+$'; then
    echo "${C_FAIL}Could not read the active user ($USER_ID).${C_OFF}"
    exit 1
fi
echo "Device: $MODEL    Active user: $USER_ID"

if ! echo "$MODEL" | grep -Eq 'Alexa|Tablet|KF'; then
    echo "${C_SKIP}Warning: this does not look like an Amazon Alexa tablet ($MODEL). Lexit only targets Amazon packages.${C_OFF}"
    printf 'Continue anyway? (y/N) '
    read -r ANSWER
    [ "$ANSWER" = "y" ] || exit 1
fi

# ---------------------------------------------------------------- revert / cleanup

if [ "$REVERT" -eq 1 ]; then
    head_line "Restoring uninstalled apps"
    for p in "${UNINSTALL_PACKAGES[@]}"; do restore_pkg "$p" "$USER_ID"; done

    head_line "Re-enabling packages"
    for p in "${DISABLE_PACKAGES[@]}" "${EXTRA_DISABLE_PACKAGES[@]}" "$AMAZON_KEYBOARD"; do enable_pkg "$p" "$USER_ID"; done
    for p in "${DISABLE_PACKAGES_USER0[@]}"; do enable_pkg "$p" 0; done

    head_line "Restoring lock screen ad settings"
    for k in "${AD_SETTINGS[@]}"; do
        run_adb shell settings put global "$k" 1 >/dev/null
        echo "  ${C_OK}[OK]${C_OFF}   $k = 1"; OK=$((OK + 1))
    done
else
    head_line "Uninstalling apps for user $USER_ID"
    for p in "${UNINSTALL_PACKAGES[@]}"; do uninstall_pkg "$p" "$USER_ID"; done

    head_line "Disabling Amazon services for user $USER_ID"
    for p in "${DISABLE_PACKAGES[@]}"; do disable_pkg "$p" "$USER_ID"; done

    head_line "Disabling telemetry for system user 0"
    for p in "${DISABLE_PACKAGES_USER0[@]}"; do disable_pkg "$p" 0; done

    if [ "$EXTRA" -eq 1 ]; then
        head_line "Extra: disabling optional packages"
        for p in "${EXTRA_DISABLE_PACKAGES[@]}"; do disable_pkg "$p" "$USER_ID"; done
    fi

    head_line "Turning off lock screen ads"
    for k in "${AD_SETTINGS[@]}"; do
        run_adb shell settings put global "$k" 0 >/dev/null
        if [ "$DRYRUN" -eq 1 ]; then NOW=0; else NOW=$(get_adb shell settings get global "$k"); fi
        if [ "$NOW" = "0" ]; then
            echo "  ${C_OK}[OK]${C_OFF}   $k = $NOW"; OK=$((OK + 1))
        else
            echo "  ${C_FAIL}[FAIL]${C_OFF} $k = $NOW"; FAILED=$((FAILED + 1))
        fi
    done

    head_line "Amazon keyboard"
    IME=$(get_adb shell settings get --user "$USER_ID" secure default_input_method)
    case "$IME" in
        "$GBOARD_IME_PREFIX"*) disable_pkg "$AMAZON_KEYBOARD" "$USER_ID" ;;
        *)
            if [ "$DRYRUN" -eq 1 ]; then
                disable_pkg "$AMAZON_KEYBOARD" "$USER_ID"
            else
                echo "  ${C_SKIP}[SKIP]${C_OFF} Gboard is not the default keyboard (current: $IME)."
                echo "         Install Gboard, set it as default, then run the script again."
                SKIPPED=$((SKIPPED + 1))
            fi
            ;;
    esac
fi

# ---------------------------------------------------------------- summary

echo
echo "${C_HEAD}Done.  OK: $OK   Skipped: $SKIPPED   Failed: $FAILED${C_OFF}"
echo "Skipped usually means the app was already removed or does not exist on this firmware."

if [ "$DRYRUN" -eq 0 ]; then
    printf '\nReboot the tablet now? (Y/n) '
    read -r REBOOT
    if [ "$REBOOT" != "n" ]; then
        run_adb reboot >/dev/null
        echo 'Rebooting. If you were connected over Wi-Fi, reconnect with "adb connect IP:PORT" (the port changes after a reboot).'
    fi
fi
