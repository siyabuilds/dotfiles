#!/usr/bin/env bash

set -u
set -o pipefail

SCRIPT_PATH=$0
while [ -L "$SCRIPT_PATH" ]; do
    LINK_DIR=$(cd -P -- "$(dirname -- "$SCRIPT_PATH")" 2>/dev/null && pwd -P) || {
        printf 'Error: unable to resolve the switcher location.\n' >&2
        exit 1
    }
    LINK_TARGET=$(readlink -- "$SCRIPT_PATH") || {
        printf 'Error: unable to read the switcher symlink.\n' >&2
        exit 1
    }
    case $LINK_TARGET in
        /*) SCRIPT_PATH=$LINK_TARGET ;;
        *) SCRIPT_PATH=$LINK_DIR/$LINK_TARGET ;;
    esac
done

SCRIPT_DIR=$(cd -P -- "$(dirname -- "$SCRIPT_PATH")" 2>/dev/null && pwd -P) || {
    printf 'Error: unable to find the starship theme directory.\n' >&2
    exit 1
}

if [ "${STARSHIP_CONFIG+x}" = x ]; then
    if [ -z "$STARSHIP_CONFIG" ]; then
        printf 'Error: STARSHIP_CONFIG is set but empty.\n' >&2
        exit 1
    fi
    CONFIG_PATH=$STARSHIP_CONFIG
else
    CONFIG_PATH=${HOME:?HOME must be set to locate the Starship configuration}/.config/starship.toml
fi

case $CONFIG_PATH in
    /*) ;;
    *) CONFIG_PATH=$PWD/$CONFIG_PATH ;;
esac

TMP_FILE=
THEME_LIST=
cleanup() {
    if [ -n "$THEME_LIST" ] && [ -f "$THEME_LIST" ]; then
        rm -f -- "$THEME_LIST"
    fi
    if [ -n "$TMP_FILE" ] && [ -f "$TMP_FILE" ]; then
        rm -f -- "$TMP_FILE"
    fi
}

handle_interrupt() {
    printf '\nCancelled. No changes were made.\n' >&2
    cleanup
    exit 130
}

trap handle_interrupt INT
trap 'cleanup; exit 1' TERM

if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "$TERM" != dumb ]; then
    COLOR_TITLE=$(printf '\033[1;36m')
    COLOR_OPTION=$(printf '\033[1;33m')
    COLOR_SUCCESS=$(printf '\033[1;32m')
    COLOR_ERROR=$(printf '\033[1;31m')
    COLOR_RESET=$(printf '\033[0m')
else
    COLOR_TITLE=
    COLOR_OPTION=
    COLOR_SUCCESS=
    COLOR_ERROR=
    COLOR_RESET=
fi

printf '%s╭──────────────────────────────────────╮%s\n' "$COLOR_TITLE" "$COLOR_RESET"
printf '%s│        STARSHIP THEME SWITCHER       │%s\n' "$COLOR_TITLE" "$COLOR_RESET"
printf '%s╰──────────────────────────────────────╯%s\n\n' "$COLOR_TITLE" "$COLOR_RESET"

THEME_LIST=$(mktemp "${TMPDIR:-/tmp}/starship-themes.XXXXXX") || {
    printf '%sError: could not create a temporary theme list.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
}

if ! find "$SCRIPT_DIR" -maxdepth 1 \( -type f -o -type l \) -name '*.toml' -print | LC_ALL=C sort > "$THEME_LIST"; then
    rm -f -- "$THEME_LIST"
    printf '%sError: could not scan the theme directory.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
fi

THEME_COUNT=$(awk 'END { print NR }' "$THEME_LIST")
if [ "$THEME_COUNT" -eq 0 ]; then
    rm -f -- "$THEME_LIST"
    printf '%sNo Starship themes were found in %s.%s\n' "$COLOR_ERROR" "$SCRIPT_DIR" "$COLOR_RESET" >&2
    exit 1
fi

printf 'Available themes:\n\n'
INDEX=0
while IFS= read -r THEME_FILE; do
    INDEX=$((INDEX + 1))
    THEME_NAME=${THEME_FILE##*/}
    THEME_NAME=${THEME_NAME%.toml}
    printf '%s[%d]%s %s\n' "$COLOR_OPTION" "$INDEX" "$COLOR_RESET" "$THEME_NAME"
done < "$THEME_LIST"
printf '\n'

