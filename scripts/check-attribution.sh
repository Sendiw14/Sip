#!/bin/sh
# Master prompt 2.8: run before every Gate. Fails when any commit message carries AI attribution.
cd "$(dirname "$0")/.."
if git log --format=%B | grep -Eiq '^co-authored-by:|generated with claude code|noreply@anthropic\.com|claude\.ai/code'; then
    echo "attribution found in git log" >&2; exit 1
fi
authors=$(git log --format='%an|%cn' | sort -u)
echo "authors and committers: $authors"
echo "check-attribution: clean"
