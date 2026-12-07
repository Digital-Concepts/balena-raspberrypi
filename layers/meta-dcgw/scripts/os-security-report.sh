#!/bin/bash
# Bundle one machine's balenaOS build security data and upload it to security-apparatus.
# Run right after `bitbake balena-image` for that machine: cyclonedx-export is per build.
#   os-security-report.sh <build dir> <machine>
# Env: SECURITY_URL, SECURITY_TOKEN_FILE (only without the admin nginx, which injects it),
#      TRIVY_IMAGE, GRYPE_IMAGE.
set -euo pipefail

BUILD=$(realpath "${1:?build dir}")
MACHINE=${2:?machine}
URL=${SECURITY_URL:-https://admin.digital-concepts.eu/security-ingest}
AUTH=()
[ -n "${SECURITY_TOKEN_FILE:-}" ] && AUTH=(-H "Authorization: Bearer $(cat "$SECURITY_TOKEN_FILE")")
TRIVY_IMAGE=${TRIVY_IMAGE:-aquasec/trivy:latest}
GRYPE_IMAGE=${GRYPE_IMAGE:-anchore/grype:latest}

DEPLOY=$BUILD/tmp/deploy
IMAGES=$DEPLOY/images/$MACHINE
VERSION=$(cat "$IMAGES/VERSION_HOSTOS")
GIT=$(git -C "$BUILD/.." rev-parse --short HEAD)
ROOTFS=$BUILD/tmp/work/${MACHINE//-/_}-poky-linux/balena-image/1.0-r0/rootfs
CVE_CHECK=$(readlink -f "$IMAGES/balena-image-$MACHINE.json")

for f in "$DEPLOY/cyclonedx-export/balena-image/bom.json" \
         "$DEPLOY/cyclonedx-export/balena-image/vex.json" "$CVE_CHECK" "$ROOTFS/etc/os-release"; do
    [ -e "$f" ] || { echo "missing $f" >&2; exit 1; }
done

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
cp "$DEPLOY/cyclonedx-export/balena-image/bom.json" "$DEPLOY/cyclonedx-export/balena-image/vex.json" "$WORK/"
cp "$CVE_CHECK" "$WORK/cve-check.json"
docker run --rm -v "$ROOTFS:/rootfs:ro" "$TRIVY_IMAGE" rootfs --quiet --format cyclonedx /rootfs \
    > "$WORK/rootfs.trivy.cdx.json"
docker run --rm -v "$ROOTFS:/rootfs:ro" "$GRYPE_IMAGE" dir:/rootfs -q -o cyclonedx-json \
    > "$WORK/rootfs.grype.cdx.json"
tar -czf "$WORK/bundle.tar.gz" -C "$WORK" bom.json vex.json cve-check.json \
    rootfs.trivy.cdx.json rootfs.grype.cdx.json

curl -fsS -X POST "${AUTH[@]}" -H "Content-Type: application/gzip" \
    --data-binary "@$WORK/bundle.tar.gz" \
    "$URL/os/$MACHINE/releases/$VERSION?git=$GIT"
echo
