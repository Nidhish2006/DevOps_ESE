import os
import shutil

import pytest

from campusstack import create_app
from tools.local_preview import local_database


@pytest.fixture(scope="module")
def mysql():
    if not os.environ.get("MYSQLD") and not shutil.which("mysqld"):
        pytest.skip("Set MYSQLD to run the MySQL integration test")
    with local_database("test", "b" * 40) as database:
        yield database


def test_mysql_student_lifecycle(mysql):
    config, connect = mysql
    client = create_app(config, connect).test_client()
    headers = {"Origin": "http://localhost"}
    student = {"roll_number": "ESE-17", "name": "O'Connor <Test>"}
    assert client.get("/ready").json == {"database": "connected"}
    with connect() as conn, conn.cursor() as cursor:
        cursor.execute("SHOW SESSION STATUS LIKE 'Ssl_cipher'")
        assert cursor.fetchone()["Value"]
    assert b"No students registered" in client.get("/").data
    assert client.post("/students", data={"name": "   "}, headers=headers).status_code == 400
    assert client.post("/students", data=student, headers=headers).status_code == 303
    assert client.post("/students", data=student, headers=headers).status_code == 409
    page = create_app(config, connect).test_client().get("/")
    assert b"ESE-17" in page.data and b"&lt;Test&gt;" in page.data
    assert b"Connected" in page.data and config["version"].encode() in page.data
    with connect() as conn, conn.cursor() as cursor:
        cursor.execute("SELECT id FROM students WHERE roll_number = %s", ("ESE-17",))
        path = "/students/{}/delete".format(cursor.fetchone()["id"])
    assert client.post(path, headers=headers).status_code == 303
    assert client.post(path, headers=headers).status_code == 404
    assert b"No students registered" in client.get("/").data
