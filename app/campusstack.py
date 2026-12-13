"""CampusStack WSGI application. Production configuration comes from the launch template."""
import json
from pathlib import Path

import boto3
import pymysql
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, abort, redirect, render_template, request, url_for

DB_ERRORS = (pymysql.MySQLError, BotoCoreError, ClientError, OSError)
SCHEMA = """
CREATE TABLE IF NOT EXISTS students (
    id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    roll_number VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
"""


def mysql_connection(config, credentials, ca_file):
    return pymysql.connect(
        host=config["db_host"], port=config["db_port"], database=config["db_name"],
        user=credentials["username"], password=credentials["password"],
        charset="utf8mb4", cursorclass=pymysql.cursors.DictCursor,
        connect_timeout=4, read_timeout=5, write_timeout=5,
        ssl_ca=str(ca_file), ssl_verify_cert=True, ssl_verify_identity=True,
        autocommit=True,
    )


def create_app(config=None, connect=None):
    if config is None:
        config = json.loads(Path("/etc/campusstack/runtime.json").read_text())
    app = Flask(__name__)
    app.config["MAX_CONTENT_LENGTH"] = 8 * 1024
    if connect is None:
        def connect():
            client = boto3.client("secretsmanager", region_name=config["region"])
            secret = client.get_secret_value(SecretId=config["db_secret_arn"])
            return mysql_connection(config, json.loads(secret["SecretString"]),
                                    "/etc/campusstack/rds-ca.pem")

    schema_ready = False

    def query(statement, args=(), fetch=False):
        nonlocal schema_ready
        with connect() as connection, connection.cursor() as cursor:
            if not schema_ready:
                cursor.execute(SCHEMA)
                schema_ready = True
            cursor.execute(statement, args)
            return cursor.fetchall() if fetch else cursor.rowcount

    def page(rows=(), message=None, online=True, status=200):
        return render_template("students.html", rows=rows, message=message, online=online,
                               environment=config["environment"], version=config["version"]), status

    def roster(message=None, status=200):
        rows = query("SELECT id, roll_number, name FROM students ORDER BY roll_number", fetch=True)
        return page(rows, message, status=status)

    @app.before_request
    def check_form_origin():
        if request.method == "POST" and request.headers.get("Origin") != request.host_url.rstrip("/"):
            abort(403)

    @app.get("/health")
    def health():
        return {"status": "ok", "environment": config["environment"], "version": config["version"]}

    @app.get("/ready")
    def ready():
        query("SELECT id FROM students LIMIT 1", fetch=True)
        return {"database": "connected"}

    @app.get("/")
    def index():
        return roster()

    @app.post("/students")
    def add():
        roll = request.form.get("roll_number", "").strip()
        name = request.form.get("name", "").strip()
        if not (1 <= len(roll) <= 32 and 1 <= len(name) <= 100):
            return roster("Enter a roll number (1–32 characters) and a name (1–100 characters).", 400)
        try:
            query("INSERT INTO students (roll_number, name) VALUES (%s, %s)", (roll, name))
        except pymysql.IntegrityError as exc:
            if exc.args[0] == 1062:
                return roster("That roll number already exists.", 409)
            raise
        return redirect(url_for("index"), code=303)

    @app.post("/students/<int:student_id>/delete")
    def delete(student_id):
        if not query("DELETE FROM students WHERE id = %s", (student_id,)):
            return roster("Student record not found.", 404)
        return redirect(url_for("index"), code=303)

    def unavailable(exc):
        app.logger.warning("Database operation failed (%s)", type(exc).__name__)
        if request.endpoint == "ready":
            return {"database": "unavailable"}, 503
        return page(message="Student records are temporarily unavailable.", online=False, status=503)

    for error in DB_ERRORS:
        app.register_error_handler(error, unavailable)
    return app
