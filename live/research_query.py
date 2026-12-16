"""Extract a short Reddit search for review. No access to history or attachments."""

import re


_REQUEST = re.compile(
    r"(?:please )?(?:(?:can|could|would) you (?:please )?)?"
    r"(?:find|search|look up|look for|research)(?: me)? (.+)"
)
_REDDIT = re.compile(r"(?<!\S)(?:(?:on|in|from|via) )?reddit(?:\.com)?(?!\S)")
_ISSUES = r"(?:complaints?|issues?|problems?|negative reviews?|criticisms?|pain points?)"
_PRIVATE_OR_UNCLEAR = re.compile(
    r"\b(?:never|not|no|don'?t|without|avoid|skip|instead|then|"
    r"my|our|mine|private|secret|password|token|attached|attachment|previous|above|"
    r"this|that|it|them|these|those|localhost)\b|\.(?:internal|local|lan)\b|\d{6,}"
)


def reddit_query(request: str) -> str:
    """Return a candidate public phrase, or an empty string to keep chatting."""
    if len(request) > 240 or not request.isprintable():
        return ""
    line = " ".join(request.casefold().replace("’", "'").split()).rstrip("?!.,")
    if _PRIVATE_OR_UNCLEAR.search(line):
        return ""
    if line.startswith("/reddit "):
        topic = line.removeprefix("/reddit ")
    else:
        action = _REQUEST.fullmatch(line.removesuffix(" please").rstrip(","))
        if not action or " and " in line:
            return ""
        topic, count = _REDDIT.subn("", action[1])
        if count != 1:
            return ""
        topic = " ".join(topic.split())
        topic = re.sub(r"^(?:for )?(?:(?:a|an|some|one|any|the) )?", "", topic)
        topic = re.sub(r"^(?:posts?|threads?|discussions?) (?:on|about|for) ", "", topic)

    issue = re.fullmatch(rf"{_ISSUES} (?:about|with|for|against|on|regarding) (.+)", topic)
    issue = issue or re.fullmatch(rf"(.+) {_ISSUES}", topic)
    topic = (issue[1] if issue else topic).strip("\"'“”")

    # Accept a bare public domain or a few plain words. Avoid URL paths,
    # account handles, email addresses, operators and pasted credentials.
    if not topic or len(topic) > 64 or "_" in topic:
        return ""
    domain = re.fullmatch(r"(?:https?://)?((?:[a-z0-9][a-z0-9-]{0,23}\.)+[a-z]{2,})/?", topic)
    if domain:
        topic = f'"{domain[1]}"'
    elif not re.fullmatch(r"\w[\w+-]{0,23}(?: \w[\w+-]{0,23}){0,6}", topic):
        return ""
    return topic + (" issues" if issue else "")
