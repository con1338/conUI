"""wago.tools, read-only: the WoW: Forever builds, what changed between two
builds, client tables (DB2) as CSV and single client files.

wago.tools keeps every build of the product "wowf" with its files. Used by
tools/forever/watch_forever.py; no key, no account. Every answer is plain
data (CSV, JSON, Lua or XML text): nothing here runs what it downloads.

  builds()                       -> [{"version", "created"}], oldest first
  build_diff(old, new)           -> {"counts", "complete", "files": [{"action", "fdid", "path", "type"}]}
  table(name, build)             -> (header, rows) of a client table
  file(fdid, build)              -> the bytes of a client file in that build
"""
import csv
import html
import io
import json
import os
import re
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = (os.environ.get("WAGO_URL") or "https://wago.tools").rstrip("/")
PRODUCT = "wowf"
USER_AGENT = "conUI-forever-watch"
PAUSE = 0.3  # seconds between requests: a daily run, no hurry
MAX_PAGES = 200  # 25 files a page; a normal build changes 2 to 60 pages


class WagoError(RuntimeError):
    def __init__(self, message, status=None, body=b""):
        RuntimeError.__init__(self, message)
        self.status = status
        self.body = body or b""


# wago.tools' answer for a table a build doesn't have. A 400 with anything else
# (an HTML page for a build whose tables it hasn't exported yet) is an error:
# reading it as "no table" would make every row look removed.
TABLE_MISSING = b"Table not found"


class Client:
    """One run's connection: a small pause between requests, a few retries,
    and an optional cache folder so a local run can repeat without
    downloading again."""

    def __init__(self, cache=None, opener=None):
        self.cache = cache
        self.opener = opener or self._urlopen
        self.requests = 0
        self._last = 0.0

    # ------------------------------------------------------------------
    @staticmethod
    def _urlopen(url):
        request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        with urllib.request.urlopen(request, timeout=120) as response:
            return response.status, response.read()

    def get(self, path, cache_name=None):
        """GET BASE + path -> bytes. 404 -> None. Other errors raise WagoError."""
        cached = os.path.join(self.cache, cache_name) if (self.cache and cache_name) else None
        if cached and os.path.exists(cached):
            with open(cached, "rb") as fh:
                return fh.read()
        url = BASE + path
        last = None
        for attempt in range(3):
            wait = PAUSE - (time.time() - self._last)
            if wait > 0:
                time.sleep(wait)
            self._last = time.time()
            self.requests += 1
            try:
                status, body = self.opener(url)
            except urllib.error.HTTPError as exc:
                if exc.code == 404:
                    return None
                if exc.code < 500 and exc.code != 429:
                    try:
                        body = exc.read(4096)
                    except OSError:
                        body = b""
                    raise WagoError("%s: HTTP %d" % (url, exc.code), exc.code, body)
                last = "HTTP %d" % exc.code
            except (urllib.error.URLError, TimeoutError, OSError) as exc:
                last = str(getattr(exc, "reason", exc))
            else:
                if status == 404:
                    return None
                if status < 500 and status not in (200, 429):
                    raise WagoError("%s: HTTP %d" % (url, status), status, body[:4096])
                if status == 200:
                    if cached:
                        os.makedirs(os.path.dirname(cached), exist_ok=True)
                        with open(cached, "wb") as fh:
                            fh.write(body)
                    return body
                last = "HTTP %d" % status
            time.sleep(5 * (attempt + 1))
        raise WagoError("%s: %s" % (url, last))

    # ------------------------------------------------------------------
    def builds(self, product=PRODUCT):
        """Every build wago.tools knows for the product, oldest first."""
        body = self.get("/api/builds")
        if body is None:
            raise WagoError("/api/builds: not found")
        try:
            data = json.loads(body.decode("utf-8"))
        except ValueError as exc:
            raise WagoError("/api/builds: %s" % exc)
        seen, out = set(), []
        for row in data.get(product) or []:
            version = row.get("version") or ""
            if version and version not in seen and build_number(version) is not None:
                seen.add(version)
                out.append({"version": version, "created": row.get("created_at") or ""})
        out.sort(key=lambda row: build_key(row["version"]))
        return out

    def build_diff(self, old, new, max_pages=MAX_PAGES):
        """The files that differ between two builds of the product. A diff
        longer than max_pages (a reinstall-sized build: the first Forever
        builds changed 225,000 files) comes back with only its counts and
        complete=False."""
        files, counts, page, last = [], None, 1, 1
        while page <= last:
            path = "/builds-diff?" + urllib.parse.urlencode({"from": old, "to": new, "page": page})
            body = self.get(path)
            if body is None:
                raise WagoError("%s: not found" % path)
            props = page_props(body.decode("utf-8", "replace"))
            items = props.get("items") or {}
            if counts is None:
                counts = props.get("counts") or {}
            for row in items.get("data") or []:
                files.append({"action": row.get("Action") or "", "fdid": row.get("FDID"),
                              "path": (row.get("Filename") or "").lower(), "type": (row.get("Type") or "").lower()})
            last = int(items.get("last_page") or 1)
            if last > max_pages:
                return {"counts": counts or {}, "complete": False, "files": []}
            page += 1
        return {"counts": counts or {}, "complete": True, "files": files}

    def table(self, name, build):
        """(header, rows) of a client table in a build; None if the build has no such table."""
        path = "/db2/%s/csv?%s" % (urllib.parse.quote(name), urllib.parse.urlencode({"build": build}))
        try:
            body = self.get(path, "db2/%s-%s.csv" % (name, build))
        except WagoError as exc:
            if exc.status == 400 and TABLE_MISSING in exc.body:  # {"errors":"Table not found."}
                return None
            raise
        if body is None:
            return None
        return parse_csv(body, path)

    def file(self, fdid, build):
        """A client file's bytes in a build, None if the build doesn't have it."""
        path = "/api/casc/%d?%s" % (int(fdid), urllib.parse.urlencode({"version": build}))
        return self.get(path, "casc/%d-%s" % (int(fdid), build))


# ----------------------------------------------------------------------
def page_props(text):
    """wago.tools pages carry their data as JSON in data-page="…"."""
    match = re.search(r'data-page="([^"]*)"', text)
    if not match:
        raise WagoError("page without data")
    try:
        return json.loads(html.unescape(match.group(1))).get("props") or {}
    except ValueError as exc:
        raise WagoError("page data: %s" % exc)


def parse_csv(body, path="csv"):
    text = body.decode("utf-8-sig", "replace")
    if text.lstrip().startswith(("{", "<")):  # an answer in JSON or HTML, not a table
        if TABLE_MISSING in body:
            return None
        raise WagoError("%s: not a table (%s)" % (path, text.strip()[:80]))
    reader = csv.reader(io.StringIO(text, newline=""))
    rows = list(reader)
    if not rows:
        return None
    return rows[0], rows[1:]


def build_number(version):
    match = re.match(r"^\d+\.\d+\.\d+\.(\d+)$", version or "")
    return int(match.group(1)) if match else None


def build_key(version):
    """Sort key: "1.60.1.71139" -> (1, 60, 1, 71139)."""
    return tuple(int(part) for part in re.findall(r"\d+", version or ""))
