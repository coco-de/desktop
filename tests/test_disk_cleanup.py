"""디스크 자동 정리(macos/disk-cleanup) 회귀 검사.

임시 HOME · 임시 폴더에 실제 폴더를 만들고 수정 시각을 바꿔 가며, 스크립트가 '쓰는 중이거나
최근에 바뀐 것은 남기고, 오래 쓰지 않은 것만 지우는지'를 확인한다. Docker 정리는 docker·colima 를
가짜 명령으로 바꿔 끼워 어떤 명령을 어떤 인자로 부르는지만 본다 — 진짜 Docker 는 건드리지 않는다.
"""
import contextlib
from datetime import datetime, timezone
import importlib.util
import io
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLEANUP = ROOT / 'macos/disk-cleanup'
SETUP = ROOT / 'macos/mac-setup.sh'
JOBS = {
    'dart-tmp-cleanup': ('cleanup-dart-tmp.sh', 900),
    'runner-cache-cleanup': ('cleanup-runner-cache.sh', {'Hour': 4, 'Minute': 10}),
    'docker-disk-cleanup': ('cleanup-docker-disk.sh', {'Hour': 4, 'Minute': 40}),
    'disk-space-watch': ('watch-disk-space.sh', 3600),
    'runner-cache-dedupe': ('dedupe-runner-cache.sh', {'Hour': 5, 'Minute': 10}),
}
HELPERS = ('dedupe-runner-cache.py',)      # 작업 스크립트가 옆에서 부르는 보조 파일 (launchd 작업은 아니다)
MINUTE = 60
HOUR = 3600
DAY = 24 * HOUR


def set_age(path, age_s):
    """path 아래 모든 항목의 수정 시각을 age_s 초 전으로 맞춘다 (폴더는 자식을 다 맞춘 뒤에)."""
    t = time.time() - age_s
    for dirpath, _, filenames in os.walk(path, topdown=False):
        for name in filenames:
            os.utime(os.path.join(dirpath, name), (t, t))
        os.utime(dirpath, (t, t))


def make_tree(path, age_s):
    """파일 두 개짜리 폴더를 만들고 전부 age_s 초 전에 바뀐 것으로 만든다."""
    (path / 'sub').mkdir(parents=True, exist_ok=True)
    (path / 'a.bin').write_bytes(b'x' * 4096)
    (path / 'sub' / 'b.bin').write_bytes(b'y' * 4096)
    set_age(path, age_s)


def touch_now(file_path):
    """파일 하나만 방금 바뀐 것으로 — 부모 폴더의 수정 시각은 그대로 남는다."""
    now = time.time()
    os.utime(file_path, (now, now))


def hold(*args):
    """명령줄에 args 를 가진 채 기다리는 프로세스 — '누가 쓰는 중' 을 흉내 낸다."""
    return subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(120)', *map(str, args)])


def hold_open(file_path):
    """file_path 를 열어 둔 채 기다리는 프로세스 (명령줄에는 경로가 없다)."""
    code = 'import sys, time; f = open(sys.stdin.readline().strip()); print("open", flush=True); time.sleep(120)'
    proc = subprocess.Popen([sys.executable, '-c', code], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    proc.stdin.write(f'{file_path}\n')
    proc.stdin.flush()
    proc.stdout.readline()
    return proc


def stop(*procs):
    for proc in procs:
        proc.kill()
        proc.wait()
        for stream in (proc.stdin, proc.stdout):
            if stream:
                stream.close()


class DartTmpCleanupTests(unittest.TestCase):
    def run_script(self, tmp_root, home, extra_env=None):
        env = dict(os.environ, HOME=str(home), CLEANUP_TMP_DIR=str(tmp_root), **(extra_env or {}))
        return subprocess.run(['sh', str(CLEANUP / 'cleanup-dart-tmp.sh')], env=env,
                              capture_output=True, text=True, timeout=120)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name) / 'T'
        self.home = Path(self.temp.name) / 'home'
        self.root.mkdir()
        self.home.mkdir()

    def tearDown(self):
        self.temp.cleanup()

    def test_age_guard_keeps_recent_and_removes_idle(self):
        """예전 판은 기준 시각을 'T' 로 이어 적어 macOS find 가 다른 시각으로 읽었고, 이 검사에서 5분 전 폴더를 지웠다."""
        make_tree(self.root / 'dart_test.kernel.fresh', 5 * MINUTE)    # 70분 미만 → 남김
        make_tree(self.root / 'dart_test.kernel.idle', 2 * HOUR)       # 70분 초과 → 지움
        make_tree(self.root / 'flutter_tools.recent', 2 * HOUR)        # 6시간 미만 → 남김
        make_tree(self.root / 'flutter_tools.idle', 7 * HOUR)          # 6시간 초과 → 지움
        make_tree(self.root / 'unrelated.cache', 30 * DAY)             # 대상 아님 → 남김
        inside = self.root / 'dart_test.kernel.inside'                 # 맨 위는 오래됐지만 안쪽이 방금 바뀜 → 남김
        make_tree(inside, 3 * HOUR)
        touch_now(inside / 'sub' / 'b.bin')

        result = self.run_script(self.root, self.home)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(sorted(p.name for p in self.root.iterdir()),
                         ['dart_test.kernel.fresh', 'dart_test.kernel.inside',
                          'flutter_tools.recent', 'unrelated.cache'])
        self.assertIn('회수', result.stdout)

    def test_still_cleans_when_temp_files_cannot_be_created(self):
        """디스크가 꽉 차 임시 파일을 못 만들어도 정리해야 한다 — 예전 판은 그 회차를 통째로 건너뛰었다."""
        make_tree(self.root / 'dart_test.kernel.idle', 2 * HOUR)

        result = self.run_script(self.root, self.home, {'TMPDIR': str(Path(self.temp.name) / 'no-such-dir')})

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.root / 'dart_test.kernel.idle').exists())

    def test_in_use_and_owner_running_are_kept(self):
        make_tree(self.root / 'dart_test.kernel.busy', 3 * HOUR)       # 명령줄이 가리킴 → 남김
        owned = self.root / 'dart_test.kernel.owned'                   # 만든 러너에서 dart test 실행 중 → 남김
        make_tree(owned, 3 * HOUR)
        (owned / 'test.dart').write_text("import '/Users/<you>/actions/runner-example/_work/app/app/test/a_test.dart';\n")
        set_age(owned, 3 * HOUR)
        make_tree(self.root / 'dart_test.kernel.orphan', 3 * HOUR)     # 아무도 안 씀 → 지움
        procs = [hold(self.root / 'dart_test.kernel.busy'), hold('actions/runner-example', 'dart', 'test')]
        try:
            result = self.run_script(self.root, self.home)
        finally:
            stop(*procs)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(sorted(p.name for p in self.root.iterdir()),
                         ['dart_test.kernel.busy', 'dart_test.kernel.owned'])


class RunnerCacheCleanupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name) / 'home'
        idle, mid, old = 100 * HOUR, 5 * DAY, 20 * DAY
        actions = self.home / 'actions'
        runner = actions / 'runA'
        (runner / '_work').mkdir(parents=True)
        (runner / '.runner').write_text('{}')
        xcode = self.home / 'Library/Developer/Xcode'

        self.removed = [
            self.home / '.pub-cache-runA',
            self.home / '.gradle-runA',
            actions / '_cache637' / 'pub-runA',
            xcode / 'DerivedData-runA',
            xcode / 'Archives-runA.xcarchive',
            runner / '_work' / 'repoOld',                       # 14일 넘게 안 씀
        ]
        self.kept = [
            self.home / '.pub-cache-shared',                    # 여러 러너가 함께 씀
            actions / '_cache637' / 'pub-shared',
            actions / '_cache637' / 'gradle',                   # 러너별 사본이 아님
            xcode / 'DerivedData',                              # 개인 Xcode 캐시
            xcode / 'DerivedData-notarunner',                   # 러너 이름이 아님
            runner / '_work' / 'repoMid',                       # 5일 — 작업 폴더는 14일 기준
            runner / '_work' / '_tool',                         # 러너 내부 폴더
            actions / 'notarunner' / '_work' / 'repoOld',       # .runner 가 없는 폴더
        ]
        for path in self.removed + self.kept:
            make_tree(path, old if '_work' in str(path) else idle)
        set_age(runner / '_work' / 'repoMid', mid)

        # 맨 위 폴더는 오래됐지만 안쪽은 방금 쓴 캐시 — 예전 판은 맨 위 시각만 보고 지웠다
        self.inside = self.home / '.pub-cache-runB'
        make_tree(self.inside, idle)
        touch_now(self.inside / 'sub' / 'b.bin')
        self.active_checkout = runner / '_work' / 'repoActive'
        make_tree(self.active_checkout, old)
        touch_now(self.active_checkout / 'a.bin')

        self.busy_cmdline = self.home / '.pub-cache-runC'       # 명령줄이 가리킴
        make_tree(self.busy_cmdline, idle)
        self.busy_open = self.home / '.gradle-runD'             # 안의 파일이 열려 있음
        make_tree(self.busy_open, idle)

    def tearDown(self):
        self.temp.cleanup()

    def run_script(self, dry=False):
        env = dict(os.environ, HOME=str(self.home))
        if dry:
            env['DRY_RUN'] = '1'
        return subprocess.run(['sh', str(CLEANUP / 'cleanup-runner-cache.sh')], env=env,
                              capture_output=True, text=True, timeout=300)

    def test_removes_only_idle_runner_copies(self):
        procs = [hold(self.busy_cmdline), hold_open(self.busy_open / 'sub' / 'b.bin')]
        try:
            result = self.run_script()
        finally:
            stop(*procs)

        self.assertEqual(result.returncode, 0, result.stderr)
        for path in self.removed:
            self.assertFalse(path.exists(), f'지워야 함: {path.relative_to(self.home)}')
        for path in self.kept + [self.inside, self.active_checkout, self.busy_cmdline]:
            self.assertTrue(path.exists(), f'남겨야 함: {path.relative_to(self.home)}')
        if shutil.which('lsof'):
            self.assertTrue(self.busy_open.exists(), '열린 파일이 있는 캐시는 남겨야 함')
        self.assertIn('회수', result.stdout)

    def test_dry_run_lists_without_deleting(self):
        result = self.run_script(dry=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        for path in self.removed:
            self.assertTrue(path.exists())
            self.assertIn(f'[dry] {path.relative_to(self.home)}', result.stdout)
        self.assertNotIn('pub-cache-runB', result.stdout)
        self.assertNotIn('회수', result.stdout)


def load_engine():
    """dedupe-runner-cache.py 를 모듈로 읽는다 (물리 배치를 직접 비교해 '정말 블록을 나눠 쓰는지' 확인하려고)."""
    spec = importlib.util.spec_from_file_location('dedupe_runner_cache', CLEANUP / 'dedupe-runner-cache.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@unittest.skipUnless(sys.platform == 'darwin', 'APFS 복제(clonefile)는 macOS 에만 있다')
class RunnerCacheDedupeTests(unittest.TestCase):
    """러너마다 따로 받은 같은 파일을 복제본으로 합치되, 쉬는 러너의 내용이 같은 파일만 바꾸는지 본다."""
    RUNNERS = ('runA', 'runB', 'runC')

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name) / 'home'
        self.tmpdir = Path(self.temp.name) / 'tmp'       # 러너별 pub 캐시를 찾는 임시 폴더 — 진짜 /private/tmp 가 섞이지 않게
        self.tmpdir.mkdir()
        self.engine = load_engine()
        self.big = os.urandom(2 * 1024 * 1024)
        for i, name in enumerate(self.RUNNERS):
            runner = self.home / 'actions' / name
            runner.mkdir(parents=True)
            (runner / '.runner').write_text('{}')
            sdk = self.sdk(name)
            self.write(sdk / 'lib/big.bin', self.big, mtime=1_700_000_000 + i * 1000)    # 러너마다 mtime 이 다르다
            self.write(sdk / 'lib/small.txt', b'same small file\n')
            self.write(sdk / 'lib/run.sh', b'#!/bin/sh\necho hi\n', mode=0o644 if name == 'runB' else 0o755)
            self.write(sdk / 'lib/diff.bin', os.urandom(4096))                           # 크기만 같고 내용은 다르다
            self.write(sdk / 'lib/empty', b'')
            self.write(sdk / 'lib/lockfile', b'lock-content\n')                          # 쓰는 중 바뀌는 이름
            self.write(sdk / '_temp/scratch.bin', self.big)                              # 임시 폴더
            os.symlink('big.bin', sdk / 'lib/sym')
        self.write(self.sdk('runA') / 'lib/hl1', b'hardlinked' * 1000)                   # 하드링크 쌍 (A 안에서)
        os.link(self.sdk('runA') / 'lib/hl1', self.sdk('runA') / 'lib/hl2')
        self.write(self.sdk('runB') / 'lib/hl1', b'hardlinked' * 1000)
        self.write(self.sdk('runA') / 'lib/only_a.bin', b'only a')                       # 한 사본에만 있다
        self.before = self.inodes()

    def tearDown(self):
        self.temp.cleanup()

    def sdk(self, name):
        return self.home / 'actions' / name / '_work/_tool/flutter/stable-1/flutter'

    @staticmethod
    def write(path, data, mode=0o644, mtime=None):
        """mtime 을 안 주면 1시간 전 — 기본 '최근에 바뀐 파일은 건너뜀' 기준(10분)에 안 걸리게."""
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        path.chmod(mode)
        t = int((mtime if mtime is not None else time.time() - 3600) * 10**9)
        os.utime(path, ns=(t, t))

    def inodes(self):
        return {str(p): os.lstat(p).st_ino for p in self.home.rglob('*') if p.is_file() or p.is_symlink()}

    def same_blocks(self, a, b):
        """두 파일이 디스크 블록을 나눠 쓰는가 (복제본이면 물리 배치가 같다)."""
        sig_a = self.engine.physical_signature(str(a), os.stat(a).st_size)
        sig_b = self.engine.physical_signature(str(b), os.stat(b).st_size)
        return sig_a is not None and sig_a == sig_b

    def assertUntouched(self, path):
        self.assertEqual(os.lstat(path).st_ino, self.before[str(path)], f'바뀌면 안 됨: {path.relative_to(self.home)}')

    def run_engine(self, *extra, apply=True):
        cmd = [sys.executable, '-I', str(CLEANUP / 'dedupe-runner-cache.py'), '--home', str(self.home),
               '--tmp-dir', str(self.tmpdir), '--min-age', '0', '--workers', '2', *extra]
        if apply:
            cmd.append('--apply')
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        self.assertEqual(result.returncode, 0, result.stderr)
        line = [l for l in result.stdout.splitlines() if l.startswith('RESULT ')][-1]
        return {k: v for k, v in (kv.split('=', 1) for kv in line.split()[1:])}

    def run_wrapper(self, dry=False):
        env = dict(os.environ, HOME=str(self.home), DEDUPE_PYTHON=sys.executable, DEDUPE_MIN_AGE='0',
                   DEDUPE_TMP_DIR=str(self.tmpdir), DEDUPE_WORKERS='2')
        if dry:
            env['DRY_RUN'] = '1'
        return subprocess.run(['sh', str(CLEANUP / 'dedupe-runner-cache.sh')], env=env,
                              capture_output=True, text=True, timeout=180)

    def test_merges_identical_files_and_leaves_everything_else_alone(self):
        result = self.run_engine()

        self.assertEqual(result['replaced'], '6')                # big · small · run.sh 를 B · C 에서
        for rel in ('lib/big.bin', 'lib/small.txt', 'lib/run.sh'):
            original = self.sdk('runA') / rel
            self.assertUntouched(original)                        # 원본은 그대로
            for name in ('runB', 'runC'):
                copy = self.sdk(name) / rel
                self.assertEqual(copy.read_bytes(), original.read_bytes())
                self.assertTrue(self.same_blocks(original, copy), f'블록을 나눠 써야 함: {name}/{rel}')
                self.assertNotEqual(os.lstat(copy).st_ino, self.before[str(copy)])
        # 각 사본이 자기 모드·mtime 을 그대로 가진다
        for i, name in enumerate(self.RUNNERS):
            self.assertEqual(os.stat(self.sdk(name) / 'lib/big.bin').st_mtime_ns, (1_700_000_000 + i * 1000) * 10**9)
        self.assertEqual(os.stat(self.sdk('runB') / 'lib/run.sh').st_mode & 0o777, 0o644)
        self.assertEqual(os.stat(self.sdk('runC') / 'lib/run.sh').st_mode & 0o777, 0o755)
        # 건드리면 안 되는 것
        for name in self.RUNNERS:
            for rel in ('lib/diff.bin', 'lib/empty', 'lib/lockfile', '_temp/scratch.bin', 'lib/sym'):
                self.assertUntouched(self.sdk(name) / rel)
        self.assertTrue(os.path.islink(self.sdk('runB') / 'lib/sym'))
        self.assertEqual(os.stat(self.sdk('runA') / 'lib/hl1').st_nlink, 2)
        self.assertTrue(os.path.samefile(self.sdk('runA') / 'lib/hl1', self.sdk('runA') / 'lib/hl2'))
        self.assertUntouched(self.sdk('runB') / 'lib/hl1')
        self.assertFalse([p for p in self.home.rglob('.dd*')], '임시 파일이 남으면 안 됨')

    def test_second_run_reads_nothing_new(self):
        first = self.run_engine()
        second = self.run_engine()

        self.assertEqual(second['replaced'], '0')
        self.assertGreaterEqual(int(second['already_shared']), 6)
        self.assertLess(int(second['hashed_bytes']), int(first['hashed_bytes']) // 10,
                        '이미 합쳐진 파일은 다시 읽지 않아야 함')

    def test_runner_running_a_job_is_never_modified(self):
        busy = hold(self.home / 'actions/runB/bin/Runner.Worker', 'spawnclient')
        try:
            result = self.run_engine()
        finally:
            stop(busy)

        for rel in ('lib/big.bin', 'lib/small.txt', 'lib/run.sh'):
            source = self.sdk('runB') / rel
            self.assertUntouched(source)                          # 일하는 러너 B 는 원본으로만 쓰인다
            for name in ('runA', 'runC'):
                self.assertTrue(self.same_blocks(source, self.sdk(name) / rel), f'{name}/{rel}')
        self.assertEqual(result['replaced'], '6')

    def test_runner_that_is_busy_only_with_another_runners_job_is_not_confused(self):
        """runBB 의 잡은 이름이 비슷한 runB 를 바쁘게 만들지 않는다 (경로 끝의 / 까지 비교)."""
        busy = hold(self.home / 'actions/runBB/bin/Runner.Worker')
        try:
            result = self.run_engine()
        finally:
            stop(busy)

        self.assertEqual(result['replaced'], '6')

    def test_shared_cache_is_only_a_source(self):
        pkg = 'hosted/pub.dev/pkg-1.0.0/lib/a.dart'
        for name in ('.pub-cache-shared', '.pub-cache-runA', '.pub-cache-runB'):
            self.write(self.home / name / pkg, b'class A {}\n' * 200)
            self.write(self.home / name / 'hosted/pub.dev/.cache/pkg-versions.json', b'{"versions":[]}\n' * 50)
            self.write(self.home / name / '_temp/scratch', b'tmp\n' * 100)
        before = self.inodes()

        self.run_engine()

        shared = self.home / '.pub-cache-shared' / pkg
        self.assertEqual(os.lstat(shared).st_ino, before[str(shared)], '공용 캐시는 바뀌면 안 됨')
        for name in ('.pub-cache-runA', '.pub-cache-runB'):
            copy = self.home / name / pkg
            self.assertNotEqual(os.lstat(copy).st_ino, before[str(copy)])
            self.assertTrue(self.same_blocks(shared, copy))
            for rel in ('hosted/pub.dev/.cache/pkg-versions.json', '_temp/scratch'):
                path = self.home / name / rel
                self.assertEqual(os.lstat(path).st_ino, before[str(path)], f'대상이 아님: {name}/{rel}')

    def test_recently_changed_files_wait_for_a_later_run(self):
        pkg = 'hosted/pub.dev/fresh-1.0.0/lib/f.dart'
        for name in ('.pub-cache-runA', '.pub-cache-runB'):
            self.write(self.home / name / pkg, b'fresh\n' * 300, mtime=time.time())
        before = self.inodes()

        skipped = self.run_engine('--min-age', '600')
        self.assertGreaterEqual(int(skipped['skipped_recent']), 1)
        for name in ('.pub-cache-runA', '.pub-cache-runB'):
            path = self.home / name / pkg
            self.assertEqual(os.lstat(path).st_ino, before[str(path)])

        self.run_engine('--min-age', '0')                            # 10분이 지났다고 치면 이번엔 합친다
        self.assertTrue(self.same_blocks(self.home / '.pub-cache-runA' / pkg, self.home / '.pub-cache-runB' / pkg))

    def test_gradle_only_downloaded_artifacts_are_merged(self):
        jar = 'caches/modules-2/files-2.1/org.example/lib/1.0/abc123/lib-1.0.jar'
        untouched = ['caches/8.0/fileHashes/fileHashes.bin',            # Gradle 이 제자리에서 고쳐 쓰는 DB
                     'caches/modules-2/metadata-2.1/descriptors.bin',
                     'daemon/8.0/daemon.out.log',
                     'caches/8.0/cache.properties',
                     'caches/8.0/transforms/0a1b/metadata.bin']
        transformed = 'caches/8.0/transforms/0a1b/transformed/classes.jar'      # Gradle 8 부터 버전 폴더 안에 있다
        for name in ('.gradle-runA', '.gradle-runB'):
            self.write(self.home / name / jar, b'PK jar bytes ' * 5000)
            self.write(self.home / name / transformed, b'PK transformed ' * 5000)
            for rel in untouched:
                self.write(self.home / name / rel, b'same bytes ' * 100)
        before = self.inodes()

        self.run_engine()

        for rel in (jar, transformed):
            self.assertTrue(self.same_blocks(self.home / '.gradle-runA' / rel, self.home / '.gradle-runB' / rel), rel)
        for name in ('.gradle-runA', '.gradle-runB'):
            for rel in untouched:
                path = self.home / name / rel
                self.assertEqual(os.lstat(path).st_ino, before[str(path)], f'대상이 아님: {name}/{rel}')

    def test_same_layout_is_never_taken_as_proof_of_same_content(self):
        """복제본을 제자리에서 고치면 디스크에 내려쓰기 전까지 물리 배치가 원래와 같게 나온다. 그 순간을 흉내 내
        runA 와 runB 의 배치가 같다고 답하게 하고, runB 만 내용을 바꿔 둔다."""
        original, edited = b'o' * 8192, b'e' * 8192
        real = self.engine.physical_signature
        self.engine.physical_signature = lambda path, size: (
            'same' if path.endswith('x.bin') and '/runC/' not in path else real(path, size))
        for third in (original, edited):
            with self.subTest(third=third[:1]):
                files = {name: self.sdk(name) / 'lib/x.bin' for name in self.RUNNERS}
                content = {'runA': original, 'runB': edited, 'runC': third}
                for name, path in files.items():
                    self.write(path, content[name])
                busy = hold(self.home / 'actions/runB/bin/Runner.Worker')
                try:
                    with contextlib.redirect_stdout(io.StringIO()):
                        self.engine.main(['--apply', '--home', str(self.home), '--tmp-dir', str(self.tmpdir),
                                          '--min-age', '0'])
                finally:
                    stop(busy)
                for name, path in files.items():
                    self.assertEqual(path.read_bytes(), content[name], f'내용이 바뀌면 안 됨: {name}')

    def test_recently_changed_file_is_not_used_as_a_source(self):
        rel = 'lib/y.bin'
        for name in self.RUNNERS:
            self.write(self.sdk(name) / rel, b'y' * 8192, mtime=time.time() if name == 'runA' else None)
        before = self.inodes()

        self.run_engine('--min-age', '600')

        fresh, b, c = (self.sdk(name) / rel for name in self.RUNNERS)
        self.assertEqual(os.lstat(fresh).st_ino, before[str(fresh)])
        self.assertFalse(self.same_blocks(fresh, b))
        self.assertTrue(self.same_blocks(b, c))

    def test_folder_times_survive_so_unused_sdks_still_age(self):
        """cleanup-runner-cache.sh 는 7일 동안 안 바뀐 SDK 를 지운다 — 합치기가 그 시계를 되돌리면 안 된다."""
        week_ago = time.time() - 8 * DAY
        folders = [self.sdk(name) / 'lib' for name in self.RUNNERS]
        for folder in folders:
            os.utime(folder, (week_ago, week_ago))
        before = [os.stat(folder).st_mtime_ns for folder in folders]

        self.assertEqual(self.run_engine('--workers', '8')['replaced'], '6')

        self.assertEqual([os.stat(folder).st_mtime_ns for folder in folders], before)

    def test_leftovers_of_an_interrupted_run_are_removed(self):
        gone = subprocess.Popen(['true'])
        gone.wait()
        stale = self.sdk('runB') / f'lib/.dd{gone.pid}_1_2'
        alive = self.sdk('runB') / f'lib/.dd{os.getpid()}_1_2'
        for path in (stale, alive):
            self.write(path, b'leftover')

        self.run_engine(apply=False)
        self.assertTrue(stale.exists(), '미리 보기는 아무것도 지우지 않는다')
        self.assertEqual(self.run_engine()['stale_temps'], '1')

        self.assertFalse(stale.exists())
        self.assertTrue(alive.exists(), '만든 프로세스가 살아 있으면 남긴다')

    def test_cache_named_after_the_registered_runner_name(self):
        """폴더 이름과 등록된 이름(agentName)이 다른 러너의 캐시도 주인을 찾는다."""
        (self.home / 'actions/runA/.runner').write_text('\ufeff{"agentName": "runA-2"}', encoding='utf-8')
        (self.home / 'actions/runC/.runner').write_text('{"agentName": "runB"}')
        for name in ('.pub-cache-runA-2', '.pub-cache-runB'):
            (self.home / name).mkdir()

        _, families = self.engine.discover(str(self.home), str(self.tmpdir))

        pub = {os.path.basename(r.path): r.owner for f in families if f.name == 'pub' for r in f.roots}
        self.assertEqual(pub['.pub-cache-runA-2'], 'runA')
        self.assertIsNone(pub['.pub-cache-runB'], '두 러너에 걸리는 이름이면 읽기만 한다')

    def test_dry_run_counts_without_changing_anything(self):
        result = self.run_wrapper(dry=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.inodes(), self.before)
        self.assertIn('[dry] 바꿀 파일 6개', result.stdout)
        self.assertNotIn('중복 제거 파일', result.stdout)

    def test_wrapper_writes_one_line_only_when_something_changed(self):
        first = self.run_wrapper()
        second = self.run_wrapper()

        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertIn('중복 제거 파일 6개', first.stdout)
        self.assertEqual(first.stdout.count('\n'), 1)
        self.assertEqual(second.stdout, '')                          # 바꿀 것이 없으면 기록도 없다
        self.assertFalse((self.home / 'Library/Caches/im.cocode.runner-cache-dedupe.lock').exists(), '잠금이 남으면 안 됨')

    def test_does_nothing_without_two_runners(self):
        for name in ('runB', 'runC'):
            (self.home / 'actions' / name / '.runner').unlink()

        result = self.run_wrapper()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, '')
        deregistered = {str(self.home / 'actions' / name / '.runner') for name in ('runB', 'runC')}
        self.assertEqual(self.inodes(), {k: v for k, v in self.before.items() if k not in deregistered})
        shutil.rmtree(self.home / 'actions')                         # 러너가 아예 없는 맥도 조용히 끝난다
        self.assertEqual(self.run_wrapper().stdout, '')

    def test_owner_of_a_cache_is_the_longest_matching_runner_name(self):
        for name in ('a-b', 'b'):
            (self.home / 'actions' / name).mkdir(parents=True)
            (self.home / 'actions' / name / '.runner').write_text('{}')
        (self.home / '.pub-cache-a-b').mkdir()
        (self.home / '.pub-cache-b').mkdir()

        runners, families = self.engine.discover(str(self.home), str(self.tmpdir))

        pub = {os.path.basename(r.path): r.owner for f in families if f.name == 'pub' for r in f.roots}
        self.assertEqual(pub['.pub-cache-a-b'], 'a-b')
        self.assertEqual(pub['.pub-cache-b'], 'b')


