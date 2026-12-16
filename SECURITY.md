# Security

Please report vulnerabilities privately: open a confidential issue on
[forge.corbet.ch/corbet-infra/cbrm](https://forge.corbet.ch/corbet-infra/cbrm/issues) or mail the
maintainer listed there. Do not file them on the mirrors.

Design notes:

- The panel password is read from the environment or a command, kept in memory, never logged and
  never passed as a process argument. The session cookie is stored with mode 0600.
- `cbrm serve` requires a bearer token on every route, the schema included (constant-time comparison);
  the framework's own documentation routes are switched off; it listens on loopback by default.
- A dry run never reveals a secret and sends nothing that changes or submits anything. Typed console
  text and passwords never reach the audit log.
- Changing operations require the target to be repeated and are audit-logged.
- Console sessions use one-time tickets issued by the panel; cbrm does not store them.

<!-- ccid:security:begin (rendered by ccid render; do not edit by hand) -->
## How dependencies and security fixes are handled

- Dependencies are checked by [Renovate](https://docs.renovatebot.com/), with vulnerability alerts from [OSV](https://osv.dev/).
- Updates are grouped, and a group is merged into the primary branch only when its tests are green; a red update is not merged and stays visible as an issue until it is fixed.
- Renovate's dependency dashboard issue lists every pending, blocked and merged update.

## Copies run no CI

This repository may be mirrored to other forges. The copies run no CI: everything is built and tested once, on the primary forge, so a copy never produces a different result and no compute is spent twice. Releases, where a project has them, are built there and published to the copies.

## Reporting a problem

Open an issue in this repository's issue tracker on the forge you are using. On a public GitHub copy where private vulnerability reporting is enabled, use the Security tab and choose "Report a vulnerability" instead. Describe the impact; leave out working exploit details from a public issue.
<!-- ccid:security:end -->
