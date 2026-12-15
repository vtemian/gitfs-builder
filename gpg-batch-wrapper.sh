#!/usr/bin/env bash
set -euo pipefail
if [[ ${GPG_PASSPHRASE:-} == *$'\n'* || ${GPG_PASSPHRASE:-} == *$'\r'* ]]; then
  echo "GPG_PASSPHRASE must be a single line" >&2
  exit 1
fi
exec gpg --batch --yes --no-tty --pinentry-mode loopback \
  --passphrase-fd 3 "$@" 3<<<"${GPG_PASSPHRASE:-}"
