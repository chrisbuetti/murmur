#!/usr/bin/env bash
# One time setup: create a stable self signed code signing certificate named
# "Murmur Self Signed" and trust it for code signing, so Murmur can be signed with
# a consistent identity. This makes macOS Accessibility and Microphone grants
# persist across rebuilds (they no longer reset every time the app is rebuilt).
#
# This needs your password once (to trust the certificate in the System keychain).
#
#   ./scripts/make_signing_cert.sh
set -euo pipefail

CERT_NAME="Murmur Self Signed"
TMP="$(mktemp -d)"
LOGIN_KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

echo "==> Checking for an existing '$CERT_NAME' identity"
if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
  echo "   already present. Nothing to do."
  exit 0
fi

echo "==> Generating a self signed code signing certificate"
cat > "$TMP/cert.conf" <<EOF
[ req ]
distinguished_name = dn
prompt = no
x509_extensions = v3
[ dn ]
CN = $CERT_NAME
[ v3 ]
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
basicConstraints = critical, CA:false
EOF

openssl req -x509 -newkey rsa:2048 \
  -keyout "$TMP/key.pem" -out "$TMP/cert.pem" \
  -days 3650 -nodes -config "$TMP/cert.conf" >/dev/null 2>&1

openssl pkcs12 -export -out "$TMP/cert.p12" \
  -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
  -passout pass:murmur -name "$CERT_NAME" -legacy >/dev/null 2>&1

echo "==> Importing the certificate and key into your login keychain"
security import "$TMP/cert.p12" -k "$LOGIN_KEYCHAIN" -P murmur \
  -T /usr/bin/codesign -A >/dev/null 2>&1 || true

echo "==> Trusting the certificate for code signing (this asks for your password)"
sudo security add-trusted-cert -d -r trustRoot \
  -p codeSign -k /Library/Keychains/System.keychain "$TMP/cert.pem"

rm -rf "$TMP"

echo ""
if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
  echo "Success. '$CERT_NAME' is now a usable code signing identity."
  echo "build_app.sh will sign Murmur with it automatically from now on, so your"
  echo "Accessibility and Microphone grants will persist across rebuilds."
else
  echo "The identity is not showing as valid yet. You may need to open Keychain"
  echo "Access, find '$CERT_NAME', and set its trust for Code Signing to 'Always"
  echo "Trust'. Then rerun this script to confirm."
fi
