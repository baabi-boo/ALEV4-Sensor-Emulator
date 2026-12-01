# Local Octave 8.4 compatibility runtime

These original provisioning records identify a separate local Octave 8.4.0
runtime with image 2.14.0 and statistics 1.6.3. Ubuntu noble-release packages
were verified through signed indexes and extracted into a user-owned directory
on the existing Debian 13 amd64 host. This is local compatibility evidence,
not a GitHub Actions run or an identical Ubuntu operating-system environment.
Read [agent 087](../agent-reports/a087.md) for the trust chain, versions,
package hashes, mirror fallback and observed smoke results.

Copy `restore_octave84_runtime.py` to a separate writable working directory and
run it with Python; it creates `runtime84/` beside that copy. The script assumes
compatible host libraries, GnuPG, `dpkg-deb`, Python and the existing Debian
archive keyring. It does not install system packages or run maintainer scripts.
The thirteen-package set was sufficient on this host and is not a universal
dependency installer. No package binaries are committed.

The two signature transcripts, package manifests and original smoke receipt/logs
are retained without edits. Smoke success establishes runtime readiness only.
Complete scientific execution belongs to its separately retained exact-source
acceptance receipt. The active Octave 9.4 runtime was left unchanged.
