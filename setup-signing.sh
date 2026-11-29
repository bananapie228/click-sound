#!/bin/bash
# One-time setup: creates a self-signed code signing certificate in the login keychain.
# build.sh signs with it, so macOS keeps ClickSound's Accessibility permission across rebuilds.
set -euo pipefail
NAME="ClickSound Local Signing"

if security find-certificate -c "$NAME" >/dev/null 2>&1; then
    echo "Already set up: $NAME"
    exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$NAME" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" \
    -addext "basicConstraints=critical,CA:false" \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
PASS=$(openssl rand -hex 16)  # throwaway password, only for the import below
openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/id.p12" -passout "pass:$PASS"
security import "$TMP/id.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P "$PASS" -T /usr/bin/codesign

echo "Created: $NAME. Rebuild with ./build.sh and grant Accessibility access one last time."
