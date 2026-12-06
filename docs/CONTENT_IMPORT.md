# Licensed UK question import

The owner confirmed permission to reuse and adapt the questions from
https://lifeintheuktestweb.co.uk on 6 December 2026. The import was applied to
the production database on that date. The full source and adapted datasets are
kept privately; this repository contains the tools and a metadata-only audit
[report](../content-imports/lifeintheuktestweb-2026-12-06/import-report.json).

## Published content

- 90 public quizzes linked from the source navigation: 40 practice tests,
  33 chapter tests and 17 mock exams, each containing 24 questions.
- All 2,160 question occurrences were mapped into the corresponding tests.
  The source contains 1,518 distinct question/answer fingerprints; repeated
  questions share database records. Five existing questions were reused and
  nine more variants converged after editing, leaving 1,504 new question rows.
- The UK section now contains 115 tests. Across all countries there are
  165 tests and 3,869 question rows.
- Question wording was lightly revised. Answer keys, multiple-answer flags and
  explanations were extracted from the source. Recorded editorial overrides
  clarify or correct selected outdated facts, including the Senedd membership,
  Northern Ireland small claims limit, devolved planning powers and historical
  Booker Prize eligibility. These overrides include reference URLs.
- Existing content IDs and rows were preserved. No account or user progress
  tables were written. The content version was advanced for client sync.

Verification checked every imported test through the public catalogue and exam
question endpoints, including question counts, correct-answer availability,
multiple-answer flags, explanations and free access. A second transactional dry
run created zero new questions, tests, groups or exam links. The API remained
running with zero restarts. Five focused extraction/wording checks also passed.

## Private data and recovery

The full prepared/source datasets and editorial overrides are stored on the VPS
in `/root/citizentest-import/20261206/`. The directory is restricted to root.
Local copies and raw HTML caches are excluded by `.gitignore`; source pages can
contain unrelated visitor comments and must not be committed.

The fresh pre-import PostgreSQL backup is
`/root/citizentest-backups/content-import-20261206T162550Z/database.dump`.
It is a recovery artifact, not an instruction to overwrite a live database that
may have newer user activity. The private `licensed_question_sources` and
`licensed_exam_sources` tables retain the source-to-database mappings.

Dataset SHA-256:
`8763b8861cf4a4c6ad6693ae3d41319392d2a8b8f0442df574c42a2923aca7e0`.

## Operator workflow

Use Python 3 with `scripts/requirements-content-import.txt` installed in an
isolated environment. From the repository root:

```sh
python scripts/collect_licensed_questions.py content-imports/<batch>
python scripts/prepare_licensed_questions.py content-imports/<batch>
python scripts/test_licensed_questions.py
node --check scripts/import_licensed_questions.mjs
```

Review `review-questions.json`, inspect wording and facts, and supply any needed
`editorial-overrides.json` before preparing the final dataset. Collection only
discovers quiz URLs linked from the seed page; it does not guarantee discovery
of future or unlinked pages. The permission statement in a generated dataset
records this import's authorization and must be reviewed for any new source.

Copy the reviewed dataset privately to the VPS and into the API container as
`/tmp/prepared-questions.json`. Run with the container's existing environment and
`pg` dependency:

```sh
docker exec -i citizentest-api-1 node --input-type=module - /tmp/prepared-questions.json < scripts/import_licensed_questions.mjs
```

The default executes all validation and inserts in a transaction, then rolls
back. Review its report and take a fresh database backup before adding
`--apply` to commit. The importer checks all pre-existing content rows for exact
preservation, appends IDs, advances sequences only on apply, records provenance,
and rejects a changed mapping for an already imported exam. Run the dry run
again after applying to verify no duplicate rows would be created.

This content-only update does not require rebuilding the website or restarting
the API. Clients receive the content through the normal sync endpoints.
