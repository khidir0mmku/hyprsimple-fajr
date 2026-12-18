#!/bin/bash
# Hyprsimple Fajr update script
# (Wrapper-compatible name; full logic still lives in hyprsimple-update.sh for now)

# Forward to the existing implementation while we finish the rename.
# This keeps behavior identical and avoids a risky full rewrite of the large script.
exec "$HOME/.local/bin/hyprsimple-update.sh" "$@"
