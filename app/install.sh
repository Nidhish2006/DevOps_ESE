#!/usr/bin/env bash
set -euo pipefail
cd /opt/campusstack
test -s /etc/campusstack/runtime.json
dnf install -y python3.12 python3.12-pip openssl
if ! id campusstack >/dev/null 2>&1; then
    useradd --system --no-create-home --shell /sbin/nologin campusstack
fi
python3.12 -m venv /opt/campusstack/venv
venv/bin/python -m pip install --disable-pip-version-check -r requirements.txt
conf=/etc/campusstack
curl --fail --silent --show-error --retry 3 --location \
    https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem -o "$conf/rds-ca.tmp"
openssl x509 -in "$conf/rds-ca.tmp" -noout
install -m 0644 "$conf/rds-ca.tmp" "$conf/rds-ca.pem"
if [[ ! -s "$conf/target.key" || ! -s "$conf/target.crt" ]]; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=campusstack-target" \
        -addext "subjectAltName=DNS:campusstack-target" \
        -keyout "$conf/target.key" -out "$conf/target.crt"
fi
chown root:campusstack "$conf/target.key"
chmod 0640 "$conf/target.key"
install -m 0644 campusstack.service /etc/systemd/system/campusstack.service
systemctl daemon-reload
systemctl enable campusstack.service
systemctl restart campusstack.service
curl --fail --silent --show-error --retry 10 --retry-connrefused --cacert "$conf/target.crt" \
    --resolve campusstack-target:8443:127.0.0.1 --noproxy '*' https://campusstack-target:8443/health
