# SPDX-License-Identifier: AGPL-3.0-or-later
import unittest

from integration import serial_marker_pattern


class SerialMarkerTests(unittest.TestCase):
    def test_guest_and_host_line_endings(self):
        pattern = serial_marker_pattern("48c3ccbec0863ad7")
        for ending in ("\n", "\r\n", "\r\r\n", "\r\r\r\n"):
            for rc in (0, 1, 127):
                with self.subTest(ending=repr(ending), rc=rc):
                    match = pattern.search(f"__CI_48c3ccbec0863ad7:{rc}{ending}# ")
                    self.assertIsNotNone(match)
                    self.assertEqual(int(match.group(1)), rc)

    def test_echo_and_other_marker_do_not_match(self):
        pattern = serial_marker_pattern("48c3ccbec0863ad7")
        self.assertIsNone(pattern.search("printf '%s%s:%s' '__CI_' '48c3ccbec0863ad7'"))
        self.assertIsNone(pattern.search("__CI_other:0\r\r\n"))


if __name__ == "__main__":
    unittest.main()
