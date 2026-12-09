# HAOS integration tests

The separate HAOS integration workflow boots the latest stable official HAOS OVA image under QEMU/KVM on an AMD64 GitHub runner. It copies the checked-out Git revision into the local app store, onboards a disposable administrator, uses the real Core WebSocket Supervisor API for installation and configuration, and checks startup and authenticated ingress through the actual HAOS stack. No Tesla tokens are supplied. The guest and its credentials are discarded.

Runs on PRs, daily and by manual dispatch. Native AMD64 and ARM64 build CI also runs on PRs and pushes to main.

Coverage: Supervisor-mediated app installs and options, Mosquitto service discovery and an established MQTT connection on initial startup and restart, canonical ingress path discovery, PostgreSQL initialization, logger and Grafana HTTP availability, authenticated ingress, Grafana direct authentication, anonymous ingress rejection, forged proxy authentication header rejection, Grafana ingress administrator identity, internal database health, real TeslaMate schema and persistence queries via Grafana, and dependency-ordered stop/start operations. A disposable database row is written, then verified directly after PostgreSQL restarts and through Grafana after the dependents restart. Packaging checks also run ShellCheck and the Home Assistant app configuration linter. The test does not exercise vehicle data, authenticated TeslaMate LiveView navigation, database upgrade migrations or ARM64 HAOS. It does not prove that every API remains compatible.

Run locally on Linux with KVM, QEMU, OVMF, xz, curl and Python installed: create a virtual environment, install tests/haos/requirements.txt, then run python tests/haos/integration.py from a clean Git checkout. Ports 8123, 4000 and 3000 must be free. The first run downloads HAOS and builds all apps in the guest. Logs are collected in haos-logs/.

Reference: Home Assistant OS upstream workflow at https://github.com/home-assistant/operating-system/blob/dev/.github/workflows/test.yaml and its tests/supervisor_test/test_supervisor.py. This implementation uses its VM testing approach, not copied upstream test code.

## Local resource configuration and image cache

The default local VM allocation is 4096 MiB RAM and 2 vCPUs. CI explicitly uses 6144 MiB. Override locally, for example:

```sh
HAOS_RAM_MB=3072 HAOS_CPUS=2 .venv/bin/python -u tests/haos/integration.py
```

Allow sufficient host RAM for QEMU overhead and other processes. The stable OVA base image is cached under `$XDG_CACHE_HOME/vehicle-logger-haos` (default `~/.cache/vehicle-logger-haos`); override with `HAOS_CACHE_DIR`. The current stable release is resolved each run. Cached bases are never modified by the VM; each test creates a fresh disposable 48 GiB sparse QCOW2 overlay. Old base versions may be removed manually when no tests are using them. GitHub-hosted runners have ephemeral local caches.

Run the serial parser regression tests without booting QEMU:

```sh
.venv/bin/python -m unittest discover -s tests/haos -p 'test_*.py'
```
