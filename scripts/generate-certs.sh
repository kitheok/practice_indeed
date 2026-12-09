#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
mkdir -p certs
cd certs

if [[ ! -e ca.key && ! -e ca.crt ]]; then
    openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 3650 \
        -subj '/CN=Practice Indeed Local CA' \
        -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
        -addext 'keyUsage=critical,keyCertSign,cRLSign' \
        -keyout ca.key -out ca.crt
fi
[[ -s ca.key && -s ca.crt ]] || { echo 'Incomplete CA files' >&2; exit 1; }

if [[ ! -s server.key || ! -s server.crt ]] || ! openssl x509 -checkend 86400 -noout -in server.crt; then
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    openssl req -new -newkey rsa:2048 -nodes -sha256 \
        -subj '/CN=localhost' -keyout "$tmp/server.key" -out "$tmp/server.csr"
    cat > "$tmp/server.ext" <<'EXT'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:localhost,IP:127.0.0.1
EXT
    openssl x509 -req -sha256 -days 365 -in "$tmp/server.csr" \
        -CA ca.crt -CAkey ca.key -CAcreateserial \
        -extfile "$tmp/server.ext" -out "$tmp/server.crt"
    mv "$tmp/server.key" "$tmp/server.crt" .
fi
openssl verify -purpose sslserver -verify_hostname localhost -CAfile ca.crt server.crt
printf 'Certificates ready: %s\n' "$PWD"
