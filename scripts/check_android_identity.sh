#!/usr/bin/env bash
set -euo pipefail

case "$2" in
  dev) package=dev.ligtas.safetyfirst.dev; label='Safety First Dev' ;;
  release) package=dev.ligtas.safetyfirst; label='Safety First' ;;
  *) exit 1 ;;
esac

badging=$("$3" dump badging "$1")
manifest=$("$3" dump xmltree "$1" AndroidManifest.xml)
grep -Fq "package: name='$package'" <<< "$badging"
grep -Fq "application-label:'$label'" <<< "$badging"
grep -Fq "=\"/mobile/callback/$2\"" <<< "$manifest"
if [[ "$2" == release ]] && grep -q '^application-debuggable' <<< "$badging"; then
  echo '::error::Release APK is debuggable'
  exit 1
fi
echo "Verified $package ($label) and $2 callback"
