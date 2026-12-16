import unittest
from unittest.mock import Mock

from live.profiles import defaults
from live.routing import choose


class RoutingTest(unittest.TestCase):
    def setUp(self):
        self.fancy, self.notes, self.editor = defaults()
        self.roster = {p["id"]: p for p in (self.fancy, self.notes, self.editor)}
        self.generate = Mock(side_effect=AssertionError("Unexpected routing inference"))

    def route(self, task, *, attached=False, history=False, allowed=None):
        if allowed is None:
            allowed = self.fancy["tools"]
        return choose(self.fancy, self.roster, task, attached, allowed, self.generate,
                      lambda system, query: (system, query), has_history=history)

    def test_normal_questions_stay_in_chat(self):
        for task in (
            "Hello! What tasks can you help me with?", "How do you make decisions?",
            "What were those deadlines again?", "How do I take notes?",
            "Which Linux text editor should I use?", "What is grammar?",
            "Can you explain tone and clarity?", "How do I rewrite a Git commit?",
            "What time does the movie start?", "What’s the time in Japan?",
            "What is time?", "What is the time complexity of sorting?",
            "What day is Christmas?", "Show the current time in Python.",
            "What is disk space?", "How can I free disk space?",
            "How much disk space do I need for OBS?", "Check disk space and explain GiB.",
        ):
            with self.subTest(task=task):
                self.assertIsNone(self.route(task))

    def test_local_readings_require_the_tool_and_a_complete_request(self):
        for tool, tasks in (
            ("disk", ("How much disk space is free?", "How much free disk space is available?",
                      "Check disk space", "How much storage do I have left?",
                      "How much space is left on my drive?")),
            ("clock", ("What's the time?", "What time is it?", "What day of the week is it?",
                       "What’s today's date?", "Could you tell me the local time, please?")),
        ):
            for task in tasks:
                with self.subTest(task=task):
                    self.assertEqual(self.route(task), ("tool", tool))
                    self.assertIsNone(self.route(task, allowed=[]))

    def test_notes_only_with_an_attachment_and_permission(self):
        self.assertIsNone(self.route("Find the decisions and tasks in my notes."))
        self.assertEqual(self.route("Who owns captions?", attached=True), ("task", "notes"))
        self.assertEqual(self.route("What time is it?", attached=True), ("task", "notes"))
        self.assertIsNone(self.route("Find decisions.", attached=True, allowed=[]))
        self.notes["tools"] = []
        self.assertIsNone(self.route("Find decisions.", attached=True))

    def test_rewrites_keep_parent_context_unless_new_text_is_supplied(self):
        self.assertEqual(self.route("Rewrite this paragraph."), ("task", "editor"))
        for task in ("Rewrite that.", "Can you rewrite this paragraph?", "Fix the grammar."):
            with self.subTest(task=task):
                self.assertIsNone(self.route(task, history=True))
        task = "Please rewrite this as a short headline: We finished filming the trailer today."
        self.assertEqual(self.route(task, history=True), ("task", "editor"))
        self.fancy["children"].remove("editor")
        self.assertIsNone(self.route(task))

    def test_custom_description_replaces_default_route(self):
        self.notes.update(name="Producer", description="Prepare a recording checklist or production plan.")
        self.assertIsNone(self.route("Who owns captions?", attached=True))
        self.assertIsNone(self.route("What is your plan?"))
        self.assertEqual(self.route("Prepare a recording checklist for a podcast."), ("task", "notes"))
        self.assertEqual(self.route("Ask Producer to help."), ("task", "notes"))

    def test_conflicting_matches_only_offer_allowed_children_and_chat(self):
        self.notes["description"] = self.editor["description"] = "Review meeting transcripts."
        self.generate.side_effect = None
        self.generate.return_value = "chat"
        task = "Review this meeting transcript."
        self.assertIsNone(self.route(task))
        self.assertEqual(self.generate.call_args.args[1], ["agent0", "agent1", "chat"])
        self.generate.return_value = "agent1"
        self.assertEqual(self.route(task), ("task", "editor"))
        self.generate.return_value = "execute"
        with self.assertRaises(RuntimeError):
            self.route(task)
