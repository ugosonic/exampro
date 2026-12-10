"""Read existing UK content only, validate and deduplicate before encryption.

Raw source files stay under tool/ and are never declared as Flutter assets.
No remote writes. Live snapshot is obtained separately with a read-only GET.
"""
import collections
import csv
import hashlib
import json
import pathlib
import re
import unicodedata
from difflib import SequenceMatcher

ROOT = pathlib.Path(__file__).resolve().parents[1]
HOME = pathlib.Path.home()
SOURCE = HOME / 'Documents/app/exampro/content-imports/lifeintheuktestweb-2026-12-06'
OUT = ROOT / 'tool/content_sources'
OUT.mkdir(parents=True, exist_ok=True)

def clean(value):
    text = unicodedata.normalize('NFKC', str(value or '')).replace('\ufffd', '-')
    return re.sub(r'\s+', ' ', text).strip()

def norm(value):
    return re.sub(r'[^\w]+', ' ', clean(value).casefold()).strip()

def polarity(value):
    return bool(set(norm(value).split()) & {'not', 'except', 'never', 'incorrect', 'false'})

snapshot = json.loads((OUT / 'live-snapshot.json').read_text(encoding='utf-8'))
uk_ids = {c['id'] for c in snapshot['categories'] if 'uk' in norm(c['name']).split()}
assert uk_ids == {2}, 'Explicitly review the UK category before importing.'
exams = [e for e in snapshot['exams'] if e['category_id'] in uk_ids and e['published']]
exam_ids = {e['id'] for e in exams}
linked = {x['question_id'] for x in snapshot['exam_questions'] if x['exam_id'] in exam_ids}
subnames = {s['id']: clean(s['name']).replace('Chapters 1-2', 'Chapters 1–2') for s in snapshot['subcategories']}
choices = collections.defaultdict(list)
for c in snapshot['choices']:
    choices[c['question_id']].append(c)
for cs in choices.values():
    cs.sort(key=lambda x: (x.get('order', 0), x['id']))
topic_by_q = {}
for e in exams:
    for x in snapshot['exam_questions']:
        if x['exam_id'] == e['id']:
            topic_by_q.setdefault(x['question_id'], subnames.get(e.get('subcategory_id'), 'UK practice'))

questions, exact, by_options, aliases = [], {}, collections.defaultdict(list), {}
report = {'sources': [], 'duplicates_removed': 0, 'invalid': [], 'answer_conflicts': [], 'excluded_non_uk_exams': len(snapshot['exams']) - len(exams)}
used_ids = set()

def add(body, options, answers, explanation, topic, source, qid=None, option_ids=None):
    body, options = clean(body), [clean(x) for x in options]
    answers = sorted(set(int(x) for x in answers))
    # Legacy exports contain blank trailing options and repeated option labels.
    # Collapse identical choices only when their correctness agrees.
    unique, remap, correct_status, ids = [], {}, {}, []
    ambiguous = False
    for i, label in enumerate(options):
        if not label:
            continue
        token = norm(label)
        if token in correct_status and correct_status[token] != (i in answers):
            ambiguous = True
        if token not in correct_status:
            correct_status[token] = i in answers
            unique.append(label)
            ids.append(option_ids[i] if option_ids and i < len(option_ids) else 0)
        remap[i] = next(j for j,v in enumerate(unique) if norm(v) == token)
    answers = sorted({remap[i] for i in answers if i in remap})
    options, option_ids = unique, ids if option_ids else []
    if ambiguous:
        report['invalid'].append({'source': source, 'question': body, 'reason': 'Identical choices have conflicting correctness'})
        return None
    if not body or len(options) < 2 or len(set(map(norm, options))) != len(options) or not answers or any(x < 0 or x >= len(options) for x in answers):
        report['invalid'].append({'source': source, 'question': body})
        return None
    correct = tuple(sorted(norm(options[i]) for i in answers))
    stem = norm(body)
    key = (stem, correct)
    signature = (tuple(sorted(map(norm, options))), correct, polarity(body))
    duplicate = exact.get(key)
    if duplicate is None:
        for old in by_options[signature]:
            if SequenceMatcher(None, norm(old['text']), stem).ratio() >= .96:
                duplicate = old
                break
    if duplicate is not None:
        report['duplicates_removed'] += 1
        if qid is not None:
            aliases[qid] = duplicate['id']
        return duplicate['id']
    conflict = [q for (oldstem, oldanswers), q in exact.items() if oldstem == stem and oldanswers != correct]
    if conflict:
        report['answer_conflicts'].append({'question': body, 'source': source})
        if qid is not None:
            aliases[qid] = conflict[0]['id']
        return None
    if qid is None:
        qid = 100000000 + int(hashlib.sha256(repr(key).encode()).hexdigest()[:7], 16)
        while qid in used_ids:
            qid += 1
    used_ids.add(qid)
    question = {'id': qid, 'text': body, 'options': options, 'answers': answers, 'explanation': clean(explanation), 'topic': clean(topic), 'optionIds': option_ids or [], 'source': source}
    questions.append(question)
    exact[key] = question
    by_options[signature].append(question)
    aliases[qid] = qid
    return qid

