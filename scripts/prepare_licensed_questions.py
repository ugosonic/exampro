"""Light editorial changes, answer validation, and a reviewable import payload."""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import re

from collect_licensed_questions import clean, fingerprint


def rewrite(body, choices):
    """Change question phrasing without changing names, facts, or answer labels."""
    text = clean(body)
    labels = {clean(c['label']).casefold() for c in choices}
    if labels <= {'true', 'false'}:
        statement = re.sub(r'^(?:is the following statement true or false\??\s*|true or false[:?]?\s*)', '', text, flags=re.I)
        statement = statement.rstrip(' :')
        return 'Is this statement true or false? ' + statement
    replacements = [
        (r'\bof the following\b', 'of these'),
        (r'\bWhich one of these\b', 'Which of these'),
        (r'^In what year\b', 'In which year'),
        (r'^In which year\b', 'What year'),
        (r'^On what date\b', 'On which date'),
        (r'^On which date\b', 'What date'),
        (r'^How many\b', 'What number of'),
        (r'^How much\b', 'What amount of'),
        (r'^How often\b', 'At what intervals'),
        (r'^How old\b', 'What age'),
        (r'^How (can|did|does|do|is|are|was|were)\b', r'In what way \1'),
        (r'^Who invented\b', 'Who is credited with inventing'),
        (r'^Who discovered\b', 'Who is credited with discovering'),
        (r'^Who wrote\b', 'Who is the author of'),
        (r'^Who built\b', 'Who was responsible for building'),
        (r'^Who became\b', 'Which person became'),
        (r'^Who were\b', 'Which people were'),
        (r'^What is the name of (.+?)\?$', r'What is \1 called?'),
        (r'^Where is (.+?) located\?$', r'Where can \1 be found?'),
        (r'^Where (is|are|was|were|can|do|did|does)\b', r'In which location \1'),
    ]
    for pattern, replacement in replacements:
        changed, count = re.subn(pattern, replacement, text, count=1, flags=re.I)
        if count and changed != text:
            return changed
    # Match the time unit to the actual answer labels, retaining all dates.
    if text.startswith('When '):
        answers = [c['label'] for c in choices if c.get('is_correct')]
        if answers and all(re.fullmatch(r'(?:In |in |AD )?\d{3,4}(?: BC| AD)?', x) for x in answers):
            return re.sub(r'^When\b', 'In which year', text)
        if answers and all(re.search(r'\d{4}s', x) for x in answers):
            return re.sub(r'^When\b', 'In which decade', text)
        if answers and all(re.search(r'years ago', x, re.I) for x in answers):
            return re.sub(r'^When\b', 'How long ago', text)
        if answers and any(re.search(r'January|February|March|April|May|June|July|August|September|October|November|December', x) for x in answers):
            return re.sub(r'^When\b', 'On what date', text)
    # Safe changes for question openings that describe a person or a definition.
    if text.startswith('Who was '):
        return 'Which person was ' + text[len('Who was '):]
    if re.match(r'^What is (?:not|known|used|required|celebrated|meant)\b', text, flags=re.I):
        return re.sub(r'^What is\b', 'Which option is', text)
    if text.startswith('What is '):
        return 'Which answer identifies ' + text[len('What is '):]
    if text.startswith('Who is responsible for '):
        return 'Who has responsibility for ' + text[len('Who is responsible for '):]
    if text.startswith('Who is the '):
        return 'Who serves as the ' + text[len('Who is the '):]
    for verb, phrase in [('designed', 'was responsible for designing'), ('appoints', 'is responsible for appointing'), ('mapped', 'was responsible for mapping'), ('died', 'lost their life'), ('founded', 'established'), ('came', 'arrived'), ('chairs', 'presides over')]:
        if text.startswith('Who ' + verb + ' '):
            return 'Who ' + phrase + ' ' + text[len('Who ' + verb + ' '):]
    if text.startswith('Who where '):
        return 'Who were ' + text[len('Who where '):]
    if text.startswith('Who '):
        return 'Who exactly ' + text[len('Who '):]
    if text.startswith('When '):
        return 'At what point ' + text[len('When '):]
    if text.startswith('Why '):
        return 'For what reason ' + text[len('Why '):]
    if text.startswith('What other name is given to '):
        return 'What other name is used for ' + text[len('What other name is given to '):]
    if re.match(r'^What are (.+) called\?$', text):
        return re.sub(r'^What are (.+) called\?$', r'What name is given to \1?', text)
    if text.startswith('What '):
        return 'Which ' + text[len('What '):]
    if text.startswith('Which of these '):
        return 'Of these options, which ' + text[len('Which of these '):]
    if text.startswith('Which '):
        return 'What ' + text[len('Which '):]
    for pattern, replacement in [
        (r'^By law,', 'Under the law,'),
        (r'^During ', 'In the course of '),
        (r'^Under which ', 'Under what '),
        (r'^Against which ', 'Against what '),
        (r'^In (\d{4}),', r'During \1,'),
        (r'^In (England|Scotland|Wales|Northern Ireland)', r'Within \1'),
        (r'^Can (.+?) be (.+)\?$', r'Is it possible for \1 to be \2?'),
    ]:
        changed, count = re.subn(pattern, replacement, text, count=1)
        if count:
            return changed
    # Keep unusual questions intact for explicit editorial review.
    return text


