#!/usr/bin/env bash
set -euo pipefail
exec gpg --batch --yes --no-tty --pinentry-mode loopback \
  --passphrase-fd 3 "$@" 3<<<"${GPG_PASSPHRASE:-}"
