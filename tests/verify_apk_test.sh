#!/usr/bin/env bash
# Exercise the certificate policy with synthetic apksigner output.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEV_CERT RELEASE_CERT
DEV_CERT=$(printf 'ab%.0s' {1..32})
RELEASE_CERT=$(printf 'cd%.0s' {1..32})
fake_signer() {
  [[ "$1" == verify && "$2" == --print-certs ]] || return 1
  local digest=$DEV_CERT
  if [[ "$3" == release.apk ]]; then digest=$RELEASE_CERT; fi
  echo "Signer #1 certificate SHA-256 digest: $digest"
  case "$3" in
    bad.apk) return 1 ;;
    multi.apk) echo "Signer #2 certificate SHA-256 digest: $RELEASE_CERT" ;;
  esac
}
export -f fake_signer
reject() {
  if bash scripts/verify_apk.sh fake_signer "$@" >/dev/null 2>&1; then
    echo "Unexpected acceptance: $*" >&2
    exit 1
  fi
}
bash scripts/verify_apk.sh fake_signer dev.apk dev
bash scripts/verify_apk.sh fake_signer release.apk release
reject dev.apk release
reject dev.apk unknown
reject multi.apk dev
reject bad.apk dev
DEV_CERT='' reject dev.apk dev
DEV_CERT=invalid reject dev.apk dev
echo 'Certificate policy checks passed'
