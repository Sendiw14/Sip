#!/bin/sh
# Master prompt 2.8: point git at the repository's hooks.
cd "$(dirname "$0")/.." && git config core.hooksPath .githooks && chmod +x .githooks/* && echo "hooks installed: .githooks"
