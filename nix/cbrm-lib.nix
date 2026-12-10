# cbrm-lib: the library path of the BERO HOST panel client, from the published wheel.
#
# Only the LIBRARY path is needed by a service that drives the panel from Python: `cbrm.service`
# imports the panel and the feature registry, and that import needs httpx and selectolax and
# nothing else. The CLI, the HTTP API, the MCP server and the VNC console are separate modules
# with their own dependencies (fastapi, uvicorn, mcp, vncdotool, pillow, websockets) and are
# deliberately not carried here. The package is therefore narrow: the released wheel plus its
# runtime dependencies. `pythonImportsCheck` proves the narrow closure is enough to import the
# Service path. The full application, with the tests, is `packages.<system>.cbrm`.
#
# The artifact is the PyPI release, the same code as the tag of that version. The pin follows
# the PUBLISHED wheel, so it is bumped after a release is uploaded (docs/operations.md, Releasing):
# version, the file URL and its hash together.
{
  lib,
  buildPythonPackage,
  fetchurl,
  httpx,
  selectolax,
  vncdotool,
  websockets,
}:
buildPythonPackage rec {
  pname = "cbrm";
  version = "0.6.1";
  format = "wheel";

  src = fetchurl {
    # the released wheel (PyPI JSON: files.pythonhosted.org, cbrm 0.6.1); the legacy /packages/py2.py3/... path
    # that fetchPypi builds no longer redirects, so the artifact URL is pinned explicitly.
    url = "https://files.pythonhosted.org/packages/e6/2b/922670c50aae3062e2fc66e7bb9f45766cf8f745ae323a36eab181db3e58/cbrm-0.6.1-py3-none-any.whl";
    hash = "sha256-OPdvgJZDhz0ogWueYoqc4S5s7hT+ylZ88XmUW2kGrO0=";
  };

  dependencies = [
    httpx
    selectolax
    vncdotool
    websockets
  ];

  # The wheel declares the dependencies of the WHOLE project (including the HTTP API and MCP server, which this
  # package does not carry). Only the import closure of `cbrm.service` is owed here; pythonImportsCheck proves it.
  dontCheckRuntimeDeps = true;
  doCheck = false;
  pythonImportsCheck = [ "cbrm.service" ];

  meta = {
    description = "Library path of the BERO HOST panel client (read + power features)";
    homepage = "https://git.corbet.ch/corbet-infra/cbrm";
    # LGPL-3.0-only WITH LGPL-3.0-linking-exception (house license); nixpkgs has no name for the exception.
    license = lib.licenses.lgpl3Only;
  };
}
