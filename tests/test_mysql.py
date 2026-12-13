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
    url = "/api/students"
    assert client.get(url).json == {"students": []}
    for payload in ([], {"name": "   "}, {"name": 42, "roll_number": "19"}):
        assert client.post(url, json=payload, headers=headers).status_code == 400
    assert client.post(url, json=student, headers=headers).status_code == 201
    assert client.post(url, json=student, headers=headers).status_code == 409
    rows = create_app(config, connect).test_client().get(url).json["students"]
    assert len(rows) == 1
    assert rows[0] == {**student, "id": rows[0]["id"]}
    path = f"{url}/{rows[0]['id']}"
    assert client.delete(path, headers=headers).status_code == 204
    assert client.delete(path, headers=headers).status_code == 404
    assert client.get(url).json == {"students": []}
