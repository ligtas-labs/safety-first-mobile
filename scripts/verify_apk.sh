#!/usr/bin/env bash
set -euo pipefail

case "$3" in
  dev) expected="${DEV_CERT:?Set ANDROID_CERT_SHA256}" ;;
  release) expected="${RELEASE_CERT:?Set ANDROID_RELEASE_CERT_SHA256}" ;;
  *) exit 1 ;;
esac
expected="${expected//:/}"
[[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] || { echo '::error::Invalid certificate fingerprint'; exit 1; }

report=$("$1" verify --print-certs "$2")
actual=$(sed -nE 's/^Signer #[0-9]+ certificate SHA-256 digest: //p' <<< "$report")
if [[ "${actual,,}" != "${expected,,}" ]]; then
  echo '::error::Expected exactly one approved APK signer for this mode'
  exit 1
fi
echo "Verified $3 APK certificate SHA-256: $actual"
