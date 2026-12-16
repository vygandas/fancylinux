import unittest

from live.research_query import reddit_query


class ResearchQueryTest(unittest.TestCase):
    def test_domain_complaint_is_just_the_topic_and_search_term(self):
        for request in (
            "find a complaint about buffer.com on reddit",
            "Find a Reddit complaint about buffer.com",
            "search Reddit for buffer.com issues",
            "Can you please find me a complaint about https://Buffer.com/ on Reddit?",
            "Look up complaints about 'buffer.com' on Reddit, please.",
        ):
            with self.subTest(request=request):
                self.assertEqual(reddit_query(request), '"buffer.com" issues')

    def test_other_topics_and_generic_queries(self):
        for request, phrase in (
            ("Find complaints on reddit about Buffer", "buffer issues"),
            ("Find a Reddit complaint about Example.org", '"example.org" issues'),
            ("Search Reddit for problems with Video Studio", "video studio issues"),
            ("Find Reddit discussions about Linux audio", "linux audio"),
            ("/reddit best local LLMs for Linux", "best local llms for linux"),
            ("/reddit C++ and Rust", "c++ and rust"),
            ("/REDDIT  Linux   patarimai", "linux patarimai"),
        ):
            with self.subTest(request=request):
                self.assertEqual(reddit_query(request), phrase)

    def test_requires_an_affirmative_search_request(self):
        for request in (
            "", "Hello Reddit", "What is Reddit?", "Find complaints about a product.",
            "Explain how to search Reddit for products.", "Don't search Reddit for Linux",
            "Find complaints about Buffer without Reddit", "Find complaints but not on reddit",
            "Find reddit complaints about Buffer and send them to me", "/reddit", "/redditfoo",
            "search reddit", "find subreddits for cats", "search Reddit for that",
        ):
            with self.subTest(request=request):
                self.assertEqual(reddit_query(request), "")

    def test_rejects_private_context_and_operators(self):
        for request in (
            "Find a Reddit complaint about my account", "Search Reddit for the attached note",
            "Search Reddit for alex@example.org", "Search Reddit for user @example",
            "Find Reddit complaints about server.local", "Find Reddit complaints about 127.0.0.1",
            "/reddit https://example.org/users/me", "/reddit https://example.org/?q=secret",
            "/reddit linux\nconfidential content", "/reddit linux site:example.org",
            "/reddit login 12345678", "/reddit " + "x" * 150,
        ):
            with self.subTest(request=request):
                self.assertEqual(reddit_query(request), "")
