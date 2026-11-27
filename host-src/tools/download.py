#!/usr/bin/env python3
"""Downloads every site's static content from a goober host (stdlib only), so the sites can
live on without goober.

    tools/download.py OUT [DOMAIN ...]

For each site (every tenant's domain, or only the DOMAINs named), OUT/<domain>/ gets:

    source/        every stored content file exactly as stored: markdown and HTML pages,
                   _templates/, _partials/, _data/, _apps/, CSS, scripts, images
    attachments/   every attachment as ID.ext, and attachments.json (name, alt, type, used_by)
    site/          the site as a signed-out visitor gets it, ready for any static file server:
                   each page rendered at <url>/index.html, static files and attachments at
                   their own paths, sitemap.xml, robots.txt, llms.txt, feeds, 404.html, and
                   _redirects (one "from to status" line per redirect)
    DOWNLOAD.json  what was written, and what was skipped and why

Only static content: what boxes answer (their routes, their data) and pages that need a
sign-in aren't downloaded; DOWNLOAD.json lists the pages skipped.

The host is found as tools/goober.py finds it: GOOBER_CONFIG, or demo/host.json; GOOBER_URL
(like https://example.com) and GOOBER_TOKEN (an operator token, from `goober-host token
create`) override it. Files are listed and read through the operator endpoint. The rendered
site is fetched from https://<domain>, or, when the host is on this machine (a loopback
GOOBER_URL), from the host itself with the domain as the Host header.
"""

import base64
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import goober  # noqa: E402  (tools/goober.py: the operator endpoint's client)

# Asked of every site; kept when the host answers 200.
EXTRAS = ["/sitemap.xml", "/robots.txt", "/llms.txt", "/favicon.ico", "/manifest.webmanifest"]
# Directories static site generators write: served although they start with "_" (007 § 2).
SERVED_UNDERSCORE = {"_astro", "_next", "_nuxt", "_app"}
PAGE_EXTENSIONS = (".md", ".html")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None  # a redirect is an answer to record, not to follow


OPENER = urllib.request.build_opener(NoRedirect)


def tool(name, **args):
    return json.loads(goober.call(name, args))


def safe_join(root, relative):
    """root/relative, refused unless it stays inside root (paths come from the server)."""
    parts = [p for p in relative.split("/") if p not in ("", ".")]
    if not parts or ".." in parts or any("\\" in p or "\0" in p for p in parts):
        return None
    return root.joinpath(*parts)


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def is_loopback(host):
    return host in ("localhost", "::1") or host.startswith("127.")


def site_origin(domain):
    """(origin to connect to, Host header or None) for a site's public pages."""
    base = urllib.parse.urlsplit(goober.url())
    if is_loopback(base.hostname or ""):
        return f"{base.scheme}://{base.netloc}", domain
    return f"https://{domain}", None


def fetch(origin, host, path):
    """(status, headers, body) for a GET as a signed-out visitor; redirects aren't followed."""
    req = urllib.request.Request(origin + urllib.parse.quote(path, safe="/%?=&~+,;:@"),
                                 headers={"user-agent": "goober-download", "accept": "text/html,*/*"})
    if host:
        req.add_header("host", host)
    for attempt in range(6):
        try:
            with OPENER.open(req, timeout=60) as r:
                return r.status, r.headers, r.read()
        except urllib.error.HTTPError as e:
            if e.code == 429 and attempt < 5:  # a rate control: wait as told
                time.sleep(min(60, int(e.headers.get("retry-after", "2") or 2)))
                continue
            return e.code, e.headers, e.read()
        except (urllib.error.URLError, OSError) as e:
            return 0, {}, str(e).encode()
    return 429, {}, b""


def site_file(url_path, content_type):
    """Where a URL's body goes under site/: HTML at a clean URL becomes <url>/index.html."""
    path = url_path.split("?")[0].strip("/")
    last = path.rsplit("/", 1)[-1]
    if content_type.startswith("text/html") and not last.endswith((".html", ".htm")):
        return (path + "/index.html").lstrip("/")
    return path or "index.html"