while :; do
    printf 'Select a theme (1-%d): ' "$THEME_COUNT"
    IFS= read -r SELECTION || {
        rm -f -- "$THEME_LIST"
        printf '\n%sError: no selection was received.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
        exit 1
    }
    case $SELECTION in
        ''|*[!0-9]*)
            printf '%sPlease enter a number from 1 to %d.%s\n' "$COLOR_ERROR" "$THEME_COUNT" "$COLOR_RESET" >&2
            ;;
        *)
            while [ "${SELECTION#0}" != "$SELECTION" ]; do
                SELECTION=${SELECTION#0}
            done
            [ -n "$SELECTION" ] || SELECTION=0
            if [ "$SELECTION" = 0 ] || [ "${#SELECTION}" -gt "${#THEME_COUNT}" ] || [ "$SELECTION" -gt "$THEME_COUNT" ]; then
                printf '%sThat number is not an available theme. Choose 1 to %d.%s\n' "$COLOR_ERROR" "$THEME_COUNT" "$COLOR_RESET" >&2
            else
                break
            fi
            ;;
    esac
done

SELECTED_FILE=
INDEX=0
while IFS= read -r THEME_FILE; do
    INDEX=$((INDEX + 1))
    if [ "$INDEX" -eq "$SELECTION" ]; then
        SELECTED_FILE=$THEME_FILE
        break
    fi
done < "$THEME_LIST"
rm -f -- "$THEME_LIST"

if [ -z "$SELECTED_FILE" ] || [ ! -f "$SELECTED_FILE" ] || [ ! -r "$SELECTED_FILE" ]; then
    printf '%sError: the selected theme file is missing or unreadable.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
fi

THEME_NAME=${SELECTED_FILE##*/}
THEME_NAME=${THEME_NAME%.toml}

if command -v starship >/dev/null 2>&1; then
    if ! STARSHIP_CONFIG=$SELECTED_FILE starship print-config >/dev/null 2>&1; then
        printf '%sError: Starship could not parse the selected configuration (%s). No changes were made.%s\n' \
            "$COLOR_ERROR" "$THEME_NAME" "$COLOR_RESET" >&2
        exit 1
    fi
fi

LINK_COUNT=0
while [ -L "$CONFIG_PATH" ]; do
    LINK_COUNT=$((LINK_COUNT + 1))
    if [ "$LINK_COUNT" -gt 40 ]; then
        printf '%sError: too many symbolic links in the configuration path.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
        exit 1
    fi
    CONFIG_DIR=$(cd -P -- "$(dirname -- "$CONFIG_PATH")" 2>/dev/null && pwd -P) || {
        printf '%sError: the configuration symlink directory does not exist.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
        exit 1
    }
    LINK_TARGET=$(readlink -- "$CONFIG_PATH") || {
        printf '%sError: unable to read the configuration symlink.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
        exit 1
    }
    case $LINK_TARGET in
        /*) CONFIG_PATH=$LINK_TARGET ;;
        *) CONFIG_PATH=$CONFIG_DIR/$LINK_TARGET ;;
    esac
done

CONFIG_DIR=$(dirname -- "$CONFIG_PATH")
if ! mkdir -p -- "$CONFIG_DIR"; then
    printf '%sError: could not create configuration directory %s.%s\n' "$COLOR_ERROR" "$CONFIG_DIR" "$COLOR_RESET" >&2
    exit 1
fi
CONFIG_DIR=$(cd -P -- "$CONFIG_DIR" 2>/dev/null && pwd -P) || {
    printf '%sError: could not access configuration directory.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
}
CONFIG_PATH=$CONFIG_DIR/$(basename -- "$CONFIG_PATH")

if [ -e "$CONFIG_PATH" ] && [ ! -f "$CONFIG_PATH" ]; then
    printf '%sError: configuration path is not a regular file: %s.%s\n' "$COLOR_ERROR" "$CONFIG_PATH" "$COLOR_RESET" >&2
    exit 1
fi

if [ -e "$CONFIG_PATH" ]; then
    BACKUP_PATH=$CONFIG_PATH.bak.$(date '+%Y%m%d%H%M%S')
    BACKUP_SUFFIX=0
    while [ -e "$BACKUP_PATH" ]; do
        BACKUP_SUFFIX=$((BACKUP_SUFFIX + 1))
        BACKUP_PATH=$CONFIG_PATH.bak.$(date '+%Y%m%d%H%M%S').$BACKUP_SUFFIX
    done
    if ! cp -p -- "$CONFIG_PATH" "$BACKUP_PATH"; then
        printf '%sError: could not back up the existing configuration.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
        exit 1
    fi
fi

TMP_FILE=$(mktemp "$CONFIG_DIR/.starship-config.XXXXXX") || {
    printf '%sError: could not create a temporary configuration file.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
}
if ! cat -- "$SELECTED_FILE" > "$TMP_FILE"; then
    printf '%sError: could not prepare the selected theme.%s\n' "$COLOR_ERROR" "$COLOR_RESET" >&2
    exit 1
fi
if ! mv -f -- "$TMP_FILE" "$CONFIG_PATH"; then
    printf '%sError: could not install the selected configuration at %s.%s\n' "$COLOR_ERROR" "$CONFIG_PATH" "$COLOR_RESET" >&2
    exit 1
fi
TMP_FILE=

printf '\n%s✓ Successfully switched to %s!%s\n\n' "$COLOR_SUCCESS" "$THEME_NAME" "$COLOR_RESET"
printf 'Restart your shell or reload your configuration to see the changes.\n'
