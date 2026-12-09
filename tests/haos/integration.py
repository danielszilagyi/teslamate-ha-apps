# SPDX-License-Identifier: AGPL-3.0-or-later
"""Run the actual HAOS/Supervisor stack in a disposable KVM guest."""
import contextlib
import functools
import fcntl
import http.server
import json
import os
from pathlib import Path
import re
import secrets
import shlex
import subprocess
import tempfile
import threading
import time

import pexpect
import requests
import websocket

ROOT = Path(__file__).resolve().parents[2]
LOGS = ROOT / "haos-logs"
GUEST_IP = "10.0.2.15"
# Fresh Supervisor-managed Core uses port 80; 8123 is a temporary onboarding redirect.
GUEST_CORE_PORT = 80
BASE = "http://127.0.0.1:8123"
WS = "ws://127.0.0.1:8123/api/websocket"
SLUGS = ["core_mosquitto", "local_vehicle_logger_postgres",
         "local_vehicle_logger", "local_vehicle_logger_grafana"]
APP_NAMES = dict(zip(SLUGS, ("Mosquitto", "PostgreSQL", "Vehicle Logger",
                              "Vehicle Logger Dashboards")))
PASSWORD = secrets.token_hex(24)
KEY = secrets.token_hex(32)


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


STARTED = time.monotonic()


def log(message):
    elapsed = int(time.monotonic() - STARTED)
    print(f"[+{elapsed // 60:02d}:{elapsed % 60:02d}] {message}", flush=True)


@contextlib.contextmanager
def progress(label):
    """Report long blocking operations without sharing the guest console."""
    started = time.monotonic()
    stop = threading.Event()

    def heartbeat():
        while not stop.wait(30):
            log(f"{label}: still running ({int(time.monotonic() - started)}s)")

    log(label)
    worker = threading.Thread(target=heartbeat, daemon=True)
    worker.start()
    try:
        yield
    except BaseException:
        log(f"{label}: failed after {int(time.monotonic() - started)}s")
        raise
    else:
        log(f"{label}: completed in {int(time.monotonic() - started)}s")
    finally:
        stop.set()
        worker.join()


def wait_for(label, fn, seconds=300, interval=5, status=None):
    started = time.monotonic()
    deadline = started + seconds
    next_report = started + 30
    log(f"Waiting for {label} (timeout {seconds}s)")
    last = None
    while time.monotonic() < deadline:
        try:
            result = fn()
            if result:
                log(f"{label}: ready after {int(time.monotonic() - started)}s")
                return result
            last = None
        except (requests.RequestException, RuntimeError, ValueError,
                websocket.WebSocketException, OSError) as exc:
            last = exc
        now = time.monotonic()
        if now >= next_report:
            # Avoid logging exception URLs, which can contain ingress identifiers.
            detail = type(last).__name__ if last else "not ready"
            log(f"{label}: waiting {int(now - started)}s/{seconds}s ({detail})")
            if status:
                status()
            next_report = time.monotonic() + 30
        time.sleep(interval)
    raise RuntimeError(f"Timed out: {label} ({type(last).__name__ if last else 'not ready'})")


