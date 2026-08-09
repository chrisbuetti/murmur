#!/usr/bin/env bash
# One time setup: create a stable self signed code signing certificate named
# "Murmur Self Signed" and trust it for code signing, so Murmur can be signed with
# a consistent identity. This makes macOS Accessibility and Microphone grants
# persist across rebuilds (they no longer reset every time the app is rebuilt).
#
# This needs your password once (to trust the certificate in the System keychain).
#
#   ./scripts/make_signing_cert.sh
#
# Note: deliberately does NOT use `set -e`. The crypto tools emit progress and
# occasional nonzero statuses that should not abort the whole setup.

CERT_NAME="Murmur Self Signed"
LOGIN_KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
TMP="$(mktemp -d)"

echo "==> Checking for an existing usable '$CERT_NAME' identity"
if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
  echo "   already present and trusted. Nothing to do."
  exit 0
fi

echo "==> Removing any old, untrusted '$CERT_NAME' certificates (clean slate)"
while security find-certificate -c "$CERT_NAME" "$LOGIN_KEYCHAIN" >/dev/null 2>&1; do
  security delete-certificate -c "$CERT_NAME" "$LOGIN_KEYCHAIN" >/dev/null 2>&1 || break
done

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

if ! openssl req -x509 -newkey rsa:2048 \
     -keyout "$TMP/key.pem" -out "$TMP/cert.pem" \
     -days 3650 -nodes -config "$TMP/cert.conf" >/dev/null 2>&1; then
  echo "!! openssl failed to generate the certificate"; rm -rf "$TMP"; exit 1
fi

if ! openssl pkcs12 -export -out "$TMP/cert.p12" \
     -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
     -passout pass:murmur -name "$CERT_NAME" -legacy >/dev/null 2>&1; then
  echo "!! openssl failed to package the certificate"; rm -rf "$TMP"; exit 1
fi

echo "==> Importing the certificate and key into your login keychain"
security import "$TMP/cert.p12" -k "$LOGIN_KEYCHAIN" -P murmur \
  -T /usr/bin/codesign -A >/dev/null 2>&1
echo "   imported"

echo ""
echo "==> Trusting the certificate for code signing."
echo "   macOS will now ask for your password (once)."
sudo security add-trusted-cert -d -r trustRoot \
  -p codeSign -k /Library/Keychains/System.keychain "$TMP/cert.pem"
TRUST_STATUS=$?

rm -rf "$TMP"

echo ""
if [ "$TRUST_STATUS" -eq 0 ] && security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
  echo "Success. '$CERT_NAME' is now a usable code signing identity."
  echo "Rebuild with ./scripts/build_app.sh and it will sign with this identity,"
  echo "so your Accessibility and Microphone grants persist across rebuilds."
else
  echo "The identity is not showing as valid yet."
  echo "Open Keychain Access, find '$CERT_NAME' under 'login', double click it,"
  echo "expand Trust, set 'Code Signing' to 'Always Trust', close (enter password),"
  echo "then run: security find-identity -v -p codesigning   to confirm."
fi
