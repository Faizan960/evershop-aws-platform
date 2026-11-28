"""
RDS Bootstrap Lambda
- Runs inside VPC private app subnets with existing app security group
- Reads master secret from Secrets Manager (never logs secret values)
- Connects to MySQL using PyMySQL over TLS with the Amazon RDS CA bundle
- Creates evershop_app (DML-only) and evershop_migrator (DDL+DML)
- Returns only non-sensitive verification results
"""
import json
import logging
import os
import urllib.request

import boto3
import pymysql

logger = logging.getLogger()
logger.setLevel(logging.INFO)

BUNDLED_CA_PATH = os.path.join(os.path.dirname(__file__), "ap-south-1-bundle.pem")
TMP_CA_PATH = "/tmp/rds-ca.pem"
RDS_CA_URL = "https://truststore.pki.rds.amazonaws.com/ap-south-1/ap-south-1-bundle.pem"

SQL_BOOTSTRAP = """
CREATE USER IF NOT EXISTS 'evershop_app'@'%'
  IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS'
  REQUIRE SSL;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON {db}.* TO 'evershop_app'@'%';

CREATE USER IF NOT EXISTS 'evershop_migrator'@'%'
  IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS'
  REQUIRE SSL;

GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP
  ON {db}.* TO 'evershop_migrator'@'%';

FLUSH PRIVILEGES;
""".strip()

VERIFY_SQL = """
SELECT user, host, plugin, ssl_type
  FROM mysql.user
 WHERE user IN ('evershop_app', 'evershop_migrator')
 ORDER BY user;
"""


def _get_ca_path():
    if os.path.exists(BUNDLED_CA_PATH):
        return BUNDLED_CA_PATH
    if not os.path.exists(TMP_CA_PATH):
        urllib.request.urlretrieve(RDS_CA_URL, TMP_CA_PATH)
    return TMP_CA_PATH


def _get_credentials(secret_arn):
    client = boto3.client("secretsmanager")
    try:
        resp = client.get_secret_value(SecretId=secret_arn)
    except Exception as exc:
        logger.error("Failed to retrieve secret from Secrets Manager: %s", type(exc).__name__)
        raise RuntimeError("Secret retrieval failed") from exc

    raw = resp.get("SecretString")
    if not raw:
        raise RuntimeError("SecretString is empty or missing")

    try:
        secret = json.loads(raw)
        username = secret["username"]
        password = secret["password"]
    except (json.JSONDecodeError, KeyError, TypeError) as exc:
        logger.error("Invalid secret JSON format")
        raise RuntimeError("Invalid secret JSON") from exc

    return username, password


def lambda_handler(event, context):
    event = event or {}
    action = event.get("action", "bootstrap")
    if action not in ("bootstrap", "verify"):
        return {"status": "error", "message": f"Unsupported action: {action}"}

    secret_arn = os.environ["SECRET_ARN"]
    db_host = os.environ["DB_HOST"]
    db_port = int(os.environ.get("DB_PORT", "3306"))
    db_name = os.environ.get("DB_NAME", "evershop")

    try:
        ca_path = _get_ca_path()
        username, password = _get_credentials(secret_arn)
    except RuntimeError as exc:
        return {"status": "error", "message": str(exc)}

    conn = None
    try:
        conn = pymysql.connect(
            host=db_host,
            port=db_port,
            user=username,
            password=password,
            database="mysql",
            ssl={"ca": ca_path},
            connect_timeout=10,
            read_timeout=30,
            write_timeout=30,
        )
        del password

        with conn.cursor() as cursor:
            if action == "bootstrap":
                logger.info("Executing RDS bootstrap SQL for database '%s'", db_name)
                for stmt in SQL_BOOTSTRAP.format(db=db_name).split(";"):
                    stmt = stmt.strip()
                    if stmt:
                        cursor.execute(stmt)
                conn.commit()
                logger.info("RDS bootstrap SQL completed successfully")

            cursor.execute(VERIFY_SQL)
            rows = cursor.fetchall()
            users = [
                {"user": r[0], "host": r[1], "plugin": r[2], "ssl_type": r[3]}
                for r in rows
            ]
            return {"status": "ok", "action": action, "users": users}
    except Exception as exc:
        logger.error("Database operation failed: %s", type(exc).__name__)
        return {"status": "error", "message": f"Database operation failed: {type(exc).__name__}"}
    finally:
        if conn is not None:
            conn.close()
