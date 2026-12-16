"""Conservative automatic routing for local chat. Explicit @handles run first."""

import re

if __package__:
    from .profiles import defaults
else:
    from profiles import defaults


_DEFAULT_DESCRIPTIONS = {p["id"]: p["description"] for p in defaults()}

# A tool result replaces the entire reply. Match only a complete request for
# a reading, so "what time is my meeting?" can still use the conversation.
_CLOCK = re.compile(
    r"(?:what (?:time|date|day(?: of the week)?) (?:is it|it is|is today)"
    r"|(?:current |local )?(?:time|date)(?: and (?:time|date))?|today's date)"
    r"(?: right now| now| today| here)?"
)
_DISK = re.compile(
    r"(?:how much (?:free |available |remaining )?(?:disk space|drive space|storage(?: space)?|space)"
    r"(?: is (?:free|available|left|remaining)| do (?:i|we) have(?: left| free| available)?)?"
    r"|(?:free|available|remaining) (?:disk space|storage)"
    r"|(?:disk|drive|storage) usage|disk space)"
    r"(?: on (?:my|this|the) (?:disk|(?:hard )?drive|computer|device))?"
)
_EDIT = re.compile(
    r"(?:rewrite|reword|rephrase|proofread|shorten|"
    r"(?:edit|polish) (?:this|the following|my (?:text|paragraph|email|draft))|"
    r"(?:fix|correct|check) (?:the |my )?(?:grammar|spelling))\b"
)


def _request(task):
    line = " ".join(task.casefold().replace("’", "'").split()).strip(" ?!.,")
    line = re.sub(r"^(?:(?:can|could|would) you )?(?:please )?", "", line)
    return line.removesuffix(" please").rstrip(",")


def _reading(request):
    line = re.sub(r"^(?:tell me |show me |check |give me )", "", request)
    # Distinguish "what is time?" from "what is the time?"
    line = re.sub(r"^(?:what is|what's) (?=my |the |current |local |today's )", "", line)
    return re.sub(r"^(?:my |the )", "", line)


def _keywords(text):
    ignored = {"this", "that", "please", "your", "what", "from", "with", "have",
               "when", "user", "about", "help", "agent", "will", "would", "could"}
    return {word.removesuffix("s") for word in re.findall(r"\w{4,}", text.casefold())
            if word not in ignored}


def _matches(agent, request, task, attached, has_history):
    # "When to use" is editable even on a built-in profile. Apply its special
    # rule only while the profile still uses the original description.
    key = agent["id"]
    description = agent["description"]
    if description == _DEFAULT_DESCRIPTIONS.get(key):
        if key == "notes":
            return attached
        if key == "editor":
            # A specialist receives only this task. Keep "rewrite that" in
            # the parent chat unless the request includes fresh source text.
            if has_history and not attached and not re.search(r'[:\n"“]\s*\S', task):
                return False
            return bool(_EDIT.match(request))

    name = re.escape(agent["name"].strip().casefold())
    if re.match(rf"^(?:ask |use |delegate to ){name}\b|^{name}[:,]", request):
        return True
    terms = _keywords(description)
    overlap = _keywords(request) & terms
    return len(overlap) >= 2 or (len(terms) == 1 and terms == overlap)


def choose(profile, roster, task, attached, allowed, generate, prompt, has_history=False):
    """Return one allowed tool or child, or None to answer in this chat."""
    request = _request(task)
    if not attached:
        reading = _reading(request)
        if "disk" in allowed and _DISK.fullmatch(reading):
            return "tool", "disk"
        if "clock" in allowed and _CLOCK.fullmatch(reading):
            return "tool", "clock"

    options = {}
    for index, key in enumerate(profile["children"]):
        agent = roster[key]
        if attached and ("note" not in allowed or "note" not in agent["tools"]):
            continue
        if _matches(agent, request, task, attached, has_history):
            label = agent["name"] + " · " + agent["description"]
            options[f"agent{index}"] = (label, ("task", key))
    if not options:
        return None
    if len(options) == 1:
        return next(iter(options.values()))[1]

    options["chat"] = ("answer directly", None)
    menu = "\n".join(f"{key} = {label}" for key, (label, _) in options.items())
    system = ("You route messages for " + profile["name"] + ". Your role: " + profile["prompt"] +
              "\nSelect one label. Choose chat unless the request matches a specialist.\n" + menu)
    query = ("A note is attached. " if attached else "") + task
    decision = generate(prompt(system, query), list(options))
    if decision not in options:
        raise RuntimeError("The model could not choose a route. Try @ followed by an agent ID.")
    return options[decision][1]
