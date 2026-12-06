# Security

## Reporting a problem
If you find a security problem (for example in the update downloader, the save files or the web build), please **don't open a public issue**. Instead use GitHub's private reporting: the repository's **Security** tab → **Report a vulnerability**. Only the maintainers can see the report.

Please include the version (Settings → About KAVI), the platform and the steps to reproduce. We aim to reply within 7 days.

## Supported versions
Only the **latest stable release** gets fixes. Pre-releases (beta, rc) are for testing.

## What we already do
- Official downloads come only from this repository's Releases page and are listed with SHA-256 checksums in `SHA256SUMS.txt`.
- The in-game updater only downloads from this repository's releases over HTTPS, checks the size and SHA-256 of every download against the digest GitHub publishes for it, and never contacts the network in store builds.
- Signing keys and passwords are never stored in this repository or in CI.
- The game has no accounts, servers or online features to attack, and stores no personal data (see [PRIVACY.md](PRIVACY.md)).
