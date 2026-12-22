"""설치 없이 임시 홈에서 MCP 설정 병합을 검증한다. 실행: python3 -m unittest discover -s tests -v"""

import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
NAMES = {"cob", "dart", "figma", "marionette", "atlassian", "mobbin", "slack", "zenhub", "law-mcp", "chrome-devtools", "playwright"}
SCRIPTS = [ROOT / "macos/mac-setup.sh", ROOT / "linux/linux-setup.sh"]
WINDOWS = ROOT / "windows/win-setup.ps1"
IMAGE = "ghcr.io/sooperset/mcp-atlassian:latest"


class DefaultMcpTests(unittest.TestCase):
    def run_step(self, script, home):
        source = script.read_text()
        start = source.index('log "6.6. ')
        block = source[start:source.index("\n# 7. oh-my-zsh", start)]
        env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / "별도 config"))
        for name in ("JIRA_API_TOKEN", "SLACK_TEAM_ID", "SLACK_BOT_TOKEN", "ZENHUB_API_TOKEN"):
            env[name] = "DO_NOT_SAVE_SYNTHETIC_SECRET"
        # CLI 설치·인증·MCP 연결은 실행하지 않는다. 실제 병합 코드만 그대로 실행한다.
        stubs = 'have() { command -v "$1" >/dev/null 2>&1; }; log() { :; }; ok() { :; }; warn() { :; }; info() { :; }; '
        result = subprocess.run(["bash", "-e"], input=stubs + block, text=True, env=env, capture_output=True, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        # 더 이상 설치하지 않는 OpenCode의 설정은 만들지 않는다.
        self.assertFalse((home / "별도 config/opencode").exists())
        return home / ".claude.json"

    def test_fresh_install_all_eleven(self):
        for script in SCRIPTS:
            with self.subTest(script=script), tempfile.TemporaryDirectory() as tmp:
                path = self.run_step(script, Path(tmp))
                claude = json.loads(path.read_text())
                self.assertEqual(set(claude["mcpServers"]), NAMES)
                self.assertEqual(claude["mcpServers"]["atlassian"]["env"]["JIRA_API_TOKEN"], "${JIRA_API_TOKEN}")
                # law-mcp 는 인증이 없는 원격 서버다 — 토큰·헤더 없이 주소만 저장한다.
                self.assertEqual(claude["mcpServers"]["law-mcp"], {"type": "http", "url": "https://www.law.go.kr/lawmcp"})
                self.assertEqual(claude["mcpServers"]["chrome-devtools"]["args"], ["-y", "chrome-devtools-mcp@latest"])
                self.assertNotIn("DO_NOT_SAVE_SYNTHETIC_SECRET", path.read_text())

    def test_merge_migration_backup_and_repeat_run(self):
        for script in SCRIPTS:
            with self.subTest(script=script), tempfile.TemporaryDirectory() as tmp:
                home = Path(tmp)
                claude = home / ".claude.json"
                old_dia_args = ["--autoConnect", f"--user-data-dir={home / 'Library/Application Support/Dia/User Data'}"]
                original = {"projects": {"/user/work": {"trusted": True}}, "mcpServers": {
                    "personal": {"type": "stdio", "command": "user-server", "args": []},
                    "mcp-atlassian": {"command": "docker", "args": ["run", IMAGE]},
                    "dart": {"command": "old-dart", "args": [], "env": {"STALE": "remove"}},
                    # 예전 스크립트가 저장한 Dia 연결 설정 — 재실행하면 별도 Chrome 실행으로 바뀌어야 한다.
                    "chrome-devtools": {"command": "npx", "args": ["-y", "chrome-devtools-mcp@latest", *old_dia_args]},
                }}
                claude.write_text(json.dumps(original))
                self.run_step(script, home)
                after = json.loads(claude.read_text())
                self.assertEqual(after["projects"], original["projects"])
                self.assertEqual(after["mcpServers"]["personal"], original["mcpServers"]["personal"])
                self.assertNotIn("mcp-atlassian", after["mcpServers"])
                self.assertNotIn("env", after["mcpServers"]["dart"])
                self.assertEqual(after["mcpServers"]["chrome-devtools"]["args"], ["-y", "chrome-devtools-mcp@latest"])
                before_repeat = claude.read_bytes()
                self.run_step(script, home)
                self.assertEqual(before_repeat, claude.read_bytes())
                self.assertEqual(json.loads(Path(str(claude) + ".bak").read_text()), original)

    def test_invalid_config_preserved(self):
        for script in SCRIPTS:
            for invalid in ("{broken", "[]", '{"mcpServers": []}'):
                with self.subTest(script=script, invalid=invalid), tempfile.TemporaryDirectory() as tmp:
                    home = Path(tmp)
                    (home / ".claude.json").write_text(invalid)
                    claude = self.run_step(script, home)
                    self.assertEqual(claude.read_text(), invalid)
                    self.assertFalse(Path(str(claude) + ".bak").exists())

    def test_unrelated_legacy_name_not_deleted(self):
        for script in SCRIPTS:
            with self.subTest(script=script), tempfile.TemporaryDirectory() as tmp:
                home = Path(tmp)
                legacy = {"command": "custom-atlassian", "args": []}
                (home / ".claude.json").write_text(json.dumps({"mcpServers": {"mcp-atlassian": legacy}}))
                claude = self.run_step(script, home)
                self.assertEqual(json.loads(claude.read_text())["mcpServers"]["mcp-atlassian"], legacy)

    def test_three_platform_definitions_match_except_windows_wrappers(self):
        definitions = []
        for script in SCRIPTS + [WINDOWS]:
            source = script.read_text(encoding="utf-8-sig")
            match = re.search(r"\n(\{\n  \"cob\".*?\n\})\n(?:MCP_JSON|'@)", source, re.S)
            values = json.loads(match.group(1))
            for entry in values.values():
                if entry.get("command") == "cmd":
                    self.assertEqual(entry["args"][0], "/c")
                    entry["command"] = entry["args"][1]
                    entry["args"] = entry["args"][2:]
            definitions.append(values)
        self.assertEqual(definitions[0], definitions[1])
        self.assertEqual(definitions[0], definitions[2])

    def test_file_encoding_and_documented_assets(self):
        self.assertTrue(WINDOWS.read_bytes().startswith(b"\xef\xbb\xbf"))
        for script in SCRIPTS:
            self.assertFalse(script.read_bytes().startswith(b"\xef\xbb\xbf"))
            self.assertNotIn(b"\r\n", script.read_bytes())
        for platform in ("macos", "windows", "linux"):
            readme = ROOT / platform / "README.md"
            text = readme.read_text()
            for name in NAMES:
                self.assertIn(f"`{name}`", text)
            for asset in re.findall(r'src="(assets/icons/[^\"]+)"', text):
                self.assertTrue((readme.parent / asset).is_file(), asset)
            old_guides = [line for line in text.splitlines() if '`mcp-atlassian`이 연결 실패' in line]
            self.assertFalse(old_guides, '\n'.join(json.dumps(line, ensure_ascii=False) for line in old_guides))


if __name__ == "__main__":
    unittest.main()
