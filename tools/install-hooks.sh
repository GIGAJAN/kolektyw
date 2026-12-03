#!/bin/sh
# Turns on the privacy hooks for this clone (one time). Needs Node 18+.
cd "$(git rev-parse --show-toplevel)" || exit 1
chmod +x .githooks/pre-commit .githooks/pre-push
git config core.hooksPath .githooks
echo "✅ Privacy hooks are on: every commit and push is checked (docs/PRIVACY.md)."
