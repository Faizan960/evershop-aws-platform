"""
RDS Bootstrap Lambda
- Runs inside VPC, private app subnets, existing app security group
- Reads master secret from Secrets Manager (no plaintext logging)
- Connects to MySQL over TLS using the RDS CA bundle
- Creates evershop_app (DML-only) and evershop_migrator (DDL+DML)
- Returns only non-sensitive verification results
- Invoked once via AWS CLI; not exposed via public URL
"""
import json
import logging
import os
import ssl
import urllib.request

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

# botocore runtime – mysql-connector-python bundled as a Lambda layer
import mysql.connector  # noqa: E402  (layer dependency)

SECRETS_MANAGER_ARN = os.environ["SECRET_ARN"]
DB_HOST = os.environ["DB_HOST"]
DB_PORT = int(os.environ.get("DB_PORT", "3306"))
DB_NAME = os.environ.get("DB_NAME", "evershop")
# RDS CA bundle URL (bundled with Lambda runtime in /etc/pki, also downloadable)
RDS_CA_PATH = "/tmp/rds-ca.pem"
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
 WHERE user IN ('evershop_app','evershop_migrator')
 ORDER BY user;
"""


def _download_rds_ca():
    if not os.path.exists(RDS_CA_PATH):
        urllib.request.urlretrieve(RDS_CA_URL, RDS_CA_PATH)  # nosec B310 – known AWS URL
    return RDS_CA_PATH


def _get_credentials():
    client = boto3.client("secretsmanager")
    resp = client.get_secret_value(SecretId=SECRETS_MANAGER_ARN)
    secret = json.loads(resp["SecretString"])
    # Return only the parts we need; never log secret values
    return secret["username"], secret["password"]


def lambda_handler(event, context):
    action = event.get("action", "bootstrap")
    if action not in ("bootstrap", "verify"):
        return {"status": "error", "message": f"Unknown action: {action}"}

    ca_path = _download_rds_ca()
    username, password = _get_credentials()

    ssl_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ssl_ctx.verify_mode = ssl.CERT_REQUIRED
    ssl_ctx.load_verify_locations(ca_path)

    conn = mysql.connector.connect(
        host=DB_HOST,
        port=DB_PORT,
        user=username,
        password=password,
        database="mysql",
        ssl_ca=ca_path,
        ssl_verify_cert=True,
    )
    # Immediately clear password from local scope
    del password
    cursor = conn.cursor()

    try:
        if action == "bootstrap":
            logger.info("Executing bootstrap SQL (no credential values logged)")
            for stmt in SQL_BOOTSTRAP.format(db=DB_NAME).split(";"):
                stmt = stmt.strip()
                if stmt:
                    cursor.execute(stmt)
            conn.commit()
            logger.info("Bootstrap complete")

        cursor.execute(VERIFY_SQL)
        rows = cursor.fetchall()
        result = [
            {"user": row[0], "host": row[1], "plugin": row[2], "ssl_type": row[3]}
            for row in rows
        ]
        return {"status": "ok", "action": action, "users": result}
    finally:
        cursor.close()
        conn.close()
