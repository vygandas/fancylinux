"""Evidence from one public Reddit thread. Never execute page or model instructions."""

import json
import re
import subprocess
from pathlib import Path
from urllib.parse import parse_qs, urlencode, urlsplit

PROVIDERS = {"Google": "https://www.google.com/search",
             "Brave": "https://search.brave.com/search",
             "DuckDuckGo": "https://html.duckduckgo.com/html/"}


def search_url(provider, query):
    return PROVIDERS[provider] + "?" + urlencode({"q": "site:reddit.com " + query})


def permalink(link):
    """Keep only public post URLs. Discard tracking and fragment data."""
    try:
        url = urlsplit(link)
        if url.netloc == "www.google.com" and url.path == "/url":
            query = parse_qs(url.query)
            url = urlsplit(query.get("url", query.get("q", [""]))[0])
        if url.netloc in ("duckduckgo.com", "html.duckduckgo.com") and url.path == "/l/":
            url = urlsplit(parse_qs(url.query).get("uddg", [""])[0])
    except ValueError:
        return ""
    if (url.scheme != "https" or url.netloc not in ("www.reddit.com", "reddit.com")
            or not re.fullmatch(r"/r/[\w-]+/comments/[a-z0-9]+(?:/[\w-]+)?/?", url.path, re.ASCII)):
        return ""
    return "https://www.reddit.com" + url.path.rstrip("/") + "/"


def plain(value):
    return " ".join("".join(c for c in value if c.isprintable() or c.isspace()).split())


_PROBLEM = re.compile(r"\b(?:issues?|problems?|broken|bugs?|fail(?:ed|s|ing|ure)?|errors?|"
                      r"frustrat\w+|complain\w*|disconnected|lost|unable|missing|terrible|"
                      r"doesn't|can't|stopped|keeps?|won't|not working)\b", re.I)


def candidate(query, rows):
    """Require the subject and, for complaints, actual signs of a problem."""
    subject = query.removesuffix(" issues").strip('"')
    topic = subject.split(".")[0] if "." in subject else subject
    terms = [w for w in topic.split() if len(w) > 2] or [topic]
    found = []
    for row in rows[:20]:
        link = permalink(row["url"])
        title = plain(row["title"])[:190]
        preview = plain(row["preview"])[:650]
        if not link or not title:
            continue
        def matches(text):
            return sum(bool(re.search(r"(?<!\w)" + re.escape(w) + r"(?!\w)", text.casefold()))
                       for w in terms)
        combined = title + " " + preview
        if not matches(combined) or (len(terms) > 2 and matches(combined) < 2):
            continue
        if query.endswith(" issues") and not _PROBLEM.search(combined):
            continue
        score = (4 * matches(title) + matches(preview) + 3 * bool(_PROBLEM.search(title))
                 + 3 * (subject in combined.casefold()) + (len(preview) > 60))
        found.append((score, dict(url=link, title=title, preview=preview)))
    return max(found, key=lambda x: x[0])[1] if found else None


def evidence(item, body, provider, blocked=False):
    """Quote a compact, relevant passage instead of asking the model to invent a review."""
    source = "Reddit post" if body else f"{provider} search preview only"
    text = plain(body or item["preview"])
    sentences = re.split(r"(?<=[.!?])\s+", text)
    passage = next((s for s in sentences if _PROBLEM.search(s) and len(s) > 30), text)
    words = passage.split()
    excerpt = " ".join(words[:36]) + ("…" if len(words) > 36 else "")
    if not body and not excerpt:
        raise ValueError("I found a Reddit link but couldn't verify any text. " + item["url"])
    note = "" if body else ("\nReddit asked for verification." if blocked else "\nI couldn't read the full thread.")
    return f'{item["title"]}\n\n“{excerpt}”\n\n{source}{note}\n{item["url"]}'


def browse(query, report):
    # This process is the only one with a web UI. The SDK runs with -S and
    # a private interpreter, while the browser uses Kubuntu's Qt installation.
    path = Path(__file__).with_name("research_browser.py")
    with subprocess.Popen(["/usr/bin/python3", "-I", "-B", str(path)], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) as child:
        child.stdin.write(json.dumps(query) + "\n")
        child.stdin.close()
        result = {}
        for line in child.stdout:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if "status" in event:
                report(event["status"])
            else:
                result = event
        if child.wait() or not result:
            raise RuntimeError("The research browser couldn't start. Check Qt WebEngine.")
    if "error" in result:
        raise ValueError(result["error"])
    return evidence(result["item"], result["body"], result["provider"], result.get("blocked", False))
