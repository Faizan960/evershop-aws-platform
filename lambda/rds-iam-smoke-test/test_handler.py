import json
import os
import sys
import unittest
from unittest.mock import MagicMock, patch

sys.path.insert(0, os.path.dirname(__file__))
sys.path.append(os.path.join(os.path.dirname(__file__), "..", "rds-bootstrap", "package"))
if "boto3" not in sys.modules:
    sys.modules["boto3"] = MagicMock()
import handler  # noqa: E402


class TestRdsIamSmokeTest(unittest.TestCase):
    def setUp(self):
        os.environ["DB_HOST"] = "evershop-mysql-lab.cdo4guykesa4.ap-south-1.rds.amazonaws.com"
        os.environ["DB_PORT"] = "3306"
        os.environ["DB_NAME"] = "evershop"
        os.environ["DB_USER"] = "evershop_app"
        os.environ["AWS_REGION"] = "ap-south-1"

    @patch("handler.pymysql.connect")
    @patch("handler.boto3.client")
    def test_iam_smoke_test_tls_and_redaction(self, mock_boto_client, mock_connect):
        fake_token = "SECRET_IAM_AUTH_TOKEN_XYZ"
        mock_rds = MagicMock()
        mock_rds.generate_db_auth_token.return_value = fake_token
        mock_boto_client.return_value = mock_rds

        mock_cursor = MagicMock()
        mock_cursor.fetchone.side_effect = [
            ("evershop_app@%", "8.4.13"),
            ("Ssl_cipher", "TLS_AES_256_GCM_SHA384"),
        ]
        mock_cursor.fetchall.return_value = [
            ("GRANT SELECT, INSERT, UPDATE, DELETE ON `evershop`.* TO `evershop_app`@`%`",)
        ]
        mock_conn = MagicMock()
        mock_conn.cursor.return_value.__enter__.return_value = mock_cursor
        mock_connect.return_value = mock_conn

        with self.assertLogs(handler.logger, level="INFO") as log_ctx:
            res = handler.lambda_handler({}, None)

        # Verify token generation parameters
        mock_rds.generate_db_auth_token.assert_called_once_with(
            DBHostname="evershop-mysql-lab.cdo4guykesa4.ap-south-1.rds.amazonaws.com",
            Port=3306,
            DBUsername="evershop_app",
            Region="ap-south-1",
        )

        # Verify explicit TLS cert & hostname verification
        _, connect_kwargs = mock_connect.call_args
        self.assertTrue(connect_kwargs["ssl_ca"].endswith("ap-south-1-bundle.pem"))
        self.assertIs(connect_kwargs["ssl_verify_cert"], True)
        self.assertIs(connect_kwargs["ssl_verify_identity"], True)

        # Verify query execution & cleanup
        self.assertEqual(mock_cursor.execute.call_count, 3)
        mock_conn.close.assert_called_once()

        # Verify output & redaction
        self.assertEqual(res["status"], "ok")
        self.assertEqual(res["current_user"], "evershop_app@%")
        self.assertEqual(res["version"], "8.4.13")
        self.assertEqual(res["ssl_cipher"], "TLS_AES_256_GCM_SHA384")
        self.assertEqual(len(res["grants"]), 1)
        self.assertNotIn(fake_token, json.dumps(res))
        for msg in log_ctx.output:
            self.assertNotIn(fake_token, msg)


if __name__ == "__main__":
    unittest.main()
