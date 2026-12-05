import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from export_dcc import export

class ExportTests(unittest.TestCase):
    def test_export_refuses_overwrite_and_git_checkout(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "synthetic.db"
            with sqlite3.connect(source) as db:
                db.execute("CREATE TABLE sessions(json TEXT)")
                db.execute("INSERT INTO sessions VALUES (?)", (json.dumps({"schema":2,"id":"synthetic"}),))
            output = root / "out.json"
            self.assertEqual(export(source, output), 1)
            self.assertEqual(json.loads(output.read_text())[0]["id"], "synthetic")
            with self.assertRaises(FileExistsError):
                export(source, output)
            checkout = root / "repo"
            checkout.mkdir()
            (checkout / ".git").mkdir()
            with self.assertRaises(ValueError):
                export(source, checkout / "out.json")

if __name__ == "__main__":
    unittest.main()