for q in snapshot['questions']:
    if q['id'] not in linked:
        continue
    cs = choices[q['id']]
    add(q['body'], [c['label'] for c in cs], [i for i,c in enumerate(cs) if c['is_correct']], q.get('explanation'), topic_by_q.get(q['id'], 'UK practice'), 'Existing UK database', q['id'], [c['id'] for c in cs])
report['sources'].append({'name': 'Live UK database', 'candidates': len(linked), 'exams': len(exams)})

study_path = HOME / 'Documents/LifeInTheUK/practice/question-bank.json'
study = json.loads(study_path.read_text(encoding='utf-8-sig'))
for q in study['questions']:
    answers = q['answer']
    add(q['q'], q['options'], answers, q.get('explanation', 'Correct answer: ' + ', '.join(q['options'][i] for i in answers)), q.get('topic', 'Study guide'), 'Saved study-guide bank')
report['sources'].append({'name': 'Saved study-guide bank', 'candidates': len(study['questions'])})

paths = list((HOME / 'Downloads/life in uk').glob('*.csv'))
paths += [p for p in (HOME / 'Downloads').glob('*.csv') if 'life' in p.name.lower() and ('uk' in p.name.lower() or 'u_k' in p.name.lower())]
paths += [HOME / 'Downloads/exam_questions.csv']
for path in sorted(set(paths)):
    with path.open(encoding='utf-8-sig', newline='') as f:
        rows = list(csv.DictReader(f))
    count = 0
    for row in rows:
        row = {str(k).strip().lower(): v for k,v in row.items() if k is not None}
        body = row.get('body') or row.get('question') or row.get('question_text')
        options = [row.get(f'option{i}') or row.get(f'option {chr(96+i)}') or row.get(chr(96+i), '') for i in range(1, 5)]
        raw = row.get('answers') or row.get('answer') or row.get('correct answer') or row.get('correct') or ''
        try:
            if norm(raw) in [norm(x) for x in options if x]:
                answers = [i for i,x in enumerate(options) if norm(x) == norm(raw)]
            elif re.fullmatch(r'[1-4](?:[\s,;|/]+[1-4])*', raw.strip()):
                answers = [int(x)-1 for x in re.findall(r'\d+', raw)]
            else:
                answers = [ord(x)-ord('A') for x in re.findall(r'\b[A-D]\b', raw.upper())]
        except ValueError:
            answers = []
        if body:
            add(body, options, answers, row.get('explanation'), 'Additional UK practice', path.name)
            count += 1
    report['sources'].append({'name': path.name, 'candidates': count})

bank_exams = []
report['supplemented_exams'] = []
# Broken legacy copies may have no marked answer although a valid duplicate
# exists. Reuse that validated canonical question instead of losing exam slots.
by_stem = {norm(q['text']): q['id'] for q in questions}
for q in snapshot['questions']:
    if q['id'] in linked and q['id'] not in aliases and norm(q['body']) in by_stem:
        aliases[q['id']] = by_stem[norm(q['body'])]
for e in exams:
    ids = []
    for link in sorted((x for x in snapshot['exam_questions'] if x['exam_id'] == e['id']), key=lambda x: (x.get('order', 0), x['id'])):
        qid = aliases.get(link['question_id'])
        if qid is not None and qid not in ids:
            ids.append(qid)
    if ids:
        topic = subnames.get(e.get('subcategory_id'), 'UK practice')
        if len(ids) < 24:
            missing = 24 - len(ids)
            candidates = sorted((q for q in questions if q['id'] not in ids),
                key=lambda q: (q['topic'] != topic, hashlib.sha256(f"{e['id']}:{q['id']}".encode()).hexdigest()))
            ids.extend(q['id'] for q in candidates[:missing])
            report['supplemented_exams'].append({'id': e['id'], 'title': e['title'], 'replacement_slots': missing})
        bank_exams.append({'id': e['id'], 'title': clean(e['title']), 'topic': topic, 'questionIds': ids})

report['unique_questions'] = len(questions)
report['uk_exams'] = len(bank_exams)
report['topics'] = dict(collections.Counter(q['topic'] for q in questions))
bank = {'version': '2026-12-09', 'categoryId': 2, 'questions': questions, 'exams': bank_exams}
(OUT / 'uk-bank.json').write_text(json.dumps(bank, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
(ROOT / 'docs/question-import-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({k: report[k] for k in ['unique_questions','uk_exams','duplicates_removed','excluded_non_uk_exams']}))
print('Invalid rows:', len(report['invalid']), 'Conflicting answer variants:', len(report['answer_conflicts']))
