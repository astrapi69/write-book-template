"""Tests of hardcover_size: the size KDP named, for the page count it named it for."""

from __future__ import annotations

import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

from hardcover_size import hardcover_size, main

NAMED = """\
title: "A Book"
hardcover_cover:
  size: "14.336x10.417"
  pages: 254
"""


class HardcoverSizeTest(unittest.TestCase):
    def setUp(self) -> None:
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)

    def metadata(self, text: str) -> str:
        path = Path(self.folder.name) / "metadata.yaml"
        path.write_text(text, encoding="utf-8")
        return str(path)

    def test_size_for_the_page_count_it_was_named_for(self) -> None:
        self.assertEqual(hardcover_size(self.metadata(NAMED), 254), "14.336x10.417")

    def test_another_page_count_stops_and_names_both_counts(self) -> None:
        with self.assertRaises(SystemExit) as stop:
            hardcover_size(self.metadata(NAMED), 252)
        message = str(stop.exception.code)
        self.assertIn("14.336x10.417 for 254 pages", message)
        self.assertIn("the interior has 252", message)

    def test_no_entry_stops_and_says_where_the_size_goes(self) -> None:
        with self.assertRaises(SystemExit) as stop:
            hardcover_size(self.metadata('title: "A Book"\n'), 254)
        self.assertIn("hardcover_cover", str(stop.exception.code))

    def test_an_entry_without_pages_stops(self) -> None:
        text = 'hardcover_cover:\n  size: "14.336x10.417"\n'
        with self.assertRaises(SystemExit) as stop:
            hardcover_size(self.metadata(text), 254)
        self.assertIn("hardcover_cover", str(stop.exception.code))

    def test_a_size_that_is_not_width_x_height_stops(self) -> None:
        text = 'hardcover_cover:\n  size: "14.336 by 10.417"\n  pages: 254\n'
        with self.assertRaises(SystemExit) as stop:
            hardcover_size(self.metadata(text), 254)
        self.assertIn("WIDTHxHEIGHT", str(stop.exception.code))

    def test_the_command_prints_the_size(self) -> None:
        out = io.StringIO()
        with redirect_stdout(out):
            code = main([self.metadata(NAMED), "254"])
        self.assertEqual(code, 0)
        self.assertEqual(out.getvalue(), "14.336x10.417\n")

    def test_the_command_without_two_arguments_stops_with_its_usage(self) -> None:
        with self.assertRaises(SystemExit) as stop:
            main([self.metadata(NAMED)])
        self.assertIn("usage", str(stop.exception.code))


if __name__ == "__main__":
    unittest.main()
