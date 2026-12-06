"""Collect the owner's authorised LifeInTheUKTestWeb questions with answer keys.

Requires beautifulsoup4. Only linked public quiz pages are fetched; HTML (which
also contains unrelated comments) is cached locally and excluded from Git.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import threading
import time
import unicodedata
from urllib.parse import urljoin, urlparse
from urllib.request import Request, urlopen
from urllib.robotparser import RobotFileParser

from bs4 import BeautifulSoup

ORIGIN = "https://lifeintheuktestweb.co.uk"
USER_AGENT = "CitizenTest-LicensedContentImport/1.0"
QUIZ_PATH = re.compile(
    r"^/(?:test-\d+(?:-\d+)?|(?:audio-)?british-(?:citizenship|naturalization)-test(?:-practice-questions)?-\d+|life-in-the-uk-exam-\d+|exam-\d+)/?$"
)
_lock = threading.Lock()
_next_request = 0.0


def clean(text):
    text = unicodedata.normalize("NFKC", text).replace("\ufffd", " ")
    text = text.replace("\u200b", "").replace("\ufeff", "")
    return re.sub(r"\s+", " ", text).strip()


def fingerprint(body, choices):
    def norm(value):
        return re.sub(r"[^\w]+", " ", clean(value).casefold()).strip()
    payload = [norm(body), sorted((norm(c["label"]), c["is_correct"]) for c in choices)]
    return hashlib.sha256(json.dumps(payload, ensure_ascii=False).encode()).hexdigest()


def fetch(url):
    global _next_request
    with _lock:
        wait = max(0, _next_request - time.monotonic())
        if wait:
            time.sleep(wait)
        _next_request = time.monotonic() + 0.6
    for attempt in range(3):
        try:
            with urlopen(Request(url, headers={"User-Agent": USER_AGENT}), timeout=40) as response:
                return response.read().decode("utf-8"), response.url
        except Exception:
            if attempt == 2:
                raise
            time.sleep(2 * (attempt + 1))


def classify(path):
    parts = re.fullmatch(r"/test-(\d+)(?:-(\d+))?/", path)
    if parts and parts[2]:
        chapter = int(parts[1])
        return "chapter", "Chapters 1-2" if chapter == 1 else f"Chapter {chapter}", int(parts[2])
    if parts:
        return "practice", "General Test", int(parts[1])
    return "exam", "Mock Exams", int(re.search(r"(\d+)/$", path)[1])


def parse_quiz(html, url):
    soup = BeautifulSoup(html, "html.parser")
    marker = re.search(r"(?:const|let|var)\s+solution\s*=\s*", html)
    if not marker:
        raise ValueError(f"No public answer key: {url}")
    solution, _ = json.JSONDecoder().raw_decode(html[marker.end():])
    expected = int(re.search(r"(?:const|let|var)\s+question_quantity\s*=\s*(\d+)", html)[1])
    blocks = soup.select(".container_question[data-id_question]")
    assert len(blocks) == expected == len(solution), (url, expected, len(blocks), len(solution))
    questions = []
    for block in blocks:
        source_id = block["data-id_question"]
        question = block.select_one(".question")
        explanation = block.select_one(".container_explication")
        body = clean(question.get_text(" ", strip=True))
        answer_ids = set(str(solution[source_id]).split(","))
        choices = []
        used_ids = set()
        for label in block.select(".container_answer label"):
            field = label.find("input")
            answer_id = field["data-id_answer"]
            used_ids.add(answer_id)
            choices.append({"label": clean(label.get_text(" ", strip=True)), "is_correct": answer_id in answer_ids})
        assert body and len(choices) >= 2 and all(x["label"] for x in choices), (url, source_id, "empty text")
        assert answer_ids and answer_ids <= used_ids, (url, source_id, "missing answer")
        source_notes = []
        if len({x["label"].casefold() for x in choices}) != len(choices):
            distinct = {}
            for choice in choices:
                key = choice['label'].casefold()
                if key in distinct:
                    distinct[key]['is_correct'] |= choice['is_correct']
                    source_notes.append('Removed a repeated identical answer option: ' + choice['label'])
                else:
                    distinct[key] = dict(choice)
            choices = list(distinct.values())
        images = [{"src": x.get("src"), "alt": x.get("alt", "")} for x in block.find_all("img")]
        q = {
            "source_id": source_id,
            "body": body,
            "explanation": clean(explanation.get_text(" ", strip=True)) if explanation else "",
            "choices": choices,
            "multiple": sum(c['is_correct'] for c in choices) > 1,
            "images": images,
            "source_notes": source_notes,
        }
        q["fingerprint"] = fingerprint(body, choices)
        questions.append(q)
    kind, group, number = classify(urlparse(url).path)
    title = clean(soup.find("h1").get_text(" ", strip=True))
    timer = re.search(r"(?:const|let|var)\s+time\s*=\s*(\d+)", html)
    return {"source_url": url, "title": title, "kind": kind, "group": group, "number": number,
            "time_limit_minutes": int(timer[1]) if timer else 45, "questions": questions}


def collect(destination):
    destination.mkdir(parents=True, exist_ok=True)
    raw = destination / "raw"
    raw.mkdir(exist_ok=True)
    robots = RobotFileParser(ORIGIN + "/robots.txt")
    robots.read()
    seed, _ = fetch(ORIGIN + "/test-1/")
    links = {ORIGIN + "/test-1/"}
    soup = BeautifulSoup(seed, "html.parser")
    for a in soup.find_all("a", href=True):
        parsed = urlparse(urljoin(ORIGIN, a["href"]))
        if parsed.hostname == urlparse(ORIGIN).hostname and QUIZ_PATH.fullmatch(parsed.path):
            links.add(ORIGIN + parsed.path.rstrip("/") + "/")
    (raw / "test-1.html").write_text(seed, encoding="utf-8")

    def one(url):
        assert robots.can_fetch(USER_AGENT, url), f"Source disallows fetching {url}"
        path = raw / (urlparse(url).path.strip("/") + ".html")
        if path.exists():
            html = path.read_text(encoding="utf-8")
        else:
            html, canonical = fetch(url)
            assert urlparse(canonical).hostname == urlparse(ORIGIN).hostname
            path.write_text(html, encoding="utf-8")
        return parse_quiz(html, url)

    quizzes, failures = [], []
    print(f"Discovered {len(links)} public quizzes", flush=True)
    with ThreadPoolExecutor(max_workers=3) as executor:
        futures = {executor.submit(one, url): url for url in sorted(links)}
        for future in as_completed(futures):
            url = futures[future]
            try:
                quizzes.append(future.result())
            except Exception as error:
                failures.append({"url": url, "error": str(error)})
            if (len(quizzes) + len(failures)) % 10 == 0:
                print(f"Processed {len(quizzes)} quizzes; {len(failures)} errors", flush=True)
    quizzes.sort(key=lambda x: (x["kind"], x["group"], x["number"]))
    result = {"source": ORIGIN, "collected_at": datetime.now(timezone.utc).isoformat(),
              "permission": "Owner confirmed permission to reuse and adapt on 6 December 2026.",
              "discovered_urls": sorted(links), "quizzes": quizzes, "failures": failures}
    (destination / "source-questions.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    total = sum(len(q["questions"]) for q in quizzes)
    unique = len({q["fingerprint"] for quiz in quizzes for q in quiz["questions"]})
    images = sum(bool(q["images"]) for quiz in quizzes for q in quiz["questions"])
    print(json.dumps({"quizzes": len(quizzes), "question_occurrences": total,
                      "unique_questions": unique, "questions_with_images": images, "failures": failures}, ensure_ascii=True), flush=True)
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    collect(args.destination)
