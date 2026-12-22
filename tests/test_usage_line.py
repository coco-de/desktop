"""usage-line: 배포 목록과 플러그인 이름이 맞는지, 설치 블록이 멱등이고 실패해도 계속 가는지 검증한다."""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLUGIN_ID = 'usage-line@cocode-desktop'
HELPERS = 'ok() { echo "  ✓ $*"; }; warn() { echo "  ⚠ $*"; }\n'
STUB = '''#!/bin/sh
echo "$*" >> "$CALLS"
case "$*" in
  "plugin list") [ "$INSTALLED" = 1 ] && echo "usage-line@cocode-desktop"; exit 0 ;;
esac
exit "$RC"
'''


def run(script, installed, rc):
    source = (ROOT / script).read_text(encoding='utf-8')
    start = source.index('  # 사용량 표시(usage-line):')
    block = source[start:source.index('  # atlassian(jira):', start)]
    with tempfile.TemporaryDirectory() as tmp:
        stub, calls = Path(tmp, 'claude'), Path(tmp, 'calls')
        stub.write_text(STUB)
        stub.chmod(0o755)
        env = {**os.environ, 'PATH': f"{tmp}:{os.environ['PATH']}", 'CALLS': str(calls),
               'INSTALLED': str(int(installed)), 'RC': str(rc)}
        done = subprocess.run(['bash', '-euo', 'pipefail', '-c', HELPERS + block + '\necho 계속'],
                              env=env, capture_output=True, text=True)
        return done, calls.read_text()


class UsageLineTest(unittest.TestCase):
    def test_marketplace_points_at_the_plugin(self):
        market = json.loads((ROOT / '.claude-plugin/marketplace.json').read_text())
        entry = next(p for p in market['plugins'] if p['name'] == 'usage-line')
        plugin = json.loads((ROOT / entry['source'] / '.claude-plugin/plugin.json').read_text())
        self.assertEqual(f"{plugin['name']}@{market['name']}", PLUGIN_ID)

    def test_install_update_and_failure(self):
        for script in ('macos/mac-setup.sh', 'linux/linux-setup.sh'):
            with self.subTest(script):
                done, calls = run(script, installed=False, rc=0)
                self.assertIn(f'plugin install {PLUGIN_ID} --scope user', calls)
                self.assertIn('✓ usage-line', done.stdout)

                done, calls = run(script, installed=True, rc=0)
                self.assertNotIn('plugin install', calls)
                self.assertIn(f'plugin update {PLUGIN_ID}', calls)

                done, _ = run(script, installed=False, rc=1)
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertIn('⚠ usage-line 설치 실패', done.stdout)
                self.assertIn('계속', done.stdout)


if __name__ == '__main__':
    unittest.main()