class RunnerSdkAndCapTests(unittest.TestCase):
    """안 쓰는 Flutter SDK 와, 매일 써서 계속 자라는 러너별 캐시의 상한."""

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name) / 'home'
        self.actions = self.home / 'actions'
        for name, config in (('runA', '\ufeff{\n  "agentName": "runA-2"\n}'), ('runB', '{}')):
            (self.actions / name / '_work').mkdir(parents=True)
            (self.actions / name / '.runner').write_text(config)

    def tearDown(self):
        self.temp.cleanup()

    def sdk(self, runner, name, age=20 * DAY):
        path = self.actions / runner / '_work/_tool/flutter' / name
        make_tree(path, age)
        return path

    def pin(self):
        repo = self.actions / 'runB/_work/app/app'
        (repo / '.github/workflows').mkdir(parents=True)
        (repo / '.fvmrc').write_text('{\n  "flutter": "3.50.0"\n}\n')
        (repo / '.github/workflows/ci.yml').write_text('env:\n  FLUTTER_VERSION: "3.50.1"\n')

    def run_script(self, **extra):
        env = dict(os.environ, HOME=str(self.home), **extra)
        result = subprocess.run(['sh', str(CLEANUP / 'cleanup-runner-cache.sh')], env=env,
                                capture_output=True, text=True, timeout=300)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_removes_only_sdk_versions_no_checkout_uses(self):
        self.pin()
        # 다른 러너의 저장소가 쓰는 버전도 남긴다
        kept = [self.sdk('runA', 'stable-3.50.0-arm64'), self.sdk('runA', 'stable-3.50.1-arm64'),
                self.sdk('runA', 'stable-3.44.0-arm64', 2 * DAY), self.sdk('runA', 'custom')]
        unused = self.sdk('runA', 'stable-3.41.0-arm64')

        self.assertIn('stable-3.41.0-arm64', self.run_script(DRY_RUN='1'))
        self.assertTrue(unused.exists())
        self.run_script()

        self.assertFalse(unused.exists())
        for path in kept:
            self.assertTrue(path.exists(), f'남겨야 함: {path.name}')

    def test_keeps_every_sdk_when_no_version_is_known(self):
        path = self.sdk('runA', 'stable-3.41.0-arm64')
        self.run_script()
        self.assertTrue(path.exists())

    def test_keeps_sdk_while_that_runner_has_a_job(self):
        self.pin()
        path = self.sdk('runA', 'stable-3.41.0-arm64')
        proc = hold(self.actions / 'runA/bin/Runner.Worker')
        try:
            self.run_script()
        finally:
            stop(proc)
        self.assertTrue(path.exists())

    def test_cap_empties_only_large_idle_caches(self):
        large = self.home / '.gradle-runA-2'                    # 폴더 이름과 다른 등록 이름으로도 찾는다
        make_tree(large, 2 * HOUR)
        fresh = self.home / '.pub-cache-runA'                   # 방금 바뀜 → 남김
        make_tree(fresh, 2 * HOUR)
        touch_now(fresh / 'sub/b.bin')
        shared = self.home / '.pub-cache-shared'
        make_tree(shared, 2 * HOUR)

        self.run_script()                                       # 기본 상한 아래 → 전부 남김
        self.assertTrue(large.exists())
        self.run_script(GRADLE_MAX_GB='0', PUB_MAX_GB='0')

        self.assertFalse(large.exists())
        self.assertTrue(fresh.exists())
        self.assertTrue(shared.exists())
        self.assertEqual(list(self.home.glob('.*reaping')), [])


class DiskSpaceWatchTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        root = Path(self.temp.name)
        self.home = root / 'home'
        (self.home / 'Library/Logs').mkdir(parents=True)
        self.log = self.home / 'Library/Logs/disk-space-watch.log'
        self.calls = root / 'calls.log'
        self.bin = root / 'bin'
        self.bin.mkdir()
        for name, body in (('df', 'echo header; echo "disk 1048576000 0 $((FREE_GB * 1048576)) 0% /"'),
                           ('osascript', 'echo "$*" >> "$STUB_LOG"')):
            (self.bin / name).write_text(f'#!/bin/sh\n{body}\n')
            (self.bin / name).chmod(0o755)

    def tearDown(self):
        self.temp.cleanup()

    def run_script(self, free_gb):
        env = {'HOME': str(self.home), 'PATH': f'{self.bin}:/usr/bin:/bin', 'STUB_LOG': str(self.calls),
               'FREE_GB': str(free_gb)}
        result = subprocess.run(['sh', str(CLEANUP / 'watch-disk-space.sh')], env=env,
                                capture_output=True, text=True, timeout=30)
        self.assertEqual((result.returncode, result.stderr), (0, ''))
        return result.stdout

    def alerts(self):
        return self.calls.read_text().count('디스크가 부족') if self.calls.exists() else 0

    def test_alerts_once_until_space_recovers(self):
        self.assertIn('여유 500GB (50%)', self.run_script(500))
        self.assertEqual(self.alerts(), 0)
        self.run_script(150)
        self.run_script(140)
        self.assertEqual(self.alerts(), 1)                      # 24시간 안에는 다시 알리지 않는다
        self.run_script(500)
        self.run_script(150)
        self.assertEqual(self.alerts(), 2)                      # 회복했다가 다시 부족해지면 바로 알린다

    def test_reports_change_from_a_day_ago(self):
        def line(hours, gb):
            return time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(time.time() - hours * HOUR)) + f' 여유 {gb}GB (60%)\n'
        self.log.write_text(line(72, 900) + line(24, 600) + line(1, 510))
        self.assertIn('24시간 변화 -100GB', self.run_script(500))


