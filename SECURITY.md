# Security

Report vulnerabilities through [GitHub private vulnerability reporting](https://github.com/sushidev-team/dns-refresh/security/advisories/new). Please provide the affected version, macOS version, impact and a minimal example using a public example domain. Keep private hostnames, resolver addresses, signing material and personal information out of public issues.

## Trust boundaries

- The desktop edition requests administrator privileges through macOS only when you choose to flush the cache. It sends a fixed HUP signal to mDNSResponder. No domain, URL or pasted text enters the privileged command.
- DNS checks run without administrator privileges. The network row uses the default DNS server, which may differ from a VPN's domain-specific server. Avoid checking private names if that matters on your network. Comparing with Cloudflare and Google is opt-in. The app requests only the hostname and record type via HTTPS. Each service also sees the connection IP address.
- The desktop app saves the time of the last successful flush. A copied report may contain internal DNS information. Check the contents before sharing it.
- Official desktop downloads come from [GitHub Releases](https://github.com/sushidev-team/dns-refresh/releases). The release workflow checks the Developer ID signature, Apple notarization and the contents of the final ZIP. Keep macOS security checks enabled. If verification fails, stop and report the affected release privately.

## Verify a download

Download both files from the same release. In their directory, run the following commands with the GitHub CLI installed.

```sh
shasum -a 256 -c SHA256SUMS
gh attestation verify DNS-Refresh-macOS.zip --repo sushidev-team/dns-refresh --signer-workflow sushidev-team/dns-refresh/.github/workflows/release.yml
```

The checksum checks file integrity. The attestation ties the ZIP to the project's release workflow. The local build script produces a development build for use on the machine that compiled it.

## Contributing safely

Use a fork and open a pull request against `main`. Keep credentials and signing files outside the checkout. The CI jobs do not need Apple credentials. The release workflows reference secret names only. Put signing material in the appropriate protected GitHub environment.

The credential check rejects tracked key and configuration files and runs a checksum-pinned Gitleaks scan across the fetched history. The scanner redacts findings. A passing scan cannot prove that every possible secret is absent. If you accidentally publish a credential, revoke or rotate it immediately and report it privately. Removing the file in a later commit leaves the original in Git history.
