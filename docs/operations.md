# Operating cbrm

## Credentials

Prefer `CBRM_CREDENTIALS_CMD` over the two plain variables: the password then stays in your secret
store and only exists in the process that needs it. cbrm never prints it and never passes it as a
command-line argument.

## Running the API for a team or for agents

```sh
export CBRM_CREDENTIALS_CMD="pass show hosting/bero-host"
export CBRM_API_TOKEN="$(openssl rand -base64 32)"   # give this to the clients
export CBRM_VMS="10001 10002 10003"                  # optional allow-list (does not limit the account-* features)
cbrm serve --host 127.0.0.1 --port 8765
```

Put a TLS reverse proxy in front if clients connect over a network, or keep it on loopback / a VPN.
Clients set `CBRM_API_URL` and `CBRM_API_TOKEN`; the panel password stays with the server.
The OpenAPI schema is at `GET /openapi.json` (with the token, like every route); load it into any OpenAPI viewer.

As a systemd service: run `cbrm serve` with `Environment=` / `EnvironmentFile=` for the variables
above, `StateDirectory=cbrm` and `Environment=XDG_STATE_HOME=%S`.

## State and audit

`$XDG_STATE_HOME/cbrm/` (default `~/.local/state/cbrm/`, mode 0700):

| File | Content |
|---|---|
| `cookies.json` | the panel session (0600); delete it to force a fresh login |
| `audit.log` | one line per changing request and its result, UTC |

## Desired state: scheduled tasks

The panel keeps no declaration of its own. A fleet keeps one in a TOML file and lets cbrm compare and converge:

```toml
schema = 1

[vms.10001]
machine = "web-01"                  # optional, for people only
[[vms.10001.tasks]]
action = "dump"                     # the values task-create takes
interval = "weekly"
weekday = "monday"                  # weekly and 2-weeks only
time = "01:42"                      # panel time (Europe/Berlin)
notification_mode = "failed_only"   # none (default), always, failed_only
```

```sh
cbrm plan tasks.toml                                     # reads only: the steps, or `no change`
cbrm plan machines/*/panel.toml                          # several files form one state (a VM in one only)
cbrm apply tasks.toml --confirm 10001 --confirm-destroy 10001
```

Every listed VM's task list is complete: `apply` creates what is missing, sets a differing e-mail notification and
deletes what is not declared (new tasks first, deletions last, so a moved backup never lapses); a VM that is not listed
is not touched. A task matches by action, interval, weekday and time of its next run. `apply` plans afresh and changes
nothing unless every VM the plan changes is repeated in `--confirm`, and every VM it creates a task on also in
`--confirm-destroy`; each step is the ordinary feature with its checks, audit line and verification, and the run stops
at the first step the panel does not show (exit 4).

## Checks before acting on a cluster member

cbrm acts on one server; it does not know your cluster. Before stopping or restarting a member, make
sure the others are healthy (quorum, replicas), and after a restart check that it came back — with
`cbrm console` if it waits at a boot or disk-unlock prompt.

## When the panel changes

BERO HOST can change its panel at any time. cbrm then fails loudly (`PanelError`, HTTP 502 from the
API) instead of guessing. To repair:

1. `cbrm --json status <vm>` and `cbrm logs <vm>` show which part broke.
2. Look at the page in a browser; compare with [architecture.md](architecture.md).
3. Fix the parser in `cbrm/panel.py`, add a test, release a patch version.

## Releasing

1. Update `CHANGELOG.md` and the version in `pyproject.toml`, `src/cbrm/__init__.py` and `flake.nix`, then
   regenerate the command reference: `python scripts/command_reference.py`.
2. Gates: `pytest`, `ruff check .`, `nix build` (runs the tests), and `cbrm doctor <vm>` against the live panel.
3. Commit, tag `vX.Y.Z` (signed) on the primary, push both.
4. Build from the tag: `git archive vX.Y.Z | tar -x -C <empty dir>`, there `uv build --out-dir ../dist`; check the
   metadata with `uvx twine check --strict ../dist/*` (twine 6.2 only reads metadata up to 2.4; if it refuses 2.5,
   check the README rendering with `readme_renderer` instead).
5. Create the Forgejo release for the tag with the wheel and the sdist attached, and upload to PyPI with
   `uv publish ../dist/*`, the upload token in `UV_PUBLISH_TOKEN`.
6. Check the upload: `uv tool run --from cbrm==X.Y.Z cbrm --version` in a clean environment.
7. Copy `docs/command-reference.md` to the wiki's `Command-reference.md`.
8. Bump the wheel pin of `nix/cbrm-lib.nix` (the library path for services that import `cbrm.service`): `version`, the
   file URL from `https://pypi.org/pypi/cbrm/X.Y.Z/json` (the `py3-none-any.whl` entry) and its hash
   (`nix hash convert --hash-algo sha256 --to sri <sha256 of that entry>`). The pin follows the published wheel, so it
   is a commit after the release, not part of it. `nix build .#cbrm-lib` proves it.

The mirrors follow the primary automatically.
