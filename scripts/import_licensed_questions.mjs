// Run inside the API container with its existing environment and pg dependency:
// node --input-type=module - /tmp/prepared-questions.json [--apply] < this-file
// Default is a complete transactional dry run followed by ROLLBACK.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import pg from 'pg';

const apply = process.argv.includes('--apply');
const filename = process.argv[2];
assert(filename, 'Provide the prepared dataset path');
const bytes = fs.readFileSync(filename);
const dataset = JSON.parse(bytes);
assert.equal(dataset.source, 'https://lifeintheuktestweb.co.uk');
assert.equal(dataset.failures.length, 0);
assert.equal(dataset.quizzes.length, dataset.discovered_urls.length);
assert.equal(new Set(dataset.quizzes.map(q => q.source_url)).size, dataset.quizzes.length);
const sha256 = value => createHash('sha256').update(value).digest('hex');
const clean = value => String(value).normalize('NFKC').replace(/\ufffd/g, ' ').replace(/[\u200b\ufeff]/g, '').replace(/\s+/g, ' ').trim();
const norm = value => clean(value).toLowerCase().replace(/ß/g, 'ss').replace(/[^\p{L}\p{N}_]+/gu, ' ').trim();
const pythonJson = value => Array.isArray(value) ? '[' + value.map(pythonJson).join(', ') + ']' : JSON.stringify(value);
function fingerprint(body, choices) {
  const options = choices.map(c => [norm(c.label), c.is_correct]).sort((a, b) => a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : Number(a[1]) - Number(b[1]));
  return sha256(pythonJson([norm(body), options]));
}
for (const quiz of dataset.quizzes) {
  assert(quiz.questions.length > 0, quiz.source_url);
  for (const q of quiz.questions) {
    assert.equal(q.fingerprint, fingerprint(q.original_body, q.source_choices || q.choices), quiz.source_url + ':' + q.source_id);
    assert(q.body && q.explanation && q.choices.length >= 2);
    assert.equal(q.multiple, q.choices.filter(c => c.is_correct).length > 1);
    assert(q.choices.some(c => c.is_correct));
    assert.equal(q.images.length, 0, 'Resolve image-dependent questions first');
  }
  assert.equal(new Set(quiz.questions.map(q => q.fingerprint)).size, quiz.questions.length, 'Duplicate question within ' + quiz.source_url);
}

