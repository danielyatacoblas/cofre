# Security policy

Cofre stores personal financial data, so security reports are welcome and handled first.

## Supported versions

| Version | Supported |
|---|---|
| Latest release | Yes |
| Older releases | No: update to the latest release |

## Reporting a vulnerability

- Do not open a public issue, pull request or discussion for a vulnerability.
- Use GitHub's private vulnerability reporting: the repository's **Security** tab → **Report a vulnerability**. If it is not available, contact the maintainer through the GitHub profile [@danielyatacoblas](https://github.com/danielyatacoblas) and ask for a private channel.
- Include the version, the device and Android version, steps to reproduce and the impact you expect.
- Never send real financial data, recovery phrases or `.cofre` backups. Use the demo build (`--dart-define=COFRE_DEMO=true`) to reproduce.

You will get an acknowledgement as soon as possible. Fixes ship as a `hotfix/*` branch and a new release with a changelog entry.

## Scope

In scope: the encrypted database and its key handling, the recovery phrase, `.cofre` backups, biometric unlock, receipt and photo handling, NFC tags, and anything that could make data leave the device.

Out of scope: a rooted or compromised device, an attacker who already knows the device PIN or the recovery phrase, and the demo build, which simulates biometrics on purpose.

## Design notes

The security model and its known limitations are described in the README ("Security & privacy") and in [docs/architecture.md](docs/architecture.md).
