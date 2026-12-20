#!/bin/zsh
# Take a screenshot.
#   mac-shot.sh [out.jpg]  - write a downscaled JPEG to out.jpg (for the watch)
#   MACSHOT_PHOTOS=1       - also import into the Photos album, keep only the newest KEEP items
set -euo pipefail

ALBUM="${MACSHOT_ALBUM:-Mac}"
KEEP="${MACSHOT_KEEP:-25}"
PHOTOS="${MACSHOT_PHOTOS:-0}"
MAX_SIDE="${MACSHOT_MAX_SIDE:-1600}"
OUT="${1:-}"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
file="$tmpdir/mac-$(date +%Y%m%d-%H%M%S).png"

# -x: no sound, -C: include cursor
/usr/sbin/screencapture -x -C "$file"

if [[ -n "$OUT" ]]; then
    /usr/bin/sips -s format jpeg -s formatOptions 70 -Z "$MAX_SIDE" "$file" --out "$OUT" >/dev/null
fi

[[ "$PHOTOS" == "1" ]] || exit 0

/usr/bin/osascript - "$file" "$ALBUM" "$KEEP" <<'APPLESCRIPT'
on run argv
    set filePath to item 1 of argv
    set albumName to item 2 of argv
    set keepCount to (item 3 of argv) as integer

    tell application "Photos"
        if not (exists album albumName) then error "Album not found: " & albumName
        set targetAlbum to album albumName
        import {POSIX file filePath as alias} into targetAlbum skip check duplicates true

        set allItems to media items of targetAlbum
        set total to count of allItems
        if total ≤ keepCount then return "ok: " & total & " items"

        -- collect (date, id) pairs and sort oldest first
        set pairs to {}
        repeat with mi in allItems
            set end of pairs to {date of mi, id of mi}
        end repeat
    end tell

    set pairs to my sortByDate(pairs)
    set toDelete to {}
    repeat with i from 1 to (total - keepCount)
        set end of toDelete to item 2 of (item i of pairs)
    end repeat

    return "ok: " & my deleteItems(toDelete)
end run

on sortByDate(lst)
    -- simple insertion sort, list is small
    set n to count of lst
    repeat with i from 2 to n
        set cur to item i of lst
        set j to i - 1
        repeat while j ≥ 1
            if (item 1 of (item j of lst)) > (item 1 of cur) then
                set item (j + 1) of lst to item j of lst
                set j to j - 1
            else
                exit repeat
            end if
        end repeat
        set item (j + 1) of lst to cur
    end repeat
    return lst
end sortByDate

on deleteItems(idList)
    -- Photos has no AppleScript delete for media items: select them and press Cmd+Delete.
    repeat with mid in idList
        tell application "Photos"
            reopen -- makes sure a window exists
            activate
            spotlight media item id (mid as text)
        end tell
        delay 1.5
        -- Safety: keystrokes go to the frontmost app, so send them only to Photos with a window.
        if not my photosReady() then return "skipped: Photos is not frontmost"
        tell application "System Events" to key code 51 using command down -- Cmd+Delete
        delay 1
        tell application "System Events"
            tell process "Photos"
                -- confirm only if a delete sheet/dialog actually appeared in Photos
                if (count of sheets of window 1) > 0 then
                    keystroke return
                else if (count of windows) > 1 and (subrole of window 1) is "AXDialog" then
                    keystroke return
                end if
            end tell
        end tell
        delay 1
    end repeat
    return "deleted " & (count of idList)
end deleteItems

on photosReady()
    tell application "System Events"
        set frontName to name of first application process whose frontmost is true
        if frontName is not "Photos" then return false
        return (count of windows of process "Photos") > 0
    end tell
end photosReady
APPLESCRIPT
