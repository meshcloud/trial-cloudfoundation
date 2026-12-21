"""Removes organization.viewer from STACKIT org members that have no role on any folder or project."""

import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

RESOURCE_MANAGER = "https://resource-manager.api.stackit.cloud/v2"
AUTHORIZATION = "https://authorization.api.stackit.cloud/v2"
VIEWER = "organization.viewer"
SUMMARY_FILE = Path("summary.md")

ORG = os.environ["STACKIT_ORGANIZATION_ID"]


def access_token():
    if token := os.environ.get("STACKIT_ACCESS_TOKEN"):
        return token
    with tempfile.NamedTemporaryFile("w", suffix=".json") as key:
        key.write(os.environ["STACKIT_SERVICE_ACCOUNT_KEY"])
        key.flush()
        return subprocess.check_output(
            ["stackit", "auth", "activate-service-account", "--service-account-key-path", key.name, "--only-print-access-token"],
            text=True,
        ).strip()


TOKEN = access_token()


def call(method, url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": f"Bearer {TOKEN}",
        "Content-Type": "application/json",
    })
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            return response.status, response.read().decode()
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode(errors="replace")


def get(url):
    status, body = call("GET", url)
    if status != 200:
        raise RuntimeError(f"GET {url} returned HTTP {status}: {body[:300]}")
    return json.loads(body)


def paged(url, page_size=100):
    items, offset = [], 0
    while True:
        page = get(f"{url}&limit={page_size}&offset={offset}").get("items") or []
        items += page
        if len(page) < page_size:
            return items
        offset += page_size


def members(resource_type, resource_id):
    return get(f"{AUTHORIZATION}/{resource_type}/{resource_id}/members").get("members") or []


def subjects_with_child_roles():
    folders, projects, queue = [], [], [ORG]
    while queue:
        container = queue.pop()
        children = [f["folderId"] for f in paged(f"{RESOURCE_MANAGER}/folders?containerParentId={container}")]
        folders += children
        queue += children
        projects += paged(f"{RESOURCE_MANAGER}/projects?containerParentId={container}")
    # STACKIT answers 403 for the members of a project in deletion, even to an org owner.
    live_projects = [p["projectId"] for p in projects if p.get("lifecycleState") != "DELETING"]
    print(f"Walked {len(folders)} folders and {len(live_projects)} projects ({len(projects) - len(live_projects)} in deletion skipped)")
    with ThreadPoolExecutor(8) as pool:
        lists = list(pool.map(lambda f: members("folder", f), folders))
        lists += pool.map(lambda p: members("project", p), live_projects)
    return {m["subject"].lower() for ms in lists for m in ms}


def is_kept(subject):
    local, _, domain = subject.partition("@")
    return domain == "meshcloud.io" and "+" not in local


def find_candidates():
    roles = {}
    for m in members("organization", ORG):
        roles.setdefault(m["subject"].lower(), set()).add(m["role"])
    viewer_only = {s for s, r in roles.items() if r == {VIEWER}}
    unused = sorted(viewer_only - subjects_with_child_roles())
    kept = [s for s in unused if is_kept(s)]
    remove = [s for s in unused if not is_kept(s)]
    print(f"{len(roles)} org members, {len(viewer_only)} with only {VIEWER}, {len(unused)} of them without folder or project role")
    return remove, kept


def remove_viewer(subject):
    status, body = call("POST", f"{AUTHORIZATION}/{ORG}/members/remove", {
        "resourceType": "organization",
        "members": [{"subject": subject, "role": VIEWER}],
    })
    if status == 200:
        return "removed", ""
    if status == 400 and "FailedPrecondition" in body:
        return "refused", body[:300]
    return "failed", f"HTTP {status}: {body[:300]}"


def write_summary(results, kept):
    lines = ["# STACKIT org viewer cleanup", "",
             f"Removes `{VIEWER}` from members of organization `{ORG}` without a folder or project role.", ""]
    for outcome in ("removed", "refused", "failed"):
        subjects = [s for s, (o, _) in results.items() if o == outcome]
        lines.append(f"- {outcome}: {len(subjects)}" + "".join(f"\n  - `{s}`" for s in subjects))
    lines.append(f"- kept: {len(kept)}" + "".join(f"\n  - `{s}`" for s in kept))
    SUMMARY_FILE.write_text("\n".join(lines) + "\n")


def main():
    remove, kept = find_candidates()
    for subject in kept:
        print(f"kept {subject}")
    results = {}
    for subject in remove:
        results[subject] = remove_viewer(subject)
        outcome, details = results[subject]
        print(f"{outcome} {subject} {details}".rstrip())
    write_summary(results, kept)
    if any(outcome == "failed" for outcome, _ in results.values()):
        sys.exit(1)


if __name__ == "__main__":
    main()
