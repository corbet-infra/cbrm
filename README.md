# cbrm

<!-- ccid:security:begin (rendered by ccid render; do not edit by hand) -->
**Security and dependencies:** watched by Renovate (with OSV vulnerability alerts); an update is merged only when its tests pass. See the [security policy](SECURITY.md).
<!-- ccid:security:end -->

[![PyPI](https://img.shields.io/pypi/v/cbrm)](https://pypi.org/project/cbrm/)
[![Python](https://img.shields.io/pypi/pyversions/cbrm)](https://pypi.org/project/cbrm/)
[![License: LGPL-3.0 with linking exception](https://img.shields.io/badge/license-LGPL--3.0%20%2B%20linking%20exception-blue)](https://forge.corbet.ch/corbet-infra/cbrm/src/branch/main/LICENSE.md)

cbrm manages BERO HOST KVM rootservers through the provider's customer panel, which has no API of its
own. It drives the panel's pages, forms and Livewire components, and it speaks the panel's noVNC
websocket to capture the VNC console and send keystrokes. The same operations are exposed as a CLI
(`cbrm`), an HTTP API (`cbrm serve`), an MCP stdio server (`cbrm-mcp`) and a Python library. The
repository also carries the `bero` skill in `skills/bero/SKILL.md`.

cbrm never spends money: renewals, upgrades and orders are read-only and stay in the panel. No
sibling repository of this family is known to consume cbrm; its interfaces are the CLI, the HTTP
API and the MCP server.

```sh
uv tool install cbrm        # or: pipx install cbrm; Python 3.11+
```

## Quick start

The panel login comes from `CBRM_USER` and `CBRM_PASSWORD`, or from a command in
`CBRM_CREDENTIALS_CMD` that prints the user and password on two lines.

```sh
export CBRM_USER="panel-user"
export CBRM_PASSWORD="panel-password"

cbrm vms
cbrm logs 10001 --n 5
cbrm console 10001 --out screen.png
cbrm power 10001 --action restart --confirm 10001
```

`cbrm features` lists every operation without a panel login. `cbrm <command> --help` explains one
command. A command's VM number is the number `cbrm vms` shows.

MCP clients start `cbrm-mcp` as a stdio server:

```sh
CBRM_CREDENTIALS_CMD="credential-command" uvx --from cbrm cbrm-mcp
```

To serve several clients from one process that holds the panel credential:

```sh
export CBRM_API_TOKEN="$(openssl rand -base64 32)"
cbrm serve --host 127.0.0.1 --port 8765
```

```sh
export CBRM_API_URL="http://127.0.0.1:8765"
export CBRM_API_TOKEN="same-token"
cbrm vms
```

## Safety model

- `read` commands only read. `secret`, `change` and `destroy` commands require the target repeated as
  `--confirm VM`; `destroy` commands also require `--confirm-destroy VM`. Account-wide commands
  (`account-*`) accept the VM or the word `account`.
- `--dry-run` shows what would be sent; it sends nothing that changes anything and never reveals a
  secret.
- `CBRM_VMS` limits VM-scoped commands to the listed servers. `account-*` commands act on the whole
  account and are not limited by the VM allow-list; the VM only names the account context.
- `secret`, `change` and `destroy` commands are written to `audit.log`, with secrets and typed
  console text replaced by `<given>`.
- A change whose effect the panel does not show afterwards returns `verified: false`; "could not
  tell" is `verified: null`, never `false`.

## Configuration

cbrm has no configuration file; it reads the environment.

| Variable | Type | Default | Meaning |
|---|---|---|---|
| `CBRM_USER` | string | unset | Panel login user, used together with `CBRM_PASSWORD`. |
| `CBRM_PASSWORD` | string | unset | Panel login password. |
| `CBRM_CREDENTIALS_CMD` | string (shell command) | unset | Run with `shlex.split`; its first two stdout lines are the user and password. Used when `CBRM_USER` and `CBRM_PASSWORD` are not both set. |
| `CBRM_VMS` | space-separated strings | unset (all VMs) | Allow-list for VM-scoped commands and for `vms`. It does not limit `account-*` commands. |
| `CBRM_API_URL` | URL string | unset | Base URL of a remote `cbrm serve`. When set, the CLI and MCP server use the HTTP client instead of the in-process panel. |
| `CBRM_API_TOKEN` | string | unset | Bearer token required by `cbrm serve` on every route; clients send it with `CBRM_API_URL`. |
| `CBRM_ATTACH_DIR` | directory path | unset | Ticket attachments are read only from here; with it unset, attachments are refused. |
| `CBRM_DEBUG` | string | unset | When non-empty, the CLI re-raises unexpected exceptions instead of printing one line. |
| `XDG_STATE_HOME` | directory path | `~/.local/state` | Base of the state directory; cbrm uses `$XDG_STATE_HOME/cbrm` (mode 0700). |

State and audit files:

| File | Content |
|---|---|
| `$XDG_STATE_HOME/cbrm/cookies.json` | Panel session cookies (mode 0600); delete it to force a fresh login. |
| `$XDG_STATE_HOME/cbrm/audit.log` | One UTC line per changing request and its result (mode 0600). |

## Commands

`cbrm [--json] <command> [<vm>] [--argument …]`

`--version` prints `cbrm <version>`. `--json` must come before the command and prints machine-readable
output. Every command accepts `-h`/`--help`. All feature commands take the VM as a positional
argument; for `account-*` commands it is optional and defaults to the first allowed VM. `plan` and
`apply` take one or more TOML files.

The tables list each command's own arguments. `?` marks an optional argument; `…` marks one that takes
several values. In addition, every `secret`, `change` and `destroy` feature command has `--confirm VM`,
every `destroy` feature command has `--confirm-destroy VM`, and every non-`read` feature command has
`--dry-run`. `console` and `account-invoice-download` have a required `--out FILE`. The generated
`docs/command-reference.md` repeats these tables with each command's exact `--help` text.

### Server: state and logs

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `status` | read | vm | – | Show state, host name, addresses and last backup |
| `logs` | read | vm | `--n N?` (20) `--search TEXT?` `--page N?` (1) | Show the panel's action log, newest first |
| `activity` | read | vm | `--n N?` (20) | Show who did what to the server in the panel |
| `running-task` | read | vm | – | Show the task the panel is running right now |
| `stats` | read | vm | – | Show current CPU, RAM, disk and network use |
| `stats-history` | read | vm | `--timeframe {hour,day,week,month,year}?` (hour) `--metric {cpu,ram,disk,network}?` (cpu) | Show CPU, RAM, disk or network figures over time |
| `updates` | read | vm | – | Show the pending server updates |

### Server: console and power

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `console` | read | vm | `--out FILE` (required) | Take a screenshot of the VNC console |
| `console-input` | change | vm | `--text TEXT?` `--keys KEY…?` `--repeat N?` (1) `--interval SECONDS?` (1.0) | Type text and press keys at the console |
| `power` | change | vm | `--action {start,stop,shutdown,restart}` | Start, stop, shut down or restart the VM |
| `updates-install` | change | vm | – | Install the pending server updates |

### Server: installation, ISOs, drives, boot, rescue

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `templates` | read | vm | – | List the operating systems the panel can install |
| `reinstall` | destroy | vm | `--template NAME` `--ssh-keys NAME…?` | Reinstall from a template, erasing the disk |
| `root-password` | secret | vm | – | Show the root password |
| `set-root-password` | change | vm | `--password PASSWORD?` | Set or generate the root password |
| `isos` | read | vm | `--search TEXT?` | List the ISO images the panel can insert |
| `iso-add` | change | vm | `--url URL` `--title TITLE` | Add your own ISO from a public URL |
| `iso-mount` | change | vm | `--drive DRIVE` `--iso ID\|TITLE\|FILE` | Insert an ISO into a CD drive |
| `iso-unmount` | change | vm | `--drive DRIVE` | Remove the ISO from a CD drive |
| `drives` | read | vm | – | List the CD drives and what is inserted |
| `drive-add` | change | vm | – | Add a CD drive |
| `drive-delete` | change | vm | `--drive DRIVE` | Remove a CD drive |
| `boot-order` | read | vm | – | Show the boot order |
| `boot-order-set` | change | vm | `--order KEY…` | Set the boot order |
| `rescue` | read | vm | – | Show the rescue system state and images |
| `rescue-enable` | change | vm | `--image ID\|TITLE\|FILE` | Boot into a rescue image next time |
| `rescue-disable` | change | vm | – | Leave the rescue system |

### Server: names, addresses, network, firewall

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `hostname-set` | change | vm | `--hostname NAME` | Set the VM's host name |
| `rename` | change | vm | `--name NAME` | Rename the product in the panel |
| `addresses` | read | vm | – | List IP addresses with gateway and reverse DNS |
| `rdns-set` | change | vm | `--address IP` `--name NAME` | Set the reverse DNS name of an address |
| `network-reset` | destroy | vm | – | Reset the network configuration and software firewall |
| `network-connect` | change | vm | `--network ID` | Connect the VM to an internal network |
| `network-disconnect` | change | vm | – | Disconnect the VM from its internal network |
| `network-address-set` | change | vm | `--address IPV4` | Change the VM's internal IP address |
| `firewall` | read | vm | – | Show the server's firewall and mail-port state |
| `firewall-unassign` | change | vm | – | Remove the firewall from the server |
| `mail-unlock-request` | change | vm | `--purpose TEXT` `--hostname NAME` `--accept-terms {yes}` | Ask BERO to unlock the mail ports |

### Server: backups and scheduled tasks

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `backups` | read | vm | – | List backups and free backup slots |
| `automatic-backup-status` | read | vm | – | Show the automatic backup's state and schedule |
| `backup-create` | change | vm | `--title TITLE` | Create a backup now |
| `backup-restore` | destroy | vm | `--backup ID` `--live {yes,no}?` (yes) | Restore the whole VM from a backup |
| `backup-delete` | destroy | vm | `--backup ID` | Delete a backup |
| `tasks` | read | vm | – | List the scheduled tasks |
| `task-create` | destroy | vm | `--action ACTION` `--interval INTERVAL` `--start "YYYY-MM-DD HH:MM"` `--notification-mode MODE?` `--notification-email ADDRESS?` | Schedule a repeating action such as a backup |
| `task-delete` | change | vm | `--task ID` | Delete a scheduled task |
| `task-notification-set` | change | vm | `--task ID` `--notification-mode MODE` `--notification-email ADDRESS?` | Set a scheduled task's e-mail notification |

### Server: runtime and SSH keys (read only)

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `renewal` | read | vm | – | Show remaining runtime, renewal options and credit |
| `ssh-keys` | read | vm | – | List the stored SSH keys by name |

### Account: SSH keys and codes

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `account-ssh-keys` | read | account | – | List the SSH keys stored in the account |
| `account-ssh-key-import` | change | account | `--name NAME` `--public-key LINE` | Store a public SSH key in the account |
| `account-ssh-key-delete` | change | account | `--key ID\|NAME` | Delete a stored SSH key from the account |
| `account-codes` | read | account | – | Show the account's share and transfer codes |
| `account-code-regenerate` | change | account | `--code {share,transfer}` | Replace the share or transfer code with a new one |

### Account: internal networks

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `account-networks` | read | account | – | List internal networks with subnets and servers |
| `account-network-create` | change | account | `--title TITLE` `--description TEXT?` | Create an internal network |
| `account-network-edit` | change | account | `--network ID` `--title TITLE?` `--description TEXT?` | Change an internal network's title or description |
| `account-network-server-add` | change | account | `--network ID` `--server VM` | Add a server to an internal network |
| `account-network-server-remove` | change | account | `--network ID` `--server VM` | Remove a server from an internal network |
| `account-network-delete` | destroy | account | `--network ID` | Delete an internal network without servers |

An empty `--description ""` clears a network's description. The panel assigns subnets and limits how
many networks an account may have.

### Account: firewalls

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `account-firewalls` | read | account | – | List firewalls, their servers and the templates |
| `account-firewall` | read | account | `--firewall ID` | Show one firewall's policies, rules and servers |
| `account-firewall-create` | change | account | `--title TITLE` `--template TEMPLATE?` | Create a firewall from a template |
| `account-firewall-edit` | change | account | `--firewall ID` `--title TITLE?` `--policy-in {ACCEPT,DROP}?` `--policy-out {ACCEPT,DROP}?` | Rename a firewall or set its default policies |
| `account-firewall-server-remove` | change | account | `--firewall ID` `--server VM` | Remove a server from a firewall |

### Account: support tickets

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `account-tickets` | read | account | `--search TEXT?` `--page N?` (1) | List support tickets, newest first |
| `account-ticket` | read | account | `--ticket ID` | Show one support ticket with its whole thread |
| `account-ticket-create` | change | account | `--subject TEXT` `--text TEXT` `--product VM?` `--attach FILE…?` | Open a support ticket |
| `account-ticket-reply` | change | account | `--ticket ID` `--text TEXT` `--attach FILE…?` | Reply to an open support ticket |
| `account-ticket-close` | change | account | `--ticket ID` | Close a support ticket; it cannot be reopened |

Attachments are relative to `CBRM_ATTACH_DIR`: at most five files, 10 MiB each.

### Account: credit and bookkeeping (read only)

| Command | Risk | Scope | Arguments | Purpose |
|---|---|---|---|---|
| `account-credit` | read | account | – | Show the account's credit balance |
| `account-invoices` | read | account | `--search TEXT?` `--page N?` (1) | List the account's invoices, newest first |
| `account-invoice-download` | read | account | `--invoice NUMBER` `--out FILE` (required) | Download one invoice as PDF |
| `account-orders` | read | account | `--search TEXT?` `--page N?` (1) | List the account's orders |
| `account-transactions` | read | account | `--search TEXT?` `--page N?` (1) | List the account's credit transactions |

### General

| Command | Arguments | Purpose |
|---|---|---|
| `vms` | – | List the account's VMs (within `CBRM_VMS`): state, host name, addresses, last backup and last installed template |
| `features` | – | List every operation with its risk and scope; with `--json` also its help and parameters. Needs no panel login |
| `doctor` | `VM` | Check read-only that the panel still offers every feature: `ok`, `BROKEN: reason`, or `untested`. Exits 3 if a feature is broken |
| `plan` | `FILE…` | Show what makes the panel match a desired-state file, or `no change`. Reads only |
| `apply` | `FILE… [--confirm VM…] [--confirm-destroy VM…]` | Plan afresh and run the steps; changes nothing unless every changed VM is confirmed, with `--confirm-destroy` for each task it creates |
| `serve` | `--host HOST` (127.0.0.1) `--port PORT` (8765) | Run the HTTP API; needs `CBRM_API_TOKEN` |

`apply` exits 4 when the run is incomplete or a step's verification returned `false`. A feature
command also exits 4 when its `verified` field is `false`.

## Desired state: `plan` and `apply`

A desired-state file is TOML. It declares the complete scheduled-task list of each VM it names; a VM
that is not listed is not touched. A task matches on action, interval, weekday and the time of its
next run.

```toml
schema = 1

[vms.10001]
machine = "web-01"                  # optional, for people only
[[vms.10001.tasks]]
action = "dump"                     # the panel's values, as task-create takes them
interval = "weekly"
weekday = "monday"                  # weekly and 2-weeks only
time = "01:42"                      # panel time (Europe/Berlin)
notification_mode = "failed_only"   # none (default), always, failed_only
# notification_email = "ops@example.org"
```

| Key | Type | Required | Meaning |
|---|---|---|---|
| `schema` | integer | yes | Must be `1`. |
| `vms` | table | no (may be empty) | One entry per VM number. |
| `vms.<vm>.machine` | string | no | A label for people; not sent to the panel. |
| `vms.<vm>.tasks` | array of tables | no | The VM's complete task list. |
| `tasks[].action` | string | yes | The panel's action value, e.g. `dump`, `start`, `restart`, `shutdown`, `stop`. |
| `tasks[].interval` | string | yes | The panel's interval value, e.g. `daily`, `weekly`, `monthly`. |
| `tasks[].weekday` | string | for `weekly`/`2-weeks` only | `monday` … `sunday`; not allowed for other intervals. |
| `tasks[].time` | string | yes | `HH:MM` in panel time (Europe/Berlin). |
| `tasks[].notification_mode` | string | no | `none` (default), `always` or `failed_only`. |
| `tasks[].notification_email` | string | no | Another address than the account's; needs a mode other than `none`. |

`plan` produces steps named `task-create`, `task-notification-set` and `task-delete`. `apply` runs
them through those features, each with its own checks, audit line and verification.

## HTTP API

`cbrm serve` exposes the same registry and rules. Every route, including the schema, requires
`Authorization: Bearer $CBRM_API_TOKEN`.

| Method and path | Body / query | Purpose |
|---|---|---|
| `GET /features` | – | Every feature with risk, scope, summary, help, return type and parameters |
| `GET /vms` | – | The account's VMs (within `CBRM_VMS`) |
| `GET /vms/{vm}/doctor` | – | The `doctor` report for one VM |
| `GET /vms/{vm}/{feature}` | arguments as query parameters | Read-only features only; a change returns 403 |
| `POST /vms/{vm}/{feature}` | `{"args": {}, "confirm": null, "confirm_destroy": null, "dry_run": false}` | Any feature |
| `GET /openapi.json` | – | The OpenAPI schema (authenticated; `/docs` and `/redoc` are disabled) |

Errors: 401 for a bad token, 403 `kind: refused` for a rule refusal, 409 `kind: panel-changed` when a
contract check failed and nothing was sent, 502 `kind: panel-error` for a panel failure. Binary
results are returned as `image/png` or `application/pdf`.

## MCP server

`cbrm-mcp` runs a stdio MCP server. It exposes one tool per feature, named `bero_<command>` with `-`
written as `_` (for example `bero_power`, `bero_account_ticket_create`), plus `bero_vms` and
`bero_doctor`.

Each tool's keyword arguments are `vm`, the feature's own parameters, and for non-`read` features
`confirm`; `destroy` features also take `confirm_destroy`; all non-`read` features take
`dry_run=false`. For `account-*` features `vm` is optional. A PNG result is returned as an image; a
PDF is returned as `{"type": "application/pdf", "bytes": N, "base64": "…"}`. With `CBRM_API_URL`
set, `cbrm-mcp` is a client of that API and does not hold the panel credential.

## Python library

| Item | Purpose |
|---|---|
| `cbrm.Panel(user, password, state_dir=None)` | Logged-in panel transport: `products`, `status`, `logs`, `console_session`, `templates`, `ssh_keys`, `root_password`, `power`, `reinstall`, `download`, `page`, `get_json`, `set_root_password`. |
| `cbrm.Console(host, port, password)` | Context manager for a noVNC session: `png()`, `capture(path)`, `type(text)`, `keys(*names, repeat=1, interval=1.0)`. |
| `cbrm.Service(panel, allow=None, audit=None)` | Applies the rules: `run(name, vm, args, confirm=…, confirm_destroy=…, dry_run=…)`, `vms()`, `features()`, `check(vm)`. |
| `cbrm.service.feature_list()` | The registry as the serialisable list used by `GET /features`. |
| `cbrm.client.Client(url, token)`, `cbrm.client.backend()` | HTTP client for a remote `cbrm serve`, and the choice between that client and the in-process `Service`. |
| `cbrm.api.create_app(service)` | Build the FastAPI application. |
| `cbrm.mcp.mcp`, `cbrm.mcp.main()` | The MCP server object and its stdio entry point. |
| `cbrm.desired.load`, `load_all`, `plan`, `apply` | Read desired-state files and compute or run the steps. |
| `cbrm.PanelError`, `cbrm.ContractError`, `cbrm.ServiceError` | Panel failure, panel-changed contract failure, and a rule refusal. |
| `cbrm.__version__` | The package version. |

## Build and test

The build backend is hatchling (`pyproject.toml`); the package requires Python 3.11 or newer.

```sh
pytest                        # unit tests; no network, fixtures in tests/fixtures
ruff check .                  # lint; rules in pyproject.toml
nix develop                   # Python with dependencies, pytest and ruff
nix build                     # build the package; runs the tests
```

`nix build .#cbrm-lib` builds the library path alone (httpx and selectolax, from the published wheel) for a
service that imports `cbrm.service` and has no use for the CLI, the API or the MCP server.

Without Nix:

```sh
uv run --with pytest pytest
uvx ruff check .
```

The command reference is generated from the registry and the CLI's own help:

```sh
python scripts/command_reference.py        # writes docs/command-reference.md
```

Tests never touch the network: the panel is a fake serving reduced, anonymised renderings from
`tests/fixtures`. `tests/test_docs.py` fails when the generated command reference is out of date.

Documentation is in the [wiki](https://forge.corbet.ch/corbet-infra/cbrm/wiki):
[Installation and credentials](https://forge.corbet.ch/corbet-infra/cbrm/wiki/Installation-and-credentials),
[Usage](https://forge.corbet.ch/corbet-infra/cbrm/wiki/Usage),
[Safety model](https://forge.corbet.ch/corbet-infra/cbrm/wiki/Safety-model),
[Command reference](https://forge.corbet.ch/corbet-infra/cbrm/wiki/Command-reference).
Issues and pull requests go to [forge.corbet.ch/corbet-infra/cbrm](https://forge.corbet.ch/corbet-infra/cbrm);
GitHub, GitLab and Bitbucket are read-only mirrors. cbrm is independent and not affiliated with BERO
HOST. License: LGPL-3.0-only WITH LGPL-3.0-linking-exception
([LICENSE.md](https://forge.corbet.ch/corbet-infra/cbrm/src/branch/main/LICENSE.md)).
