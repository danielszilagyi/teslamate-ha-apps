# HAOS integration tests

The separate HAOS integration workflow boots the latest stable official HAOS OVA image under QEMU/KVM on an AMD64 GitHub runner. It copies the checked-out Git revision into the local app store, onboards a disposable administrator, uses the real Core WebSocket Supervisor API for installation and configuration, and checks startup and authenticated ingress through the actual HAOS stack. No Tesla tokens are supplied. The guest and its credentials are discarded.

Runs on PRs, daily and by manual dispatch. This is initially informational, not a required status check. Existing native build CI remains unchanged.

Coverage: Supervisor-mediated app installs and options, Mosquitto service discovery and canonical ingress path discovery through successful logger startup, PostgreSQL initialization, logger and Grafana HTTP availability, authenticated ingress, Grafana database health and Supervisor stop operations. The test does not exercise vehicle data, authenticated TeslaMate LiveView navigation, database upgrade migrations or ARM64 HAOS. It does not prove that every API remains compatible.

Run locally on Linux with KVM, QEMU, OVMF, xz, curl and Python installed: create a virtual environment, install tests/haos/requirements.txt, then run python tests/haos/integration.py from a clean Git checkout. Ports 8123, 4000 and 3000 must be free. The first run downloads HAOS and builds all apps in the guest. Logs are collected in haos-logs/.

Reference: Home Assistant OS upstream workflow at https://github.com/home-assistant/operating-system/blob/dev/.github/workflows/test.yaml and its tests/supervisor_test/test_supervisor.py. This implementation uses its VM testing approach, not copied upstream test code.
