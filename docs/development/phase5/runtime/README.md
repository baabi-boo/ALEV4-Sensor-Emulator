# Recovered local runtime recipe

These files record the task-local Octave restoration performed after executor
replacement on 2026-12-01. They establish provisioning and package identities,
not numerical acceptance. The runtime is GNU Octave 9.4.0 with image 2.16.0 and
statistics 1.7.3. Read [agent 072](../agent-reports/a072.md) for the observed
verification chain and exact package hashes.

Copy `restore_octave_runtime.py` to a separate writable working directory before
executing it with Python. It creates `runtime/` next to that copy and does not
install system packages. It assumes compatible Debian 13 amd64 system libraries,
`dpkg-deb`, GnuPG and the system Debian archive keyring. Its ten-package set was
sufficient in this execution environment; it is not a universal dependency
installer. Debian repository metadata can change, so the retained manifest
identifies this execution and the script explicitly checks Octave 9.4.0.

The signature transcript, authenticated package index and package SHA-256
checks were observed during provisioning. The transcript's standard GnuPG
web-of-trust warning does not replace its successful signature checks against
the pre-existing Debian archive keyring. No package binaries are committed.

Official package source: <https://deb.debian.org/debian/>.
