import argparse
import unittest
from unittest.mock import patch

import probe_cli


class ProbeTransportTest(unittest.TestCase):
    def test_wireless_operations_stay_on_the_verified_transport_id(self):
        args = argparse.Namespace(adb="adb", serial="quest2", transport="10.0.0.2:5555",
                                  command="stop")
        expected = [
            (["adb", "devices", "-l"], "10.0.0.2:5555 device transport_id:17"),
            (["adb", "-t", "17", "shell", "getprop", "ro.serialno"], "quest2"),
            (["adb", "-t", "17", "shell", "pm", "path", probe_cli.PACKAGE], "package:/data/app/base.apk"),
            (["adb", "-t", "17", "shell", "content", "call", "--uri", probe_cli.URI,
              "--method", "stop"], "Result: Bundle[{stopRequested=true}]"),
        ]
        with patch.object(probe_cli, "run") as run:
            run.side_effect = lambda command: self.check_command(command, expected)
            probe_cli.execute(args)
        self.assertEqual(expected, [])

    def check_command(self, command, expected):
        wanted, output = expected.pop(0)
        self.assertEqual(command, wanted)
        return output

    def test_duplicate_transport_id_is_not_admitted(self):
        rows = "10.0.0.2:5555 device transport_id:17\nother device transport_id:17"
        with self.assertRaises(RuntimeError):
            probe_cli.resolve_transport(rows, "10.0.0.2:5555")
