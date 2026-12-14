"""Run the local CampusStack website with a disposable MySQL database."""
import argparse
from contextlib import contextmanager, suppress
from datetime import datetime, timedelta, timezone
from ipaddress import ip_address
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
from tempfile import TemporaryDirectory
import time

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
import pymysql
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'app'))

from campusstack import create_app, mysql_connection


def write_test_certificate(folder):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "localhost")])
    now = datetime.now(timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now - timedelta(minutes=5)).not_valid_after(now + timedelta(days=1))
            .add_extension(x509.SubjectAlternativeName([x509.IPAddress(ip_address("127.0.0.1"))]), False)
            .sign(key, hashes.SHA256()))
    (folder / "server.pem").write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    (folder / "key.pem").write_bytes(key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))


@contextmanager
def local_database(environment, version):
    executable = os.environ.get("MYSQLD") or shutil.which("mysqld")
    if not executable:
        raise FileNotFoundError("Set MYSQLD to your local mysqld executable")
    with TemporaryDirectory(prefix="campusstack-mysql-") as directory:
        folder = Path(directory)
        data = folder / "data"
        base = [executable, "--no-defaults", f"--datadir={data}"]
        subprocess.run([*base, "--initialize-insecure"], check=True, timeout=120)
        write_test_certificate(folder)
        password = secrets.token_hex(24)
        init = folder / "init.sql"
        init.write_text(f"ALTER USER 'root'@'localhost' IDENTIFIED BY '{password}';\n"
                        "CREATE DATABASE campusstack;\n", encoding="ascii")
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        config = dict(environment=environment, version=version, db_host="127.0.0.1",
                      db_port=port, db_name="campusstack")
        def connect():
            return mysql_connection(config, dict(username="root", password=password), folder / "server.pem")
        log_file = folder / "server.log"
        unix_options = []
        if os.name != "nt":
            unix_options = [f"--socket={folder / 'mysql.sock'}", f"--pid-file={folder / 'mysql.pid'}",
                            "--secure-file-priv=NULL"]
        server = subprocess.Popen([*base, *unix_options, "--bind-address=127.0.0.1", f"--port={port}",
                                   "--mysqlx=OFF", "--require-secure-transport=ON",
                                   f"--ssl-cert={folder / 'server.pem'}", f"--ssl-key={folder / 'key.pem'}",
                                   f"--init-file={init}", f"--log-error={log_file}"])
        try:
            for _ in range(120):
                if server.poll() is not None:
                    details = log_file.read_text(encoding="utf-8", errors="replace") if log_file.exists() else ""
                    tail = "\n".join(details.replace(password, "[redacted]").splitlines()[-20:])
                    raise RuntimeError(f"Disposable mysqld exited with code {server.returncode}\n{tail}")
                try:
                    with connect():
                        break
                except pymysql.OperationalError:
                    time.sleep(0.25)
            else:
                raise RuntimeError("Disposable MySQL did not accept a verified TLS connection")
            init.unlink()
            yield config, connect
        finally:
            if server.poll() is None:
                with suppress(pymysql.MySQLError):
                    with connect() as conn, conn.cursor() as cursor:
                        cursor.execute("SHUTDOWN")
                try:
                    server.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()



if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=5080)
    args = parser.parse_args()
    with local_database("local", "local-preview") as (config, connect):
        create_app(config, connect).run(host="127.0.0.1", port=args.port, use_reloader=False)
