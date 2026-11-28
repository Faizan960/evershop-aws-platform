"""
RDS IAM Authentication Smoke-Test Lambda (Prepared — Not Yet Deployed)
- Runs inside VPC private app subnets with existing app security group
- Generates a fresh 15-minute RDS IAM auth token at invocation time (no caching)
- Connects to MySQL using PyMySQL with explicit TLS cert & hostname verification
- Executes SELECT CURRENT_USER(), VERSION(), SHOW STATUS LIKE 'Ssl_cipher', and SHOW GRANTS
- Closes connection immediately and never logs or returns tokens or passwords
"""
import logging
import os

import boto3
import pymysql

logger = logging.getLogger()
logger.setLevel(logging.INFO)

BUNDLED_CA_PATH = os.path.join(os.path.dirname(__file__), "ap-south-1-bundle.pem")


def lambda_handler(event, context):
    db_host = os.environ["DB_HOST"]
    db_port = int(os.environ.get("DB_PORT", "3306"))
    db_name = os.environ.get("DB_NAME", "evershop")
    db_user = os.environ.get("DB_USER", "evershop_app")
    region = os.environ.get("AWS_REGION", "ap-south-1")

    rds_client = boto3.client("rds", region_name=region)
    token = rds_client.generate_db_auth_token(
        DBHostname=db_host,
        Port=db_port,
        DBUsername=db_user,
        Region=region,
    )
    logger.info("Generated fresh RDS IAM auth token for user '%s' (token redacted)", db_user)

    conn = None
    try:
        conn = pymysql.connect(
            host=db_host,
            port=db_port,
            user=db_user,
            password=token,
            database=db_name,
            ssl_ca=BUNDLED_CA_PATH,
            ssl_verify_cert=True,
            ssl_verify_identity=True,
            connect_timeout=10,
            read_timeout=30,
            write_timeout=30,
        )
        del token

        with conn.cursor() as cursor:
            cursor.execute("SELECT CURRENT_USER(), VERSION()")
            current_user, version = cursor.fetchone()

            cursor.execute("SHOW STATUS LIKE 'Ssl_cipher'")
            cipher_row = cursor.fetchone()
            ssl_cipher = cipher_row[1] if cipher_row else None

            cursor.execute("SHOW GRANTS FOR CURRENT_USER()")
            grants = [row[0] for row in cursor.fetchall()]

        return {
            "status": "ok",
            "current_user": current_user,
            "version": version,
            "ssl_cipher": ssl_cipher,
            "grants": grants,
        }
    except Exception as exc:
        logger.error("RDS IAM smoke test failed: %s", type(exc).__name__)
        return {"status": "error", "message": f"RDS IAM smoke test failed: {type(exc).__name__}"}
    finally:
        if conn is not None:
            conn.close()
