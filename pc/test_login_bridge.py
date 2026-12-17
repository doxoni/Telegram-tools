import base64
from contextlib import closing
import sqlite3
import tempfile
import unittest
from pathlib import Path
from login_bridge import login_token, read_session

class BridgeTests(unittest.TestCase):
    def test_token_roundtrip(self):
        raw = bytes(range(32))
        encoded = base64.urlsafe_b64encode(raw).decode().rstrip("=")
        self.assertEqual(login_token("tg://login?token=" + encoded), raw)
    def test_reject_wrong_links(self):
        for value in ["https://example.org/?token=abc", "tg://login?token=a", "tg://login?token=abc&token=def"]:
            with self.assertRaises(ValueError):
                login_token(value)
    def test_session_read_only(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "test.session"
            with closing(sqlite3.connect(path)) as db:
                db.execute("CREATE TABLE sessions(dc_id INTEGER, server_address TEXT, port INTEGER, auth_key BLOB)")
                db.execute("INSERT INTO sessions VALUES(?,?,?,?)", (2, "149.154.167.51", 443, bytes(256)))
                db.commit()
            before = path.read_bytes()
            self.assertEqual(read_session(path)[0], 2)
            self.assertEqual(path.read_bytes(), before)
    def test_missing_session_not_created(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "missing.session"
            with self.assertRaises(FileNotFoundError):
                read_session(path)
            self.assertFalse(path.exists())

if __name__ == "__main__":
    unittest.main()
