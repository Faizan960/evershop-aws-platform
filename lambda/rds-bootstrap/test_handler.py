import json
import os
import sys
import unittest
from unittest.mock import MagicMock, patch

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "package"))
if "boto3" not in sys.modules:
    sys.modules["boto3"] = MagicMock()
import handler  # noqa: E402


class TestRdsBootstrapHandler(unittest.TestCase):
    def setUp(self):
        os.environ["SECRET_ARN"] = "arn:aws:secretsmanager:ap-south-1:861754177663:secret:test"
        os.environ["DB_HOST"] = "evershop-mysql-lab.example.rds.amazonaws.com"
        os.environ["DB_PORT"] = "3306"
        os.environ["DB_NAME"] = "evershop"

    @patch("handler.boto3.client")
    def test_missing_secret(self, mock_boto_client):
        mock_sm = MagicMock()
        mock_sm.get_secret_value.side_effect = Exception("ResourceNotFoundException")
        mock_boto_client.return_value = mock_sm

        res = handler.lambda_handler({"action": "bootstrap"}, None)
        self.assertEqual(res["status"], "error")
        self.assertIn("Secret retrieval failed", res["message"])

    @patch("handler.boto3.client")
    def test_invalid_secret_json(self, mock_boto_client):
        mock_sm = MagicMock()
        mock_sm.get_secret_value.return_value = {"SecretString": "not-valid-json"}
        mock_boto_client.return_value = mock_sm

        res = handler.lambda_handler({"action": "bootstrap"}, None)
        self.assertEqual(res["status"], "error")
        self.assertIn("Invalid secret JSON", res["message"])

    @patch("handler.pymysql.connect")
    @patch("handler.boto3.client")
    def test_db_connection_failure(self, mock_boto_client, mock_connect):
        mock_sm = MagicMock()
        mock_sm.get_secret_value.return_value = {
            "SecretString": json.dumps({"username": "evershop_admin", "password": "SuperSecretPassword123!"})
        }
        mock_boto_client.return_value = mock_sm
        mock_connect.side_effect = TimeoutError("Connection timed out")

        res = handler.lambda_handler({"action": "bootstrap"}, None)
        self.assertEqual(res["status"], "error")
        self.assertNotIn("SuperSecretPassword123!", json.dumps(res))

    @patch("handler.pymysql.connect")
    @patch("handler.boto3.client")
    def test_successful_and_idempotent_bootstrap_and_redaction(self, mock_boto_client, mock_connect):
        secret_pw = "SuperSecretPassword123!"
        mock_sm = MagicMock()
        mock_sm.get_secret_value.return_value = {
            "SecretString": json.dumps({"username": "evershop_admin", "password": secret_pw})
        }
        mock_boto_client.return_value = mock_sm

        mock_cursor = MagicMock()
        mock_cursor.fetchall.return_value = [
            ("evershop_app", "%", "AWSAuthenticationPlugin", "ANY"),
            ("evershop_migrator", "%", "AWSAuthenticationPlugin", "ANY"),
        ]
        mock_conn = MagicMock()
        mock_conn.cursor.return_value.__enter__.return_value = mock_cursor
        mock_connect.return_value = mock_conn

        with self.assertLogs(handler.logger, level="INFO") as log_ctx:
            res1 = handler.lambda_handler({"action": "bootstrap"}, None)
            res2 = handler.lambda_handler({"action": "bootstrap"}, None)

        for res in (res1, res2):
            self.assertEqual(res["status"], "ok")
            self.assertEqual(len(res["users"]), 2)
            self.assertNotIn(secret_pw, json.dumps(res))

        for msg in log_ctx.output:
            self.assertNotIn(secret_pw, msg)


if __name__ == "__main__":
    unittest.main()
