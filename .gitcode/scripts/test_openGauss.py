#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""P0 functional checks against the openGauss-Server package.

The package is produced by package_ci_master.sh. This script extracts it,
initializes a single node, and runs stable SQL checks:

- db_connect
- db_version
- db_dml
- db_transaction
"""

import argparse
import logging
import os
import secrets
import shutil
import string
import subprocess
import sys
import tarfile
import tempfile
import time
from datetime import datetime, timedelta

PACKAGE_BASE = (
    "https://download-opengauss.osinfra.cn/archive_test/opengauss_dailybuild/master/openEuler24.03/arm"
)
BUILD_ENTRYPOINT = "/usr/local/bin/entrypoint.sh"

DB_USER = "omm_p0"
DB_PORT = 15432
INSTALL_DIR = "/tmp/og_p0_install"
DATA_DIR = "/tmp/og_p0_data"


def generate_password():
    groups = (string.ascii_uppercase, string.ascii_lowercase, string.digits, "@#%+=")
    chars = [secrets.choice(group) for group in groups for _ in range(3)]
    secrets.SystemRandom().shuffle(chars)
    return "".join(chars)


def shanghai_now():
    try:
        from zoneinfo import ZoneInfo

        return datetime.now(ZoneInfo("Asia/Shanghai"))
    except Exception:
        return datetime.utcnow() + timedelta(hours=8)


def escape_xml(value):
    return (
        str(value)
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
        .replace("'", "&apos;")
    )


def scrub(text, secrets):
    cleaned = text or ""
    for secret in secrets:
        if secret:
            cleaned = cleaned.replace(secret, "***")
    return cleaned[-2000:]


def find_packages(directory, prefix, version, suffixes):
    if not os.path.isdir(directory):
        return []
    found = []
    for name in os.listdir(directory):
        if not name.startswith(prefix) or version not in name:
            continue
        if name.endswith(suffixes):
            found.append(os.path.join(directory, name))
    return sorted(found)


def last_line(text):
    lines = []
    for line in (text or "").splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith(("NOTICE:", "WARNING:", "INFO:")):
            continue
        lines.append(stripped)
    return lines[-1] if lines else ""


def check_connect(db):
    got = last_line(db.query("SELECT 1;"))
    if got != "1":
        return "SELECT 1 返回 {}".format(got or "空")
    return None


def check_version(db):
    got = db.query("SELECT version();")
    if "openGauss" not in got:
        return "version() 未包含 openGauss: {}".format(got or "空")
    return None


def check_dml(db):
    got = last_line(
        db.query(
            "DROP TABLE IF EXISTS p0_dml;"
            "CREATE TABLE p0_dml(id int primary key, val text);"
            "INSERT INTO p0_dml VALUES (1, 'a');"
            "UPDATE p0_dml SET val = 'b' WHERE id = 1;"
            "SELECT val FROM p0_dml WHERE id = 1;"
        )
    )
    if got != "b":
        return "更新后查询返回 {}".format(got or "空")
    got = last_line(db.query("DELETE FROM p0_dml WHERE id = 1; SELECT count(*) FROM p0_dml;"))
    if got != "0":
        return "删除后行数返回 {}".format(got or "空")
    return None


def check_transaction(db):
    db.query("DROP TABLE IF EXISTS p0_tx; CREATE TABLE p0_tx(id int);")
    got = last_line(db.query("BEGIN; INSERT INTO p0_tx VALUES (1); ROLLBACK; SELECT count(*) FROM p0_tx;"))
    if got != "0":
        return "回滚后行数返回 {}".format(got or "空")
    got = last_line(db.query("BEGIN; INSERT INTO p0_tx VALUES (1); COMMIT; SELECT count(*) FROM p0_tx;"))
    if got != "1":
        return "提交后行数返回 {}".format(got or "空")
    return None


CASES = (
    ("db_connect", "P0", "smoke", check_connect),
    ("db_version", "P0", "smoke", check_version),
    ("db_dml", "P0", "smoke", check_dml),
    ("db_transaction", "P0", "smoke", check_transaction),
)


def write_metadata(path, cases, repo_branch):
    lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        "<metadata>",
        "\t<frameType>openGauss</frameType>",
        "\t<repoUrl>test</repoUrl>",
        "\t<repoBranch>{}</repoBranch>".format(escape_xml(repo_branch)),
        "\t<testCases>",
    ]
    for case in cases:
        lines.extend(
            [
                "\t\t<testCase>",
                "\t\t\t<name>{}</name>".format(escape_xml(case["name"])),
                "\t\t\t<level>{}</level>".format(escape_xml(case["level"])),
                "\t\t\t<type>{}</type>".format(escape_xml(case["type"])),
                "\t\t\t<className></className>",
                "\t\t\t<filePath></filePath>",
                "\t\t</testCase>",
            ]
        )
    lines.extend(["\t</testCases>", "</metadata>", ""])
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines))


def write_results(path, cases, suite_name):
    failures = sum(1 for case in cases if not case["passed"])
    total_time = sum(case["time"] for case in cases)
    lines = ['<?xml version="1.0" encoding="utf-8"?>']
    lines.append('<testsuites name="{}">'.format(escape_xml(suite_name)))
    lines.append(
        '\t<testsuite name="openGauss" errors="0" failures="{}" skipped="0" tests="{}" time="{:.3f}">'.format(
            failures, len(cases), total_time
        )
    )
    for case in cases:
        name = escape_xml(case["name"])
        if case["passed"]:
            lines.append(
                '\t\t<testcase classname="" name="{}" time="{:.3f}"/>'.format(name, case["time"])
            )
        else:
            lines.append(
                '\t\t<testcase classname="" name="{}" time="{:.3f}">'.format(name, case["time"])
            )
            lines.append('\t\t\t<failure message="{}"/>'.format(escape_xml(case["message"])))
            lines.append("\t\t</testcase>")
    lines.extend(["\t</testsuite>", "</testsuites>", ""])
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines))


def run_cases(db):
    results = []
    for name, level, case_type, func in CASES:
        started = time.monotonic()
        try:
            message = func(db) or ""
        except Exception as exc:
            message = str(exc)
        elapsed = time.monotonic() - started
        passed = message == ""
        if passed:
            logging.info("用例通过 %s %.3fs", name, elapsed)
        else:
            logging.error("用例失败 %s %.3fs %s", name, elapsed, message)
        results.append(
            {
                "name": name,
                "level": level,
                "type": case_type,
                "passed": passed,
                "message": message,
                "time": elapsed,
            }
        )
    return results


def version_from_entrypoint(path, branch):
    if not os.path.isfile(path):
        return ""
    with open(path, encoding="utf-8", errors="replace") as handle:
        lines = handle.read().splitlines()
    version = ""
    quoted_branch = '"{}"'.format(branch)
    index = 0
    while index < len(lines):
        raw = lines[index]
        line = raw.strip()
        if raw.startswith("export PKG_VERSION="):
            version = line.split("=", 1)[1].strip().strip("\"'")
        elif line.startswith("if ") and "repo_branch" in line:
            matched = quoted_branch in line
            index += 1
            while index < len(lines) and lines[index].strip() != "fi":
                inner = lines[index].strip()
                if matched and inner.startswith("export PKG_VERSION="):
                    version = inner.split("=", 1)[1].strip().strip("\"'")
                index += 1
        index += 1
    return version


def server_package_name(version):
    return "openGauss-Server-{}-openEuler24.03-aarch64.tar.bz2".format(version)


def download_server_package(directory, version):
    name = server_package_name(version)
    url = "{}/{}".format(PACKAGE_BASE, name)
    os.makedirs(directory, exist_ok=True)
    target = os.path.join(directory, name)
    partial = target + ".partial"
    logging.info("下载 %s", url)
    try:
        run_checked(["curl", "-fL", "--retry", "2", "-o", partial, url], 300, [])
    except Exception:
        if os.path.exists(partial):
            os.remove(partial)
        raise
    os.replace(partial, target)


def ensure_server_package(version):
    directory = tempfile.mkdtemp(prefix="og-server-pkg-")
    try:
        download_server_package(directory, version)
    except Exception:
        shutil.rmtree(directory, ignore_errors=True)
        raise
    return directory


def safe_extract(archive, destination):
    os.makedirs(destination, exist_ok=True)
    root = os.path.realpath(destination)
    with tarfile.open(archive, "r:*") as package:
        for member in package.getmembers():
            target = os.path.realpath(os.path.join(root, member.name))
            if target != root and not target.startswith(root + os.sep):
                raise RuntimeError("压缩包路径非法: {}".format(member.name))
        package.extractall(root)
    for current, dirs, files in os.walk(root):
        if os.path.basename(current) == "bin" and "gs_initdb" in files and "gsql" in files:
            return os.path.dirname(current)
    raise RuntimeError("Server 包内没有 bin/gs_initdb")


def ensure_locale():
    completed = subprocess.run(
        ["locale", "-a"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        universal_newlines=True,
    )
    available = {}
    for line in (completed.stdout or "").splitlines():
        name = line.strip()
        if name:
            available[name.lower().replace("-", "")] = name
    if "en_us.utf8" in available:
        return "en_US.UTF-8"
    if "c.utf8" in available:
        logging.info("使用已有 locale %s", available["c.utf8"])
        return available["c.utf8"]
    logging.info("安装 en_US.UTF-8 locale")
    run_checked(["yum", "install", "-y", "glibc-all-langpacks"], 300, [])
    return "en_US.UTF-8"


def run_checked(command, timeout, secrets):
    completed = subprocess.run(
        command,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        universal_newlines=True,
        timeout=timeout,
    )
    output = scrub((completed.stdout or "") + (completed.stderr or ""), secrets)
    if completed.returncode != 0:
        raise RuntimeError(output.strip() or "命令失败: {}".format(command[0]))
    return output


class ServerDB(object):
    def __init__(self):
        self.ready = False
        self.home = ""
        self.locale = "C.utf8"
        self.password = generate_password()
        self.secrets = [self.password]

    def setup(self, package_dir, version):
        packages = find_packages(package_dir, "openGauss-Server-", version, (".tar.bz2", ".tar.gz"))
        if not packages:
            raise RuntimeError("未找到 openGauss-Server-{} 安装包".format(version))
        archive = packages[-1]
        logging.info("使用安装包 %s", os.path.basename(archive))
        self.locale = ensure_locale()
        if os.path.isdir(INSTALL_DIR):
            shutil.rmtree(INSTALL_DIR)
        self.home = safe_extract(archive, INSTALL_DIR)
        self._prepare_os_user()
        shutil.chown(self.home, DB_USER)
        for current, dirs, files in os.walk(self.home):
            shutil.chown(current, DB_USER)
            for name in dirs + files:
                shutil.chown(os.path.join(current, name), DB_USER)
        if os.path.isdir(DATA_DIR):
            shutil.rmtree(DATA_DIR)
        subprocess.call(["sysctl", "-w", "kernel.sem=250 32000 100 999"])
        self._run_shell(self._init_script(), 300)
        self.ready = True

    def query(self, sql):
        if not self.ready:
            raise RuntimeError("数据库未启动")
        script = (
            "gsql -d postgres -p {port} -v ON_ERROR_STOP=1 -t -A -q -c {sql}\n"
        ).format(port=DB_PORT, sql=self._shell_quote(sql))
        return self._run_shell(script, 60).strip()

    def stop(self):
        try:
            if not self.home:
                return
            script = "gs_ctl stop -D {data} -m fast || true\n".format(data=self._shell_quote(DATA_DIR))
            try:
                self._run_shell(script, 60)
            except Exception as exc:
                logging.info("停止数据库: %s", exc)
            self.ready = False
        finally:
            os.environ.pop("PGPASSWORD", None)

    def _prepare_os_user(self):
        probe = subprocess.call(
            ["id", DB_USER],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if probe != 0:
            run_checked(["useradd", "-m", "-s", "/bin/bash", DB_USER], 30, self.secrets)

    def _env_script(self):
        return "\n".join(
            [
                "export LANG={}".format(self.locale),
                "export LC_ALL={}".format(self.locale),
                "export GAUSSHOME={}".format(self._shell_quote(self.home)),
                'export PATH="$GAUSSHOME/bin:$PATH"',
                'export LD_LIBRARY_PATH="$GAUSSHOME/lib:$GAUSSHOME/lib/postgresql:${LD_LIBRARY_PATH:-}"',
                "export HOME=/home/{}".format(DB_USER),
                "export PGDATA={}".format(self._shell_quote(DATA_DIR)),
                'export PGPASSWORD="$PGPASSWORD"',
                "",
            ]
        )

    def _init_script(self):
        data = self._shell_quote(DATA_DIR)
        return "\n".join(
            [
                "rm -rf {}".format(data),
                'gs_initdb -D {} -E UTF-8 --nodename=node1 -U {} -w "$PGPASSWORD"'.format(data, DB_USER),
                "cat >> {}/postgresql.conf <<'EOF'".format(data),
                "port = {}".format(DB_PORT),
                "listen_addresses = '127.0.0.1'",
                "shared_buffers = 32MB",
                "max_connections = 100",
                "EOF",
                "if ! gs_ctl start -D {} -w -t 120; then".format(data),
                "  gs_ctl start -D {} -Z single_node -w -t 120".format(data),
                "fi",
                "",
            ]
        )

    def _run_shell(self, body, timeout):
        handle = tempfile.NamedTemporaryFile("w", suffix=".sh", delete=False)
        try:
            handle.write("#!/bin/bash\nset -e\n")
            handle.write(self._env_script())
            handle.write(body)
            if not body.endswith("\n"):
                handle.write("\n")
            handle.close()
            os.chmod(handle.name, 0o755)
            os.environ["PGPASSWORD"] = self.password
            output = run_checked(
                ["su", "-m", DB_USER, "-c", "bash {}".format(handle.name)],
                timeout,
                self.secrets,
            )
            return output
        finally:
            if os.path.exists(handle.name):
                os.remove(handle.name)

    @staticmethod
    def _shell_quote(value):
        return "'" + str(value).replace("'", "'\"'\"'") + "'"


def parse_args():
    parser = argparse.ArgumentParser(description="用 openGauss-Server 包执行 P0 功能用例")
    parser.add_argument("--version", default=os.environ.get("PKG_VERSION", ""))
    parser.add_argument("--suite-name", default="Nightly-Version-Build_pipeline_openeuler2403_arm")
    parser.add_argument("--repo-branch", default="master")
    parser.add_argument("--output-dir", default=os.getcwd())
    return parser.parse_args()


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
    args = parse_args()
    db = ServerDB()
    package_dir = ""
    try:
        try:
            version = args.version or version_from_entrypoint(BUILD_ENTRYPOINT, args.repo_branch)
            if not version:
                raise RuntimeError("未从 {} 读到 PKG_VERSION".format(BUILD_ENTRYPOINT))
            logging.info("使用版本 %s", version)
            package_dir = ensure_server_package(version)
            db.setup(package_dir, version)
        except Exception as exc:
            logging.error("准备数据库失败: %s", exc)
            db.ready = False
            db.setup_error = scrub(str(exc), db.secrets)

            def fail_query(sql, error=db.setup_error):
                raise RuntimeError(error or "数据库未启动")

            db.query = fail_query
        cases = run_cases(db)
    finally:
        db.stop()
        if package_dir:
            shutil.rmtree(package_dir, ignore_errors=True)
    date_str = shanghai_now().strftime("%Y%m%d")
    metadata_path = os.path.join(args.output_dir, "metadata_{}.xml".format(date_str))
    results_path = os.path.join(args.output_dir, "test_results_{}.xml".format(date_str))
    write_metadata(metadata_path, cases, args.repo_branch)
    write_results(results_path, cases, args.suite_name)
    with open(os.path.join(args.output_dir, "report_date.txt"), "w", encoding="utf-8") as handle:
        handle.write(date_str + "\n")
    logging.info("已生成 %s", metadata_path)
    logging.info("已生成 %s", results_path)
    failed = sum(1 for case in cases if not case["passed"])
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
