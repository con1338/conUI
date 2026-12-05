"""GitHub issues for the watchers: list the issues of a label, read the
markers in their bodies, open and update issues.

Shared by tools/forever/watch_forever.py (one issue per Forever build) and
tools/lootdata/watch_lootdata.py (one open issue per classic-db state).
Requests go through tools/ci/watch_versions.py fetch() (retries, GitHub
headers); its API is read on every call, so a test can point it at a
stand-in server.

A marker is an HTML comment in the issue body, "<!-- name:value -->": the
key a watcher deduplicates by. GitHub does not show it.
"""
import json
import re


def _w():
    import watch_versions as W  # tools/ci, next to this file
    return W


def list_issues(repo, token, label):
    """Every issue (open and closed) with the label, newest first, as GitHub
    returns them. RuntimeError when issues are off or GitHub answers with
    anything but 200."""
    W = _w()
    found, page = [], 1
    while True:
        status, text = W.fetch("%s/repos/%s/issues?labels=%s&state=all&per_page=100&page=%d"
                               % (W.API, repo, label, page), token)
        if status == 410:
            raise RuntimeError("issues are turned off for %s" % repo)
        if status != 200:
            raise RuntimeError("GitHub, issues of %s: HTTP %d" % (repo, status))
        batch = json.loads(text)
        found += [issue for issue in batch if "pull_request" not in issue]
        if len(batch) < 100:
            return found
        page += 1


def markers(issue, name):
    """The values of every "<!-- name:value -->" in the issue's body."""
    return re.findall(r"<!-- %s:(\S+) -->" % re.escape(name), issue.get("body") or "")


def marker(name, value):
    return "<!-- %s:%s -->" % (name, value)


def ensure_label(repo, token, label, color, description):
    """Create the label; an existing one (HTTP 422) is fine."""
    W = _w()
    W.fetch("%s/repos/%s/labels" % (W.API, repo), token, method="POST",
            data={"name": label, "color": color, "description": description})


def create_issue(repo, token, title, body, label):
    """-> the new issue's URL. RuntimeError unless GitHub answers 201."""
    W = _w()
    status, text = W.fetch("%s/repos/%s/issues" % (W.API, repo), token, method="POST",
                           data={"title": title, "body": body, "labels": [label]})
    if status != 201:
        raise RuntimeError("GitHub, new issue: HTTP %d %s" % (status, text[:200]))
    return json.loads(text).get("html_url")


def update_issue(repo, token, number, title, body):
    """Replace title and body of an issue -> its URL. RuntimeError unless
    GitHub answers 200."""
    W = _w()
    status, text = W.fetch("%s/repos/%s/issues/%d" % (W.API, repo, number), token, method="PATCH",
                           data={"title": title, "body": body})
    if status != 200:
        raise RuntimeError("GitHub, issue #%d: HTTP %d %s" % (number, status, text[:200]))
    return json.loads(text).get("html_url")