STUB_DOCKER = r'''#!/bin/sh
echo "docker $*" >> "$STUB_LOG"
case "$1 $2" in
  "volume ls") cat "$STUB_VOLUMES" ;;
  "volume inspect") awk -v n="$5" '$1 == n { print $2 }' "$STUB_VOLUMES_CREATED" ;;
esac
exit 0
'''
STUB_COLIMA = r'''#!/bin/sh
echo "colima $*" >> "$STUB_LOG"
[ "$1" = status ] && exit "${STUB_COLIMA_STATUS:-0}"
exit 0
'''


class DockerDiskCleanupTests(unittest.TestCase):
    OLD = 'a' * 64
    NEW = 'b' * 64
    OLD_WITH_OFFSET = 'c' * 64

    def run_script(self, colima_status=0, dry=False):
        temp = Path(self.temp.name)
        now = datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
        volumes = {
            self.OLD: '2026-01-01T00:00:00Z',
            self.NEW: now,                                       # 72시간 안 → 남김
            self.OLD_WITH_OFFSET: '2026-01-01T09:00:00+09:00',
            'pgdata': '2026-01-01T00:00:00Z',                    # 이름 붙은 볼륨 → 남김
            'deadbeef': '2026-01-01T00:00:00Z',                  # 64자리가 아님 → 남김
        }
        (temp / 'volumes').write_text(''.join(f'{name}\n' for name in volumes))
        (temp / 'created').write_text(''.join(f'{name} {at}\n' for name, at in volumes.items()))
        env = {
            'HOME': str(temp / 'home'),
            'PATH': f'{self.bin}:/usr/bin:/bin',                 # 진짜 docker·colima 가 섞이지 않게
            'STUB_LOG': str(self.log),
            'STUB_VOLUMES': str(temp / 'volumes'),
            'STUB_VOLUMES_CREATED': str(temp / 'created'),
            'STUB_COLIMA_STATUS': str(colima_status),
        }
        if dry:
            env['DRY_RUN'] = '1'
        result = subprocess.run(['sh', str(CLEANUP / 'cleanup-docker-disk.sh')], env=env,
                                capture_output=True, text=True, timeout=120)
        calls = self.log.read_text().splitlines() if self.log.exists() else []
        return result, calls

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.bin = Path(self.temp.name) / 'bin'
        self.bin.mkdir()
        (Path(self.temp.name) / 'home').mkdir()
        self.log = Path(self.temp.name) / 'calls.log'
        for name, body in (('docker', STUB_DOCKER), ('colima', STUB_COLIMA)):
            (self.bin / name).write_text(body)
            (self.bin / name).chmod(0o755)

    def tearDown(self):
        self.temp.cleanup()

    def test_prunes_old_anonymous_volumes_build_cache_and_trims(self):
        result, calls = self.run_script()

        self.assertEqual(result.returncode, 0, result.stderr)
        removed = sorted(c.split()[-1] for c in calls if c.startswith('docker volume rm'))
        self.assertEqual(removed, [self.OLD, self.OLD_WITH_OFFSET])
        self.assertIn('docker builder prune -af --filter until=72h', calls)
        self.assertIn('colima ssh -- sudo fstrim -a', calls)
        self.assertIn('익명 볼륨 2개 정리', result.stdout)
        # 이미지 · 컨테이너 · 네트워크 · 일괄 prune 은 절대 부르지 않는다
        forbidden = [c for c in calls if re.search(r'\b(image|container|network|system)\b|volume prune', c)]
        self.assertEqual(forbidden, [])

    def test_does_nothing_when_colima_is_off(self):
        result, calls = self.run_script(colima_status=1)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, ['colima status'])

    def test_dry_run_changes_nothing(self):
        result, calls = self.run_script(dry=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        changing = [c for c in calls if c.startswith(('docker volume rm', 'docker builder', 'colima ssh'))]
        self.assertEqual(changing, [])
        self.assertIn(f'[dry] docker volume rm {self.OLD}', result.stdout)
        self.assertNotIn(self.NEW, result.stdout)


class LaunchdJobTests(unittest.TestCase):
    def test_plists_point_at_installed_scripts(self):
        for job, (script, when) in JOBS.items():
            with self.subTest(job=job):
                data = plistlib.loads((CLEANUP / f'im.cocode.{job}.plist').read_bytes())
                self.assertEqual(data['Label'], f'im.cocode.{job}')
                self.assertEqual(data['ProgramArguments'][:2], ['/bin/sh', '-c'])
                self.assertEqual(data['ProgramArguments'][2],
                                 f'$HOME/.local/bin/{script} >> $HOME/Library/Logs/{job}.log 2>&1')
                # 하루 주기를 StartInterval 로 두면 재부팅·재로그인마다 처음부터 다시 세어 며칠씩 안 돌 수 있다
                key, other = 'StartInterval', 'StartCalendarInterval'
                if isinstance(when, dict):
                    key, other = other, key
                self.assertEqual(data[key], when)
                self.assertNotIn(other, data)
                self.assertFalse(data['RunAtLoad'])
                self.assertTrue(os.access(CLEANUP / script, os.X_OK), f'{script} 실행 권한')

    def test_scripts_are_posix_sh_with_lf(self):
        for script, _ in JOBS.values():
            with self.subTest(script=script):
                body = (CLEANUP / script).read_bytes()
                self.assertTrue(body.startswith(b'#!/bin/sh\n'))
                self.assertNotIn(b'\r\n', body)
                result = subprocess.run(['sh', '-n', str(CLEANUP / script)], capture_output=True, text=True)
                self.assertEqual(result.returncode, 0, result.stderr)


class SetupScriptWiringTests(unittest.TestCase):
    """mac-setup.sh 의 9.5단계 본체를 떼어 내 가짜 launchctl·curl 로 돌린다."""

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name) / 'home'
        self.home.mkdir()
        self.log = Path(self.temp.name) / 'calls.log'
        self.loaded = Path(self.temp.name) / 'loaded'
        source = SETUP.read_text()
        jobs = (re.search(r'^DISK_CLEANUP_JOBS=.*$', source, re.M).group(0) + '\n'
                + re.search(r'^DISK_CLEANUP_HELPERS=.*$', source, re.M).group(0))
        bodies = []
        for name in ('install_disk_cleanup', 'disk_cleanup_status'):
            start = source.index(f'{name}() {{')
            bodies.append(source[start:source.index('\n}', start) + 2])
        self.functions = jobs + '\n' + '\n'.join(bodies)

    def tearDown(self):
        self.temp.cleanup()

    def run_install(self, script_dir, curl_ok=True, command='install_disk_cleanup'):
        stubs = r'''
log() { echo "▶ $1"; }
launchctl() {
  echo "launchctl $*" >> "$STUB_LOG"
  case "$1" in
    print) grep -qxF "${2##*/}" "$STUB_LOADED" 2>/dev/null ;;
    bootstrap) p="${3##*/}"; echo "${p%.plist}" >> "$STUB_LOADED" ;;
    bootout) [ -f "$STUB_LOADED" ] && grep -vxF "${2##*/}" "$STUB_LOADED" > "$STUB_LOADED.new"; mv -f "$STUB_LOADED.new" "$STUB_LOADED" 2>/dev/null; return 0 ;;
  esac
}
curl() {
  [ "$STUB_CURL_OK" = 1 ] || return 22
  cp "$STUB_REPO/${2##*/}" "$4"
}
'''
        env = dict(os.environ, HOME=str(self.home), STUB_LOG=str(self.log), STUB_LOADED=str(self.loaded),
                   STUB_REPO=str(CLEANUP), STUB_CURL_OK='1' if curl_ok else '0')
        program = (stubs + f'SCRIPT_DIR="{script_dir}"\nREPO_RAW_BASE=https://example.invalid/macos\n'
                   + self.functions + f'\n{command}\n')
        result = subprocess.run(['bash', '-e'], input=program, text=True, env=env,
                                capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.log.read_text().splitlines() if self.log.exists() else []
        self.log.unlink(missing_ok=True)
        return result.stdout, calls

    def bootstraps(self, calls):
        return sorted(c.split()[-1].rsplit('/', 1)[-1] for c in calls if c.startswith('launchctl bootstrap'))

    def test_install_is_idempotent_and_reloads_only_changed_jobs(self):
        out, calls = self.run_install(ROOT / 'macos')
        self.assertEqual(self.bootstraps(calls), sorted(f'im.cocode.{job}.plist' for job in JOBS))
        for job, (script, _) in JOBS.items():
            installed = self.home / '.local/bin' / script
            self.assertEqual(installed.read_bytes(), (CLEANUP / script).read_bytes())
            self.assertTrue(os.access(installed, os.X_OK))
            self.assertEqual((self.home / f'Library/LaunchAgents/im.cocode.{job}.plist').read_bytes(),
                             (CLEANUP / f'im.cocode.{job}.plist').read_bytes())
            self.assertIn(f'✓ im.cocode.{job} 등록', out)
        for helper in HELPERS:                              # 보조 파일도 같이 깔린다 (실행 권한 포함)
            installed = self.home / '.local/bin' / helper
            self.assertEqual(installed.read_bytes(), (CLEANUP / helper).read_bytes())
            self.assertTrue(os.access(installed, os.X_OK))

        out, calls = self.run_install(ROOT / 'macos')
        self.assertEqual(self.bootstraps(calls), [])
        self.assertEqual(out.count('이미 최신으로 등록됨'), len(JOBS))

        (self.home / '.local/bin/cleanup-docker-disk.sh').write_text('#!/bin/sh\nexit 0\n')
        out, calls = self.run_install(ROOT / 'macos')
        self.assertEqual(self.bootstraps(calls), ['im.cocode.docker-disk-cleanup.plist'])

        # 보조 파일만 낡았다면 파일만 새로 깔고 작업은 다시 올리지 않는다 (스크립트가 매번 새로 읽는다)
        (self.home / '.local/bin/dedupe-runner-cache.py').write_text('# old\n')
        out, calls = self.run_install(ROOT / 'macos')
        self.assertEqual(self.bootstraps(calls), [])
        self.assertEqual((self.home / '.local/bin/dedupe-runner-cache.py').read_bytes(),
                         (CLEANUP / 'dedupe-runner-cache.py').read_bytes())

        out, _ = self.run_install(ROOT / 'macos', command='disk_cleanup_status')
        self.assertIn(f'✓ {len(JOBS)}종 등록됨', out)

    def test_one_liner_downloads_and_failed_download_skips_safely(self):
        out, calls = self.run_install('', curl_ok=False)
        self.assertIn('내려받기 실패', out)
        self.assertEqual(self.bootstraps(calls), [])
        self.assertFalse((self.home / '.local/bin/cleanup-dart-tmp.sh').exists())

        out, _ = self.run_install('', command='disk_cleanup_status')
        self.assertIn(f'0/{len(JOBS)}', out)

        out, calls = self.run_install('', curl_ok=True)
        self.assertEqual(len(self.bootstraps(calls)), len(JOBS))
        self.assertTrue((self.home / '.local/bin/cleanup-dart-tmp.sh').exists())
        for helper in HELPERS:                              # 한 줄 설치에서도 보조 파일을 같은 곳에서 받는다
            self.assertTrue((self.home / '.local/bin' / helper).exists())

    def test_option_and_docs_are_wired(self):
        source = SETUP.read_text()
        self.assertIn('--cleanup-only)', source)
        self.assertRegex(source, r'MODE_COUNT=\$\(\( ENV_ONLY \+ PERMS_ONLY \+ DART_ONLY \+ CLEANUP_ONLY \)\)')
        self.assertRegex(source, r'(?m)^install_disk_cleanup$')         # 전체 설치의 9.5단계 호출
        readme = (ROOT / 'macos/README.md').read_text()
        for job in JOBS:
            self.assertIn(f'im.cocode.{job}', readme)
        self.assertIn('--cleanup-only', readme)
        for platform in ('linux', 'windows'):
            self.assertIn('--cleanup-only', (ROOT / platform / 'README.md').read_text())


if __name__ == '__main__':
    unittest.main()