def download_image(directory):
    # Stable HAOS versions are board-specific; the newest GitHub release
    # may not include an OVA image. Use Home Assistant's official metadata.
    response = requests.get(
        "https://version.home-assistant.io/stable.json",
        timeout=30,
    )
    response.raise_for_status()
    metadata = response.json()
    require(metadata.get("channel") == "stable", "Expected stable HA release metadata")
    version = metadata.get("hassos", {}).get("ova")
    require(isinstance(version, str) and re.fullmatch(r"\d+\.\d+(?:\.\d+)?", version),
            "Missing or invalid stable HAOS OVA version")
    # Use the artifact service used by upstream HAOS integration tests.
    # GitHub release assets do not necessarily include the OVA image.
    filename = f"haos_ova-{version}.qcow2.xz"
    url = f"https://os-artifacts.home-assistant.io/{version}/{filename}"
    log(f"Testing HAOS {version}")
    default_cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "vehicle-logger-haos"
    cache = Path(os.environ.get("HAOS_CACHE_DIR", default_cache)).expanduser().resolve()
    cache.mkdir(parents=True, exist_ok=True)
    base = cache / f"haos_ova-{version}.qcow2"
    # Serialize writers; publish only a completely extracted, validated image.
    with (cache / f"haos_ova-{version}.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not base.exists():
            log(f"Downloading HAOS {version} into {cache}")
            with tempfile.TemporaryDirectory(prefix="download-", dir=cache) as staging:
                compressed = Path(staging) / filename
                extracted = Path(staging) / "base.qcow2"
                try:
                    subprocess.run(["curl", "--fail", "--location", "--retry", "3",
                                    "--output", str(compressed), url], check=True)
                except subprocess.CalledProcessError as exc:
                    raise RuntimeError(f"Unable to download stable HAOS OVA image: {url}") from exc
                with extracted.open("wb") as out:
                    subprocess.run(["xz", "-dc", str(compressed)], stdout=out, check=True)
                subprocess.run(["qemu-img", "check", "-f", "qcow2", str(extracted)], check=True)
                extracted.replace(base)
        else:
            log(f"Using cached HAOS image: {base}")
    # Each run gets a fresh writable overlay; the cached base is never booted.
    disk = directory / "haos.qcow2"
    subprocess.run(["qemu-img", "create", "-f", "qcow2", "-F", "qcow2",
                    "-b", str(base), str(disk), "48G"], check=True)
    return disk


def serial_marker_pattern(marker):
    # The guest UART and host PTY may both translate LF into CRLF.
    return re.compile(r"__CI_" + re.escape(marker) + r":(\d+)\r*\n")


def vm_shell(child, command, timeout=300):
    # Split the marker in the shell input so the echoed command cannot match it.
    marker = secrets.token_hex(8)
    child.sendline(command + f"; rc=$?; printf '\\n%s%s:%s\\n' '__CI_' '{marker}' \"$rc\"")
    child.expect(serial_marker_pattern(marker), timeout=timeout)
    output = child.before
    rc = int(child.match.group(1))
    require(rc == 0, f"Guest command failed ({rc}): {command}")
    return output


def boot(disk):
    # Upstream HAOS test workflow uses the same OVMF firmware and KVM.
    firmware = next((p for p in ("/usr/share/ovmf/OVMF.fd",
                                 "/usr/share/OVMF/OVMF_CODE_4M.fd",
                                 "/usr/share/OVMF/OVMF_CODE.fd")
                     if Path(p).exists()), None)
    require(firmware, "OVMF firmware unavailable")
    ram = int(os.environ.get("HAOS_RAM_MB", "4096"))
    cpus = int(os.environ.get("HAOS_CPUS", "2"))
    require(ram >= 2048 and cpus >= 1, "HAOS requires at least 2048 MB RAM and one vCPU")
    log(f"QEMU resources: {ram} MiB RAM, {cpus} vCPUs")
    return pexpect.spawn("qemu-system-x86_64", [
        "-machine", "pc", "-accel", "kvm", "-cpu", "host",
        "-smp", str(cpus), "-m", str(ram), "-bios", firmware,
        "-drive", f"file={disk},format=qcow2,if=virtio",
        "-netdev", f"user,id=net0,net=10.0.2.0/24,dhcpstart={GUEST_IP},"
                   f"hostfwd=tcp:127.0.0.1:8123-{GUEST_IP}:{GUEST_CORE_PORT},"
                   f"hostfwd=tcp:127.0.0.1:4000-{GUEST_IP}:4000,"
                   f"hostfwd=tcp:127.0.0.1:3000-{GUEST_IP}:3000",
        "-device", "virtio-net-pci,netdev=net0",
        "-display", "none", "-chardev",
        f"stdio,id=serial0,signal=off,logfile={disk.parent / 'serial.raw.log'}",
        "-serial", "chardev:serial0", "-monitor", "none",
        "-no-reboot",
    ], encoding="utf-8", codec_errors="replace", timeout=600)


def authenticate():
    # A fresh HAOS instance exposes the supported onboarding flow.
    client = BASE + "/"
    result = requests.post(BASE + "/api/onboarding/users", json={
        "name": "CI Administrator", "username": "ci", "password": PASSWORD,
        "client_id": client, "language": "en",
    }, timeout=30)
    result.raise_for_status()
    token = requests.post(BASE + "/auth/token", data={
        "grant_type": "authorization_code", "code": result.json()["auth_code"],
        "client_id": client,
    }, timeout=30)
    token.raise_for_status()
    return token.json()["access_token"]


class HA:
    def __init__(self, token):
        self.token = token

    def call(self, kind, socket_timeout=60, **fields):
        # A fresh socket per command is resilient to Supervisor reconnects.
        with contextlib.closing(websocket.create_connection(WS, timeout=socket_timeout)) as sock:
            require(json.loads(sock.recv())["type"] == "auth_required", "Unexpected WS greeting")
            sock.send(json.dumps({"type": "auth", "access_token": self.token}))
            require(json.loads(sock.recv())["type"] == "auth_ok", "HA WS authentication failed")
            # Each command uses a new WebSocket connection.
            sock.send(json.dumps({"id": 1, "type": kind, **fields}))
            while True:
                result = json.loads(sock.recv())
                if result.get("id") != 1:
                    continue
                require(result.get("success"), f"{kind} {fields.get('endpoint', '')}: "
                        f"{result.get('error', {}).get('message', 'failed')}")
                return result.get("result")

    def api(self, path, method="get", data=None, timeout=60):
        fields = {"endpoint": path, "method": method, "timeout": timeout}
        if data is not None:
            fields["data"] = data
        return self.call("supervisor/api", socket_timeout=timeout + 30, **fields)

    def info(self, slug):
        return self.api(f"/addons/{slug}/info")

    def action(self, slug, action, data=None, timeout=600):
        verb = {"install": "Installing", "start": "Starting",
                "stop": "Stopping", "options": "Configuring"}[action]
        with progress(f"{verb} {APP_NAMES.get(slug, slug)}"):
            return self.api(f"/addons/{slug}/{action}", "post", data, timeout)

    def configure(self, slug, options, port=None):
        # Retain defaults for options not explicitly overridden.
        values = {**self.info(slug)["options"], **options}
        payload = {"options": values}
        if port:
            payload["network"] = {f"{port}/tcp": port}
        self.action(slug, "options", payload, timeout=60)

    def ingress(self, slug, suffix=""):
        info = self.info(slug)
        path = info["ingress_entry"]
        require(re.fullmatch(r"/api/hassio_ingress/[A-Za-z0-9_-]+", path),
                "Unexpected Supervisor ingress path")
        session = self.call("supervisor/ingress/session", slug=slug)["session"]
        client = requests.Session()
        client.cookies.set("ingress_session", session)
        response = client.get(BASE + path + "/" + suffix, timeout=30, allow_redirects=True)
        require(response.status_code == 200, f"Ingress {slug}: HTTP {response.status_code}")
        require(response.url.startswith(BASE + path + "/"), f"Ingress {slug} escaped prefix")
        return response

    def state(self, slug, expected):
        return self.info(slug)["state"] == expected


def ready_http(url, expected):
    response = requests.get(url, timeout=15)
    return response.status_code == 200 and expected.lower() in response.text.lower()


def test_apps(ha, supervisor, child):
    require(supervisor["version"] == supervisor["version_latest"],
            "Supervisor is not on the latest stable version")
    print(f"Supervisor {supervisor['version']}", flush=True)
    with progress("Reloading Supervisor app store"):
        ha.api("/store/reload", "post", timeout=120)
    # The unversioned Supervisor API uses the legacy v1 response format,
    # even on releases where the app storage directory is named apps/local.
    store = ha.api("/store")
    require(isinstance(store.get("addons"), list),
            "Unexpected v1 Supervisor store response; keys: " + ", ".join(sorted(store)))
    available = {app["slug"] for app in store["addons"]}
    log("Local store apps: " + ", ".join(sorted(slug for slug in available
                                                 if slug.startswith("local_"))))
    require(set(SLUGS) <= available,
            "Missing apps from Supervisor store: " + ", ".join(sorted(set(SLUGS) - available)))
    mqtt, db, logger, grafana = SLUGS
    ha.action(mqtt, "install", timeout=900)
    ha.action(mqtt, "start")
    wait_for("Mosquitto started", lambda: ha.state(mqtt, "started"))
    ha.action(db, "install", timeout=900)
    ha.configure(db, {"database_password": PASSWORD})
    ha.action(db, "start")
    wait_for("PostgreSQL started", lambda: ha.state(db, "started"))
    hostname = ha.info(db)["hostname"]
    require(hostname, "Supervisor did not report database hostname")

    ha.action(logger, "install", timeout=900)
    ha.configure(logger, {"database_host": hostname, "database_password": PASSWORD,
                          "encryption_key": KEY, "mqtt_enabled": True,
                          "mqtt_mode": "supervisor"}, port=4000)
    ha.action(logger, "start")
    wait_for("TeslaMate HTTP", lambda: ready_http("http://127.0.0.1:4000/", "TeslaMate"),
             seconds=420)

    ha.action(grafana, "install", timeout=900)
    ha.configure(grafana, {"database_host": hostname, "database_password": PASSWORD,
                           "admin_password": PASSWORD}, port=3000)
    ha.action(grafana, "start")
    wait_for("Grafana HTTP", lambda: ready_http("http://127.0.0.1:3000/login", "Grafana"),
             seconds=420)

    # A unique row in a disposable test table must survive stopping the database.
    marker = secrets.randbelow(2**30) + 1
    database_sql(child, db,
                 "CREATE TABLE public.haos_ci_persistence (value integer NOT NULL); "
                 f"INSERT INTO public.haos_ci_persistence VALUES ({marker});")
    wait_for_mqtt(child, logger)
    check_web_apps(ha, logger, grafana, marker)

    # Stop dependents before the database; verify the data before starting them again.
    log("Restarting database and dependent apps to verify persistence")
    for slug in (grafana, logger, db):
        stop_app(ha, slug)
    ha.action(db, "start")
    wait_for("PostgreSQL started after restart", lambda: ha.state(db, "started"))
    wait_for("PostgreSQL persistent marker", lambda: str(marker) in database_sql(
        child, db, "SELECT value FROM public.haos_ci_persistence").splitlines())
    log("PostgreSQL retained its committed test row across restart")

    ha.action(logger, "start")
    wait_for("TeslaMate HTTP after restart",
             lambda: ready_http("http://127.0.0.1:4000/", "TeslaMate"), seconds=420)
    wait_for_mqtt(child, logger)
    ha.action(grafana, "start")
    wait_for("Grafana HTTP after restart",
             lambda: ready_http("http://127.0.0.1:3000/login", "Grafana"), seconds=420)
    check_web_apps(ha, logger, grafana, marker)
    log("Database, logger and Grafana restart checks passed")

    for slug in reversed(SLUGS):
        stop_app(ha, slug)
    print("HAOS integration passed", flush=True)


def stop_app(ha, slug):
    ha.action(slug, "stop")
    wait_for(f"{APP_NAMES[slug]} stopped", lambda: ha.state(slug, "stopped"))


def database_sql(child, slug, sql):
    # Execute psql over the guest's local Unix socket; no password enters serial logs.
    command = (f"docker exec {shlex.quote('app_' + slug)} "
               "psql -X -w -U teslamate -d teslamate -v ON_ERROR_STOP=1 -Atc "
               + shlex.quote(sql))
    return vm_shell(child, command, timeout=30)


def wait_for_mqtt(child, slug):
    # Tortoise311 invokes TeslaMate's :up handler after the broker accepts CONNECT.
    # Limit logs to the current container start so a previous connection cannot pass.
    name = shlex.quote("app_" + slug)
    command = (
        "started=$(docker inspect -f '{{.State.StartedAt}}' " + name + ") && "
        'docker logs --since "$started" ' + name + " 2>&1 | "
        "grep -E 'MQTT connection has been (established|dropped)|"
        "MQTT connection is terminating|MQTT Client has been terminated' | "
        "tail -n 1 | grep -Fq 'MQTT connection has been established'"
    )

    def connected():
        vm_shell(child, command, timeout=15)
        return True

    wait_for("TeslaMate MQTT broker connection", connected, seconds=120)
    log("TeslaMate MQTT broker connection established in current startup")


def grafana_query(client, grafana_url, source, sql):
    query = client.post(grafana_url + "/api/ds/query", json={"queries": [{
        "refId": "A", "datasource": {"uid": source["uid"], "type": source["type"]},
        "rawSql": sql, "format": "table", "editorMode": "code",
    }], "from": "now-5m", "to": "now"}, timeout=30)
    query.raise_for_status()
    result = query.json()["results"]["A"]
    require(not result.get("error"), "Grafana PostgreSQL datasource query failed")
    return result["frames"][0]["data"]["values"]


def check_web_apps(ha, logger, grafana, marker):
    # Real authenticated Core/Supervisor ingress, no direct backend shortcuts.
    for slug, expected in ((logger, "teslamate"), (grafana, "grafana")):
        response = wait_for(f"{slug} ingress",
                            lambda: ha.ingress(slug), seconds=180)
        require(expected in response.text.lower(), f"Unexpected {slug} ingress page")
        print(f"{slug}: authenticated ingress works", flush=True)

    for slug in (logger, grafana):
        info = ha.info(slug)
        path = info["ingress_entry"]
        anonymous = requests.get(BASE + path + "/", timeout=20, allow_redirects=False)
        require(anonymous.status_code in (401, 403),
                f"{slug}: unauthenticated ingress returned HTTP {anonymous.status_code}")
    require(ha.ingress(grafana, "api/user").json().get("login") == "admin",
            "Grafana ingress did not authenticate the administrator")

    # Direct access must not inherit the ingress administrator identity, even with
    # a spoofed proxy authentication header.
    grafana_url = "http://127.0.0.1:3000"
    for headers in ({}, {"X-TeslaMate-User": "admin"}):
        anonymous = requests.get(grafana_url + "/api/user", headers=headers,
                                 timeout=20, allow_redirects=False)
        require(anonymous.status_code == 401, "Grafana direct API allows anonymous access "
                f"with {'forged proxy header' if headers else 'no credentials'}")
    log("Grafana rejected forged administrator header on direct port")
    with requests.Session() as client:
        client.auth = ("admin", PASSWORD)
        user = client.get(grafana_url + "/api/user", timeout=20)
        user.raise_for_status()
        require(user.json().get("login") == "admin", "Grafana direct authentication failed")
        health = client.get(grafana_url + "/api/health", timeout=20)
        health.raise_for_status()
        require(health.json().get("database") == "ok", "Grafana internal database health failed")
        datasource = client.get(grafana_url + "/api/datasources/name/TeslaMate", timeout=20)
        datasource.raise_for_status()
        source = datasource.json()
        require(grafana_query(client, grafana_url, source,
                              "SELECT count(*)::integer AS value FROM public.cars") == [[0]],
                "TeslaMate cars schema missing or unexpected vehicle data in fresh installation")
        require(grafana_query(client, grafana_url, source,
                              "SELECT value FROM public.haos_ci_persistence") == [[marker]],
                "Grafana PostgreSQL datasource did not return the persistent test row")
        log("Grafana authentication, TeslaMate schema and persistence queries passed")

def onboarding_ready():
    # Ignore host HTTP proxy settings for loopback requests.
    with requests.Session() as session:
        session.trust_env = False
        return session.get(BASE + "/api/onboarding", timeout=5,
                           allow_redirects=False).status_code == 200


def network_snapshot(child, detailed=False):
    prefix = ("ip -4 addr show; ip -4 route; ss -lnt; "
              "docker ps -a --format '{{.Names}}: {{.Image}} {{.Status}}'; "
              "df -h /mnt/data; ") if detailed else ""
    command = prefix + (
        "for addr in 127.0.0.1 " + GUEST_IP + "; do "
        "printf 'Guest %s onboarding: ' \"$addr\"; "
        "curl --noproxy '*' -sS --max-time 5 -o /dev/null "
        f"-w 'HTTP %{{http_code}}\\n' \"http://$addr:{GUEST_CORE_PORT}/api/onboarding\" || true; "
        "done"
    )
    output = vm_shell(child, command, timeout=25)
    args = ["curl", "--noproxy", "*", "-sS"]
    if detailed:
        args.append("-v")
    result = subprocess.run(
        args + ["--max-time", "5",
         "-o", "/dev/null", "-w", "HTTP %{http_code}\n",
         BASE + "/api/onboarding"], capture_output=True, text=True,
    )
    host_output = result.stderr + result.stdout
    with (LOGS / "network.log").open("a") as out:
        out.write(redact(output + "\n" + host_output + "\n"))
    statuses = re.findall(rf"Guest (?:127\.0\.0\.1|{re.escape(GUEST_IP)}) onboarding: HTTP (\d{{3}})", output)
    runner = result.stdout.strip() or "unavailable"
    if detailed:
        log("Guest network:\n" + redact(output.strip()))
        log("Runner HTTP probe:\n" + redact(host_output.strip()))
    else:
        guest = ", ".join(statuses) or "unavailable"
        log(f"Onboarding HTTP: guest {guest}; runner {runner}")
    return statuses, result.returncode == 0 and runner == "HTTP 200"


def onboarding_status(child):
    """Stop early when guest HTTP is healthy but host forwarding is broken."""
    first_ready = None

    def report():
        nonlocal first_ready
        if not child.isalive():
            raise RuntimeError("QEMU exited while waiting for onboarding")
        try:
            statuses, host_ready = network_snapshot(child)
        except (pexpect.ExceptionPexpect, OSError):
            log("Guest network snapshot unavailable")
            return
        if len(statuses) == 2 and statuses[0] == "200" and not host_ready:
            if first_ready is None:
                first_ready = time.monotonic()
            elif time.monotonic() - first_ready >= 60:
                raise RuntimeError(
                    "Core onboarding works inside HAOS but not from runner; "
                    "see network.log for guest IP, listeners and HTTP probes"
                )
        else:
            first_ready = None
    return report


def redact(output):
    output = output.replace(PASSWORD, "[redacted]").replace(KEY, "[redacted]")
    return re.sub(r"/api/hassio_ingress/[A-Za-z0-9_-]+",
                  "/api/hassio_ingress/[redacted]", output)


def diagnostics(child, failed):
    if not child.isalive():
        return
    if failed:
        try:
            network_snapshot(child, detailed=True)
        except Exception:
            log("Final network snapshot unavailable")
    for name in ("hassio_supervisor", "homeassistant", *SLUGS):
        try:
            candidates = (f"app_{name}", f"addon_{name}") if name in SLUGS else (name,)
            command = " || ".join(
                f"docker logs --tail 200 {shlex.quote(candidate)} 2>&1"
                for candidate in candidates
            )
            output = vm_shell(child, command + " || true", timeout=20)
            # Disposable credentials should not appear in uploaded artifacts.
            (LOGS / f"{name}.log").write_text(redact(output))
        except Exception:
            pass


def main():
    # Preserve configured proxies for public downloads, but bypass them locally.
    for key in ("NO_PROXY", "no_proxy"):
        existing = os.environ.get(key, "")
        os.environ[key] = ",".join(filter(None, (existing, "127.0.0.1", "localhost")))
    LOGS.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="haos-ci-") as temp:
        directory = Path(temp)
        with progress("Download and prepare stable HAOS disk"):
            disk = download_image(directory)
        # Git archive includes exactly the PR merge revision checked out by CI.
        share = directory / "share"
        share.mkdir()
        archive = share / "apps.tar"
        with archive.open("wb") as out:
            subprocess.run(["git", "archive", "HEAD", "teslamate", "grafana", "postgres"],
                           cwd=ROOT, stdout=out, check=True)
        handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=share)
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        log("Starting QEMU/KVM")
        child = boot(disk)
        failed = True
        try:
            with progress("Waiting for HAOS serial login"):
                child.expect(r"homeassistant login:", timeout=600)
                child.sendline("root")
                child.expect(r"# ", timeout=120)
            log("Copying checked-out apps to HAOS local store")
            vm_shell(child, "mkdir -p /mnt/data/supervisor/apps/local && "
                     f"curl -fsS http://10.0.2.2:{server.server_port}/apps.tar -o /tmp/apps.tar && "
                     "tar -xf /tmp/apps.tar -C /mnt/data/supervisor/apps/local && rm /tmp/apps.tar",
                     timeout=60)
            log("App archive extracted successfully")
            wait_for("Home Assistant onboarding",
                     onboarding_ready,
                     seconds=1200, status=onboarding_status(child))
            with progress("Onboarding disposable HA administrator"):
                ha = HA(authenticate())
            info = wait_for("Supervisor API ready", lambda: ha.api("/supervisor/info"), seconds=300)
            # Fresh HAOS may ship an older Supervisor; use stable channel only.
            if info["version"] != info["version_latest"]:
                with progress("Updating Supervisor to stable release"):
                    vm_shell(child, "ha supervisor update --no-progress", timeout=600)
                def stable_supervisor():
                    current = ha.api("/supervisor/info")
                    return current if current["version"] == current["version_latest"] else None
                info = wait_for("stable Supervisor update", stable_supervisor, seconds=600)
            test_apps(ha, info, child)
            failed = False
        finally:
            log("Collecting guest diagnostics")
            try:
                diagnostics(child, failed)
            finally:
                child.close(force=True)
                server.shutdown()
                serial = directory / "serial.raw.log"
                if serial.exists():
                    (LOGS / "qemu-serial.log").write_text(
                        redact(serial.read_text(errors="replace")))
            log("QEMU stopped; diagnostics collected")


if __name__ == "__main__":
    main()
