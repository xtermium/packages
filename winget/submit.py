"""Submits the latest xtermium release to winget-pkgs, as the GitHub account `gh` is signed in to.

winget.yml opens an issue here when a release is due. On Windows:
  python winget/submit.py        makes the manifest, checks it and opens the pull request
  python winget/submit.py try    makes and checks it only

The account must have signed Microsoft's Contributor License Agreement (xtonousou has), or the pull request can't
be merged: 0.12.0 waited for that, sent from an account of our own by a token in the workflow. wingetcreate
(Microsoft's tool, pinned) reads the new MSI and copies the rest from the version before. It gets no token: it only
writes files, and they reach the account's fork through `gh`.
"""
import hashlib, json, os, pathlib, re, subprocess, sys, tempfile, urllib.request

TOOL = "https://github.com/microsoft/winget-create/releases/download/v1.12.13.0/wingetcreate.exe"
TOOL_SHA256 = "24042bd37915805615e6cf969ac57c6439124c3fe85823327f5f3fb24bd9ffea"
ID, DIR, UP = "Xtermium.Xtermium", "manifests/x/Xtermium/Xtermium", "microsoft/winget-pkgs"


def gh(*args, data=None):
    """gh's answer, as JSON when it is that."""
    r = subprocess.run(["gh", *args], input=data, capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise SystemExit(f"gh {' '.join(args[:3])}: {r.stderr.strip()}")
    try:
        return json.loads(r.stdout)
    except ValueError:
        return r.stdout.strip()


def main(send):
    rel = gh("api", "repos/xtermium/xtermium/releases/latest")
    v = rel["tag_name"].removeprefix("v")
    name = f"xtermium_{v}_x64_en-US.msi"
    msi = next(a for a in rel["assets"] if a["name"] == name)
    title = f"New version: {ID} version {v}"
    if send and v in [x["name"] for x in gh("api", f"repos/{UP}/contents/{DIR}")]:
        raise SystemExit(f"{v} is in winget-pkgs")
    me = gh("api", "user")["login"]
    same = gh("pr", "list", "-R", UP, "--state", "open", "--search", f"{ID} {v} in:title", "--json", "number,author,url")
    mine = [p["url"] for p in same if p["author"]["login"] == me]
    if send and mine:
        raise SystemExit(f"{v} has an open pull request: {mine[0]}")

    work = pathlib.Path(tempfile.mkdtemp())
    exe = work / "wingetcreate.exe"
    urllib.request.urlretrieve(TOOL, exe)
    if hashlib.sha256(exe.read_bytes()).hexdigest() != TOOL_SHA256:
        raise SystemExit("wingetcreate.exe isn't the pinned one")
    env = {k: x for k, x in os.environ.items() if "TOKEN" not in k.upper()}
    subprocess.run([exe, "update", ID, "--version", v, "--urls", msi["browser_download_url"], "--release-notes-url", rel["html_url"],
                    "--release-date", rel["published_at"][:10], "--out", work / "out"], env=env, check=True)
    folder = next((work / "out").rglob(f"{ID}.installer.yaml")).parent
    subprocess.run(["winget", "validate", "--manifest", folder], check=True)
    installer = (folder / f"{ID}.installer.yaml").read_text(encoding="utf-8")
    sha = re.search(r"InstallerSha256: (\w+)", installer)[1].lower()
    if f"sha256:{sha}" != msi["digest"] or f"PackageVersion: {v}\n" not in installer.replace("\r\n", "\n"):
        raise SystemExit("the manifest isn't about this release's MSI")
    files = sorted(folder.iterdir())
    for f in files:
        print(f"\n##### {f.name}\n{f.read_text(encoding='utf-8')}")
    if not send:
        return print(f"{v}: made and checked, nothing sent")

    base = gh("api", f"repos/{UP}/git/ref/heads/master")["object"]["sha"]
    fork = f"repos/{me}/winget-pkgs/git"
    gh("repo", "fork", UP, "--clone=false")  # says so and goes on when it is there
    tree = {"base_tree": gh("api", f"repos/{UP}/git/commits/{base}")["tree"]["sha"],
            "tree": [{"path": f"{DIR}/{v}/{f.name}", "mode": "100644", "type": "blob", "content": f.read_text(encoding="utf-8")} for f in files]}
    tree = gh("api", f"{fork}/trees", "--input", "-", data=json.dumps(tree))["sha"]
    commit = gh("api", f"{fork}/commits", "--input", "-", data=json.dumps({"message": title, "tree": tree, "parents": [base]}))["sha"]
    gh("api", f"{fork}/refs", "--input", "-", data=json.dumps({"ref": f"refs/heads/{ID}-{v}", "sha": commit}))
    other = "".join(f"\nIt replaces #{p['number']}." for p in same)
    body = f"{ID} {v}, with the MSI of {rel['html_url']}. Validated with `winget validate`.{other}"
    print(gh("pr", "create", "-R", UP, "--base", "master", "--head", f"{me}:{ID}-{v}", "--title", title, "--body", body))


if __name__ == "__main__":
    main(sys.argv[1:] != ["try"])