const url = new URL(process.env.DATABASE_URL);
if (process.env.DB_SOCKET_PATH) {
  url.searchParams.set('host', process.env.DB_SOCKET_PATH);
  url.searchParams.delete('sslmode');
}
const pool = new pg.Pool({ connectionString: url.toString(), connectionTimeoutMillis: 5000, statement_timeout: 120000 });
const client = await pool.connect();
try {
  await client.query('BEGIN');
  await client.query("SET LOCAL lock_timeout = '10s'");
  await client.query('SELECT pg_advisory_xact_lock(20261206, 1442)');
  await client.query('LOCK TABLE categories, subcategories, questions, choices, exams, exam_questions, exam_grade_bands, question_categories, question_subcategories IN SHARE ROW EXCLUSIVE MODE');
  await client.query(`CREATE TABLE IF NOT EXISTS licensed_question_sources (
    source_url TEXT NOT NULL, source_question_id TEXT NOT NULL,
    source_fingerprint TEXT NOT NULL, question_id INT NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
    source_payload JSONB NOT NULL, imported_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY(source_url, source_question_id)
  )`);
  await client.query(`CREATE TABLE IF NOT EXISTS licensed_exam_sources (
    source_url TEXT PRIMARY KEY, exam_id INT NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    dataset_sha256 TEXT NOT NULL, imported_at TIMESTAMPTZ NOT NULL DEFAULT now()
  )`);
  await client.query(`CREATE TABLE IF NOT EXISTS licensed_content_imports (
    dataset_sha256 TEXT PRIMARY KEY, source TEXT NOT NULL, permission_note TEXT NOT NULL,
    summary JSONB NOT NULL, imported_at TIMESTAMPTZ NOT NULL DEFAULT now()
  )`);
  const tables = ['categories', 'subcategories', 'questions', 'choices', 'exams', 'exam_questions', 'exam_grade_bands', 'question_categories', 'question_subcategories'];
  const before = {};
  const next = {};
  for (const table of tables) {
    before[table] = (await client.query(`SELECT * FROM ${table} ORDER BY id`)).rows;
    next[table] = Math.max(0, ...before[table].map(row => row.id)) + 1;
  }
  const maxBefore = Object.fromEntries(tables.map(table => [table, next[table] - 1]));
  const category = before.categories.find(c => c.name === 'Life in the UK Test');
  assert(category, 'Existing UK category not found');
  const sourceRows = (await client.query('SELECT * FROM licensed_question_sources')).rows;
  const sourceQuestions = new Map(sourceRows.map(row => [row.source_url + '#' + row.source_question_id, row]));
  const sourceExams = new Map((await client.query('SELECT * FROM licensed_exam_sources')).rows.map(row => [row.source_url, row]));
  const options = new Map();
  for (const c of before.choices) {
    if (!options.has(c.question_id)) options.set(c.question_id, []);
    options.get(c.question_id).push(c);
  }
  const existing = new Map();
  for (const q of before.questions) {
    const choices = options.get(q.id) || [];
    if (choices.length >= 2 && choices.some(c => c.is_correct)) {
      const key = fingerprint(q.body, choices);
      if (!existing.has(key)) existing.set(key, q.id);
    }
  }
  for (const row of sourceRows) existing.set(row.source_fingerprint, row.question_id);
  const sourceUnique = new Set();
  const reused = new Set();
  const createdQuestionIds = new Set();
  const newRows = Object.fromEntries(tables.map(table => [table, []]));
  const newSources = [], newExamSources = [], examReport = [];
  const groupNames = {
    'General Test': 'Practice Tests',
    'Chapters 1-2': 'Chapters 1–2: Values and the UK',
    'Chapter 3': 'Chapter 3: British History',
    'Chapter 4': 'Chapter 4: Modern UK Society',
    'Chapter 5': 'Chapter 5: Government and Law',
    'Mock Exams': 'Mock Exams',
  };
  const subs = new Map(before.subcategories.filter(s => s.category_id === category.id).map(s => [s.name, s.id]));
  const categoryLinks = new Set(before.question_categories.map(x => `${x.question_id}:${x.category_id}`));
  const subcategoryLinks = new Set(before.question_subcategories.map(x => `${x.question_id}:${x.subcategory_id}`));
  const oldExamLinks = new Map();
  for (const link of before.exam_questions) {
    if (!oldExamLinks.has(link.exam_id)) oldExamLinks.set(link.exam_id, []);
    oldExamLinks.get(link.exam_id).push(link);
  }
  for (const quiz of dataset.quizzes) {
    const group = groupNames[quiz.group];
    assert(group, quiz.group);
    if (!subs.has(group)) {
      const id = next.subcategories++;
      subs.set(group, id);
      newRows.subcategories.push({ id, category_id: category.id, name: group, order: subs.size, image_url: '', locked: false });
    }
    const subId = subs.get(group);
    const oldExam = sourceExams.get(quiz.source_url);
    const examId = oldExam?.exam_id ?? next.exams++;
    const title = quiz.kind === 'practice' ? `UK Practice Test ${quiz.number}` : quiz.kind === 'exam' ? `UK Mock Exam ${quiz.number}` : quiz.group === 'Chapters 1-2' ? 'Chapters 1–2 Practice Test' : `${quiz.group} Practice Test ${quiz.number}`;
    if (!oldExam) {
      newRows.exams.push({ id: examId, title, description: 'Life in the UK practice questions, adapted with permission from Life in the UK Test Web.', category_id: category.id, subcategory_id: subId, question_count: quiz.questions.length, published: true, time_limit_minutes: quiz.time_limit_minutes, shuffle_options: true, negative_marking: false, pass_percent: 75, theme_key: quiz.kind === 'exam' ? 4 : 2, pdf_url: '', sort_order: quiz.number });
      newExamSources.push({ source_url: quiz.source_url, exam_id: examId, dataset_sha256: sha256(bytes) });
      newRows.exam_grade_bands.push({ id: next.exam_grade_bands++, exam_id: examId, min_percent: 0, label: 'Fail', color: '#F44336' }, { id: next.exam_grade_bands++, exam_id: examId, min_percent: 75, label: 'Pass', color: '#4CAF50' });
    }
    const questionIds = [];
    for (const [order, q] of quiz.questions.entries()) {
      sourceUnique.add(q.fingerprint);
      const sourceKey = quiz.source_url + '#' + q.source_id;
      const prior = sourceQuestions.get(sourceKey);
      if (prior) assert.equal(prior.source_fingerprint, q.fingerprint, 'Source question changed; manual review required: ' + sourceKey);
      const revisedKey = fingerprint(q.body, q.choices);
      let qid = prior?.question_id ?? (q.must_use_revised_body ? undefined : existing.get(q.fingerprint)) ?? existing.get(revisedKey);
      if (!qid) {
        qid = next.questions++;
        createdQuestionIds.add(qid);
        newRows.questions.push({ id: qid, body: q.body, explanation: q.explanation, multiple: q.multiple, locked: false });
        q.choices.forEach((c, i) => newRows.choices.push({ id: next.choices++, question_id: qid, label: c.label, is_correct: c.is_correct, order: i }));
      } else if (!createdQuestionIds.has(qid)) {
        reused.add(qid);
      }
      existing.set(q.fingerprint, qid);
      existing.set(revisedKey, qid);
      questionIds.push(qid);
      if (!prior) newSources.push({ source_url: quiz.source_url, source_question_id: q.source_id, source_fingerprint: q.fingerprint, question_id: qid, source_payload: JSON.stringify(q) });
      if (!oldExam) newRows.exam_questions.push({ id: next.exam_questions++, exam_id: examId, question_id: qid, order, points: 1 });
      const categoryKey = `${qid}:${category.id}`;
      if (!categoryLinks.has(categoryKey)) {
        categoryLinks.add(categoryKey);
        newRows.question_categories.push({ id: next.question_categories++, question_id: qid, category_id: category.id });
      }
      const subKey = `${qid}:${subId}`;
      if (!subcategoryLinks.has(subKey)) {
        subcategoryLinks.add(subKey);
        newRows.question_subcategories.push({ id: next.question_subcategories++, question_id: qid, subcategory_id: subId });
      }
    }
    assert.equal(new Set(questionIds).size, questionIds.length, 'Rephrasing would duplicate questions within ' + quiz.source_url);
    if (oldExam) assert.deepEqual((oldExamLinks.get(examId) || []).sort((a, b) => a.order - b.order).map(x => x.question_id), questionIds, 'Existing imported exam differs; manual review required');
    examReport.push({ source_url: quiz.source_url, exam_id: examId, title, question_count: questionIds.length });
  }
  async function insertRows(table, rows) {
    if (!rows.length) return;
    const columns = Object.keys(rows[0]);
    for (let offset = 0; offset < rows.length; offset += 500) {
      const batch = rows.slice(offset, offset + 500);
      const parameters = [];
      const values = batch.map(row => '(' + columns.map(column => { parameters.push(row[column]); return '$' + parameters.length; }).join(',') + ')');
      const override = columns.includes('id') ? ' OVERRIDING SYSTEM VALUE' : '';
      await client.query(`INSERT INTO ${table} (${columns.map(c => '"' + c + '"').join(',')})${override} VALUES ${values.join(',')}`, parameters);
    }
  }
  for (const table of ['subcategories', 'questions', 'choices', 'exams', 'exam_questions', 'exam_grade_bands', 'question_categories', 'question_subcategories']) await insertRows(table, newRows[table]);
  await insertRows('licensed_question_sources', newSources);
  await insertRows('licensed_exam_sources', newExamSources);
  // Verify every row that existed before the import remains byte-for-byte equal.
  for (const table of tables) {
    const after = (await client.query(`SELECT * FROM ${table} WHERE id <= $1 ORDER BY id`, [maxBefore[table]])).rows;
    assert.equal(sha256(JSON.stringify(after)), sha256(JSON.stringify(before[table])), 'Existing content changed: ' + table);
  }
  const questionOccurrences = dataset.quizzes.reduce((sum, quiz) => sum + quiz.questions.length, 0);
  const summary = {
    mode: apply ? 'applied' : 'dry_run', dataset_sha256: sha256(bytes), source: dataset.source,
    source_quizzes: dataset.quizzes.length, source_question_occurrences: questionOccurrences,
    source_unique_questions: sourceUnique.size, new_questions: newRows.questions.length,
    reused_existing_questions: reused.size, new_exams: newRows.exams.length,
    new_subcategories: newRows.subcategories.length, new_exam_question_links: newRows.exam_questions.length,
    existing_content_preserved: true, total_questions: before.questions.length + newRows.questions.length,
    total_exams: before.exams.length + newRows.exams.length, exams: examReport,
  };
  await client.query('INSERT INTO licensed_content_imports(dataset_sha256,source,permission_note,summary) VALUES($1,$2,$3,$4) ON CONFLICT(dataset_sha256) DO NOTHING', [summary.dataset_sha256, dataset.source, dataset.permission, JSON.stringify(summary)]);
  if (apply) {
    // Keep identity/serial generators ahead of the explicitly assigned new IDs.
    // Sequence state is deliberately never touched during a dry run.
    for (const table of tables.filter(table => newRows[table].length)) {
      const sequence = (await client.query('SELECT pg_get_serial_sequence($1, $2) AS name', [table, 'id'])).rows[0].name;
      if (!sequence) continue;
      assert(/^[a-z_]+\.[a-z_]+$/.test(sequence), 'Unexpected sequence name');
      const [schema, name] = sequence.split('.');
      const current = (await client.query('SELECT last_value FROM pg_sequences WHERE schemaname=$1 AND sequencename=$2', [schema, name])).rows[0]?.last_value;
      await client.query('SELECT setval($1::regclass, $2, true)', [sequence, Math.max(Number(current || 0), next[table] - 1)]);
    }
  }
  if (apply && (newRows.questions.length || newRows.exams.length)) await client.query('UPDATE content_meta SET version=clock_timestamp() WHERE id=1');
  await client.query(apply ? 'COMMIT' : 'ROLLBACK');
  console.log(JSON.stringify(summary, null, 2));
} catch (error) {
  await client.query('ROLLBACK').catch(() => {});
  console.error('Import rolled back:', error.message);
  process.exitCode = 1;
} finally {
  client.release();
  await pool.end();
}