def download_site(out, domain, tenant):
    root = out / domain
    report = {"domain": domain, "tenant": tenant, "source": 0, "attachments": 0, "site": 0,
              "redirects": 0, "skipped": []}

    def skip(what, why):
        report["skipped"].append({"what": what, "why": why})

    # 1. The stored files, as stored.
    paths = tool("content_list", tenant=tenant)
    for p in paths:
        dest = safe_join(root / "source", p)
        if dest is None:
            skip(f"source/{p}", "not a path this tool will write")
            continue
        f = tool("content_get", tenant=tenant, path=p)
        write(dest, f["text"].encode() if "text" in f else base64.b64decode(f["base64"]))
        report["source"] += 1

    origin, host = site_origin(domain)

    # 2. Attachments: the bytes as served, once, written to attachments/ and to site/.
    attachments = tool("attachment_list", tenant=tenant)
    for a in attachments:
        url = urllib.parse.urlsplit(a["url"]).path
        name = url.rsplit("/", 1)[-1]
        status, _, body = fetch(origin, host, url)
        if status != 200 or safe_join(root, name) is None:
            skip(f"attachment {a['id']} ({a.get('name', '')})",
                 f"{url} answered {status} to a signed-out visitor" if status != 200 else "its name")
            continue
        write(root / "attachments" / name, body)
        write(safe_join(root / "site", url), body)
        report["attachments"] += 1
    if attachments:
        keep = ("id", "url", "name", "alt", "content_type", "size", "visibility", "created", "used_by")
        write(root / "attachments" / "attachments.json",
              json.dumps([{k: a[k] for k in keep if k in a} for a in attachments], indent=1).encode())

    # 3. The site as visitors get it: every page's URL, every served file, and the extras.
    pages = tool("page_list", tenant=tenant)
    page_files = {p["file"] for p in pages}
    urls = []
    for p in pages:
        if p.get("draft"):
            skip(p["url"], "a draft: not served (its file is in source/)")
            continue
        urls.append(p["url"])
        if p.get("list"):
            urls.append(p["url"].rstrip("/") + "/feed.xml")
    for p in paths:
        segments = p.split("/")
        private = any(s.startswith("_") and s not in SERVED_UNDERSCORE for s in segments)
        if p in page_files or private or p.startswith("error-message/"):
            continue
        if p.endswith(PAGE_EXTENSIONS) and p not in page_files:
            continue  # a page the host doesn't list (a draft's file, say)
        urls.append("/" + p)
    optional = set(EXTRAS) | {u for u in urls if u.endswith("/feed.xml")}
    redirects = []
    seen = set()
    for url in urls + EXTRAS:
        if url in seen:
            continue
        seen.add(url)
        status, headers, body = fetch(origin, host, url)
        if status in (301, 302, 303, 307, 308):
            to = headers.get("location", "")
            if to.split("?")[0].endswith("/identity/sign-in"):
                skip(url, "needs a sign-in")
            else:
                redirects.append(f"{url} {to} {status}")
            continue
        if status != 200:
            if url not in optional:
                skip(url, f"answered {status}" + (f": {body.decode(errors='replace')[:200]}" if status == 0 else ""))
            continue
        dest = safe_join(root / "site", site_file(url, headers.get("content-type", "")))
        if dest is None:
            skip(url, "not a path this tool will write")
            continue
        write(dest, body)
        report["site"] += 1
    # The site's own "not found" page, for the static server to answer with.
    status, _, body = fetch(origin, host, "/goober-download-no-such-page")
    if status == 404 and body:
        write(root / "site" / "404.html", body)
        report["site"] += 1
    if redirects:
        write(root / "site" / "_redirects", ("\n".join(redirects) + "\n").encode())
    report["redirects"] = len(redirects)

    write(root / "DOWNLOAD.json", json.dumps(report, indent=1).encode())
    return report


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        print(__doc__)
        return 0 if len(argv) > 1 else 2
    out = pathlib.Path(argv[1])
    wanted = set(argv[2:])
    # One site per tenant: its first named domain (an address only when it has no name).
    sites = {}
    for d in tool("domain_list"):
        if "redirect_to" in d:
            continue
        name = d["domain"]
        if wanted and name not in wanted:
            continue
        current = sites.get(d["tenant"])
        if current is None or (re.fullmatch(r"[0-9.:\[\]]+", current) and not re.fullmatch(r"[0-9.:\[\]]+", name)):
            sites[d["tenant"]] = name
    missing = wanted - set(sites.values())
    if missing:
        sys.exit(f"the host has no site at: {', '.join(sorted(missing))}")
    if not sites:
        sys.exit("the host has no domains")
    skipped = 0
    for tenant, domain in sorted(sites.items(), key=lambda kv: kv[1]):
        if safe_join(out, domain) is None or "/" in domain:
            sys.exit(f"won't write a directory named {domain!r}")
        r = download_site(out, domain, tenant)
        skipped += len(r["skipped"])
        print(f"{domain}: {r['source']} source files, {r['attachments']} attachments, "
              f"{r['site']} files in site/, {r['redirects']} redirects, {len(r['skipped'])} skipped")
        for s in r["skipped"]:
            print(f"   skipped {s['what']}: {s['why']}")
    print(f"wrote {out}/ (each site's DOWNLOAD.json says what was skipped)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
