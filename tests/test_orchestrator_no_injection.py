"""Test hồi quy SEC-2026-12-14-373.

TaskPrompt không được nội suy vào mã Python chạy bằng ``python -c``;
tác vụ phải đi qua biến môi trường và giữ nguyên văn kể cả khi chứa
chuỗi độc. Chạy: python -m unittest discover -s tests
"""

import json
import os
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PS1 = (ROOT / "team_agent_orchestrator.ps1").read_text(encoding="utf-8")

MALICIOUS = [
    'x"""); print("INJECTION_MARKER") #',
    "y'''); print('INJECTION_MARKER') #",
    'kết thúc bằng gạch chéo \\',
    "$(Write-Host INJECTION_MARKER) `n `$(calc)",
    "dòng một\n\"\"\"dòng hai — Unicode tiếng Việt\"\"\"\ndòng ba",
]


class StaticScriptTest(unittest.TestCase):
    def test_no_interpolated_here_string_for_python(self):
        # Here-string nội suy @"..."@ là gốc lỗ hổng; chỉ được dùng @'...'@
        self.assertNotIn('= @"', PS1)
        self.assertIn("= @'", PS1)

    def test_task_prompt_not_inside_python_code(self):
        for block_start in ("$pythonCmd = @'", "$kevCmd = @'"):
            start = PS1.index(block_start)
            end = PS1.index("\n'@", start)
            block = PS1[start:end]
            self.assertNotIn("$TaskPrompt", block)
            self.assertNotIn("$PSScriptRoot", block)
            self.assertIn('os.environ["LAYA_KEV_TASK_PROMPT"]', block)
            self.assertIn('os.environ["LAYA_KEV_SCRIPT_ROOT"]', block)

    def test_env_vars_set_and_cleared(self):
        self.assertIn("$env:LAYA_KEV_TASK_PROMPT = $TaskPrompt", PS1)
        self.assertIn("$env:LAYA_KEV_SCRIPT_ROOT = $PSScriptRoot", PS1)
        self.assertIn("Remove-Item Env:LAYA_KEV_TASK_PROMPT", PS1)


class EnvTransportTest(unittest.TestCase):
    """Mô phỏng đúng cơ chế mới: mã Python cố định, tác vụ qua environ."""

    SNIPPET = (
        "import os, json;"
        "print(json.dumps({'task': os.environ['LAYA_KEV_TASK_PROMPT']},"
        " ensure_ascii=False))"
    )

    def test_malicious_tasks_round_trip_verbatim(self):
        for payload in MALICIOUS:
            env = dict(os.environ, LAYA_KEV_TASK_PROMPT=payload)
            out = subprocess.run(
                [sys.executable, "-c", self.SNIPPET],
                env=env, capture_output=True, text=True, timeout=30,
            )
            self.assertEqual(out.returncode, 0, out.stderr)
            lines = [ln for ln in out.stdout.splitlines() if ln.strip()]
            self.assertEqual(len(lines), 1, out.stdout)
            self.assertEqual(json.loads(lines[0])["task"], payload)


if __name__ == "__main__":
    unittest.main()
