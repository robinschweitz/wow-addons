"""Tests for check_spec_sessions.py: python -m unittest discover -s tools"""
import contextlib
import io
import tempfile
import unittest
from pathlib import Path

import check_spec_sessions as check


def found(source):
    return [(line, key) for line, key in check.bad_keys(source)]


class BadKeys(unittest.TestCase):
    def test_a_small_literal_time_is_found_with_its_line(self):
        self.assertEqual(found('local a = 1\nlocal s = "Alice-99"\n'), [(2, "Alice-99")])
        self.assertEqual(found('receive("A;Zed-5;Zed;3;2;1281052900")'), [(1, "Zed-5")])
        self.assertEqual(found("x = 'Äöü-123456789'"), [(1, "Äöü-123456789")])
        self.assertEqual(found('hello("Bob-1|cffff0000")'), [(1, "Bob-1")])

    def test_a_small_number_joined_to_the_name_is_found(self):
        self.assertEqual(found('s = "Alice-" .. 99'), [(1, "Alice-99")])
        self.assertEqual(found('receive("A;Alice-" .. (80 + i) .. ";Alice")'), [(1, "Alice-80")])

    def test_real_keys_pass(self):
        for source in ('"Alice-" .. time()', '"Alice-" .. (time() - 600)', '"A;Alice-" .. (600 + time()) .. ";x"',
                       '"Alice-" .. START', '"Alice-1281059000"', '"A;Alice-1281059000;Alice;5"', '"Alice-" .. 1281059000'):
            self.assertEqual(found(source), [], source)

    def test_other_text_with_a_dash_and_a_number_passes(self):
        for source in ('test("FR-RL-055 AC-01 the raid leader")', 'test("AC-01 x")', '-- a key like "Alice-99"',
                       '--[[ "Alice-99"\n"Bob-1" ]]', '"S;Lead-1792131000;Lead;Lead-1-1;20513"', '"N;Alice-1e9"',
                       '"MS 1-100"', '"N;Alice-abc"'):
            self.assertEqual(found(source), [], source)

    def test_a_comment_mark_inside_a_string_hides_nothing(self):
        self.assertEqual(found('x("--") y("Alice-99")'), [(1, "Alice-99")])


class Main(unittest.TestCase):
    def run_main(self, source):
        with tempfile.TemporaryDirectory() as folder:
            spec = Path(folder, "RaidLedger", "tests", "a.spec.lua")
            spec.parent.mkdir(parents=True)
            spec.write_text(source, encoding="utf-8")
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                code = check.main(Path(folder))
            return code, out.getvalue()

    def test_a_bad_key_fails_and_names_file_and_line(self):
        code, out = self.run_main('\nx = "Alice-99"\n')
        self.assertEqual(code, 1)
        self.assertIn("RaidLedger/tests/a.spec.lua:2: Alice-99", out)

    def test_clean_specs_pass(self):
        self.assertEqual(self.run_main('x = "Alice-" .. time()\n')[0], 0)

    def test_a_folder_without_specs_fails(self):
        with tempfile.TemporaryDirectory() as folder, contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(check.main(Path(folder)), 1)


if __name__ == "__main__":
    unittest.main()