def prepare(directory):
    source = json.loads((directory / 'source-questions.json').read_text(encoding='utf-8'))
    assert not source['failures']
    assert len(source['quizzes']) == len(source['discovered_urls'])
    unique = {}
    overrides_path = directory / 'editorial-overrides.json'
    overrides = json.loads(overrides_path.read_text(encoding='utf-8')) if overrides_path.exists() else {}
    inconsistent = defaultdict(set)
    images = []
    reviews = []
    for quiz in source['quizzes']:
        for q in quiz['questions']:
            assert q['fingerprint'] == fingerprint(q['body'], q['choices'])
            assert q['multiple'] == (sum(c['is_correct'] for c in q['choices']) > 1)
            key = (clean(q['body']).casefold(), tuple(sorted(clean(c['label']).casefold() for c in q['choices'])))
            inconsistent[key].add(tuple(sorted(clean(c['label']).casefold() for c in q['choices'] if c['is_correct'])))
            if q['images']:
                images.append({'url': quiz['source_url'], **q})
            if q['fingerprint'] not in unique:
                override = overrides.get(q['fingerprint'])
                revised = override.get('body', rewrite(q['body'], q['choices'])) if isinstance(override, dict) else override or rewrite(q['body'], q['choices'])
                item = {**q, 'original_body': q['body'], 'body': revised}
                if isinstance(override, dict):
                    item.update({k: v for k, v in override.items() if k not in ['correct_answers', 'replace_labels']})
                    if 'correct_answers' in override or 'replace_labels' in override:
                        item['source_choices'] = [dict(c) for c in q['choices']]
                        item['choices'] = [dict(c) for c in q['choices']]
                        for c in item['choices']:
                            c['label'] = override.get('replace_labels', {}).get(c['label'], c['label'])
                            if 'correct_answers' in override:
                                c['is_correct'] = c['label'] in override['correct_answers']
                        assert any(c['is_correct'] for c in item['choices']), q['fingerprint']
                        assert len({c['label'].casefold() for c in item['choices']}) == len(item['choices'])
                        item['multiple'] = sum(c['is_correct'] for c in item['choices']) > 1
                if not item['explanation']:
                    item['explanation'] = 'Correct answer: ' + '; '.join(c['label'] for c in item['choices'] if c['is_correct']) + '.'
                    item['source_notes'] = item.get('source_notes', []) + ['Source had no explanation; supplied an answer-only explanation.']
                unique[q['fingerprint']] = item
                if revised == q['body']:
                    reviews.append({'fingerprint': q['fingerprint'], 'url': quiz['source_url'], **q})
            original_body = q['body']
            original_choices = [dict(c) for c in q['choices']]
            q.update({k: v for k, v in unique[q['fingerprint']].items() if k != 'source_id'})
            q['original_body'] = original_body
            if 'source_choices' in q:
                q['source_choices'] = original_choices
    conflicts = [{'body': key[0], 'answers': list(values)} for key, values in inconsistent.items() if len(values) > 1]
    review = {'unchanged_questions': reviews, 'images': images, 'answer_conflicts': conflicts}
    (directory / 'review-questions.json').write_text(json.dumps(review, ensure_ascii=False, indent=2), encoding='utf-8')
    source['rewrite_method'] = 'Light question phrasing changes, plus explicitly recorded corrections to outdated or erroneous source facts. Original answer choices are retained alongside any corrections.'
    (directory / 'prepared-questions.json').write_text(json.dumps(source, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({'quizzes': len(source['quizzes']), 'groups': dict(Counter(q['group'] for q in source['quizzes'])),
                      'unique_questions': len(unique), 'rephrased': sum(q['body'] != q['original_body'] for q in unique.values()),
                      'editorial_review': len(reviews), 'image_questions': len(images), 'conflicts': conflicts}, ensure_ascii=True), flush=True)
    if images or conflicts:
        raise SystemExit('Review image-dependent questions or conflicting answer keys before import.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('directory', type=Path)
    prepare(parser.parse_args().directory)
