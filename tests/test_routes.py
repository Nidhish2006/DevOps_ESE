import json
from unittest.mock import Mock

import pymysql

from campusstack import create_app

CONFIG = {"environment": "test", "version": "a" * 40}


def test_liveness_without_database():
    connect = Mock(side_effect=AssertionError("Liveness touched database"))
    client = create_app(CONFIG, connect).test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json == {"status": "ok", **CONFIG}
    connect.assert_not_called()


def test_database_outage():
    connect = Mock(side_effect=pymysql.OperationalError(2003, "private diagnostic"))
    client = create_app(CONFIG, connect).test_client()
    assert client.get("/ready").status_code == 503
    assert client.get("/").status_code == 200
    response = client.get("/api/students")
    assert response.status_code == 503
    assert "unavailable" in response.json["error"]
    assert b"private diagnostic" not in response.data
    assert client.get("/health").status_code == 200


def test_cross_origin_write_is_rejected():
    connect = Mock()
    client = create_app(CONFIG, connect).test_client()
    for headers in ({}, {"Origin": "https://elsewhere.example"}):
        assert client.delete("/api/students/1", headers=headers).status_code == 403
        assert client.post("/api/students", json={}, headers=headers).status_code == 403
    connect.assert_not_called()


def test_rehearsal_website_preserves_browser_origin_through_alb():
    connect = Mock()
    client = create_app({**CONFIG, "trust_alb_proto": True}, connect).test_client()
    headers = {"Origin": "http://localhost:5082", "X-Forwarded-Proto": "http"}
    response = client.post("/api/students", base_url="https://localhost:5082", headers=headers, json={})
    assert response.status_code == 400
    response = client.post("/api/students", base_url="https://localhost:5082",
                           headers={**headers, "Origin": "http://elsewhere.example"}, json={})
    assert response.status_code == 403
    connect.assert_not_called()


def test_secret_lookup_contract(monkeypatch):
    import campusstack

    secret = Mock()
    secret.get_secret_value.return_value = {"SecretString": json.dumps({"username": "test-user"})}
    factory = Mock(return_value=secret)
    monkeypatch.setattr(campusstack.boto3, "client", factory)
    open_db = Mock(side_effect=pymysql.OperationalError("test"))
    monkeypatch.setattr(campusstack, "mysql_connection", open_db)
    config = {**CONFIG, "region": "ap-south-1", "db_secret_arn": "synthetic-secret"}
    assert create_app(config).test_client().get("/ready").status_code == 503
    factory.assert_called_once_with("secretsmanager", region_name=config["region"])
    secret.get_secret_value.assert_called_once_with(SecretId=config["db_secret_arn"])
    open_db.assert_called_once_with(config, {"username": "test-user"}, "/etc/campusstack/rds-ca.pem")
