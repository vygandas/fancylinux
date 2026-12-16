import unittest
from urllib.parse import parse_qs, urlsplit

from live.research import PROVIDERS, candidate, evidence, permalink, search_url


class EvidenceTest(unittest.TestCase):
    def setUp(self):
        self.row = dict(title="Problems with Example", preview="We had problems posting scheduled photos to our account.",
                        url="https://www.reddit.com/r/demo/comments/xyz123/photo_problem/")

    def test_only_public_post_urls(self):
        url = self.row["url"]
        self.assertEqual(permalink(url + "?tracking=123#comments"), url)
        self.assertEqual(permalink("https://duckduckgo.com/l/?uddg=" + url), url)
        self.assertEqual(permalink("https://www.google.com/url?q=" + url), url)
        for link in ("file:///etc/hosts", url.replace("www.", "account@www."),
                     url.replace("reddit.com", "reddit.com.example.org"), url.replace("https:", "http:"),
                     url + "extra/", url.replace("comments", "submit"), "https://[invalid"):
            self.assertFalse(permalink(link), link)

    def test_search_phrase_is_one_query(self):
        for provider in PROVIDERS:
            query = '"example.org" issues'
            url = urlsplit(search_url(provider, query))
            self.assertEqual(url.scheme, "https")
            self.assertEqual(parse_qs(url.query), dict(q=["site:reddit.com " + query]))

    def test_no_answer_without_matching_evidence(self):
        self.assertIsNone(candidate("other issues", [self.row]))
        self.assertIsNone(candidate("example issues", [dict(self.row, title="Example launch", preview="All good.")]))
        self.assertIsNone(candidate("example issues", [dict(self.row, url="https://example.org")]))
        self.assertEqual(candidate('"example.org" issues', [self.row]), self.row)

    def test_preview_and_thread_are_distinct(self):
        preview = evidence(self.row, "", "Brave")
        self.assertIn("preview only", preview)
        self.assertIn(self.row["preview"], preview)
        self.assertIn(self.row["url"], preview)
        answer = evidence(self.row, "My image failed to publish at the scheduled time.", "Brave")
        self.assertIn("Reddit post", answer)
        self.assertNotIn(self.row["preview"], answer)
        self.assertIn("verification", evidence(self.row, "", "Google", blocked=True))
        with self.assertRaises(ValueError):
            evidence(dict(self.row, preview=""), "", "Brave")
