# Question library subject audit

Reviewed 9 December 2026. The index uses the five chapters in the third-edition Home Office handbook, ISBN 9780113413409. Question subjects are indexed individually; the mixed test a question was imported from is not treated as its subject.

## Sources

- [GOV.UK test format and pass mark](https://www.gov.uk/life-in-the-uk-test/what-happens-test): 24 questions, 45 minutes, 75%.
- [Official publisher's handbook description](https://www.officiallifeintheuk.co.uk/official-guide-new-residents-book) and [latest-impression amendments](https://www.tsoshop.co.uk/gempdf/Life_in_the_UK_latest_impression_amendments%2003012025.pdf).
- Licensed Crown-copyright handbook reproduction: [chapter outline](https://www.lifeintheuk.org/), [history sections](https://www.citizenshiptest.org.uk/Read/ShowSection/75), [society sections](https://www.citizenshiptest.org.uk/Read/ShowSection/82), [government/law sections](https://www.citizenshiptest.org.uk/Read/ShowSection/90).
- Placement checks: [UK today](https://www.citizenshiptest.org.uk/Read/ShowSection/83) includes capitals, currency and languages; [arts/culture](https://www.citizenshiptest.org.uk/Read/ShowSection/87) covers venues and cultural works; [Britain since 1945](https://www.citizenshiptest.org.uk/Read/ShowSection/81) covers modern inventions; [community](https://www.citizenshiptest.org.uk/Read/ShowSection/97) covers volunteering and charities.

## Result

| Chapter | Questions |
| --- | ---: |
| 1. The values and principles of the UK | 36 |
| 2. What is the UK? | 28 |
| 3. A long and illustrious history | 772 |
| 4. A modern, thriving society | 716 |
| 5. The UK government, the law and your role | 622 |
| Additional general knowledge, outside the chapters | 2 |

There are 23 chapter study topics, plus the separate additional-practice group. Science/inventions is a convenient history subtopic spanning several periods. Cross-chapter facts use one primary subject so each question appears once. These are editorial study groups, not an assertion of an official chapter weighting.

The two unmatched general-knowledge items are IDs 103818065 and 292585224. They retain their original records in additional practice and do not count toward readiness. No question, answer, option ID, test ID or test membership was deleted or changed.

The old chapter-labelled sets were checked against their constituent questions: 22 mix chapters and now say Mixed chapter review. Pure chapter sets are numbered consecutively within their chapter. Mixed practice, mock exams and the three free tests are separate ordered groups.

## Reproducibility

Local curation files, excluded from both app assets and the iOS handoff:

- tool/content_sources/uk-bank-before-library.json: baseline before indexing.
- tool/content_sources/library-review.json: 353 explicit resolutions of unmatched or ambiguous subjects.
- tool/content_sources/library-audit.csv: every question ID, assigned chapter/topic and assignment basis.
- tool/classify_library.py: reproducible classification; unmatched questions require review before it writes the source.

The baseline comparison confirms unchanged question content, answers, IDs and exam membership. The encrypted-bank test checks unique stems/IDs, complete topic coverage and representative subject regressions. Curation is a subject-indexing review; inherited practice questions are not official test questions. No handbook paragraphs or new question bank were copied into the app.

## Readiness estimate

Readiness is an app heuristic, not a probability of passing or a government assessment:

- 40%: correctly answered distinct questions, up to 20 per chapter.
- 30%: latest checked-answer accuracy, weighted by evidence up to 100 distinct questions.
- 30%: scores on three different 24-question mixed timed mocks in the past 30 days.

Ready additionally requires at least 80%, the chapter targets, and at least 75% on each of those three mocks. Until all requirements hold the score stays below 80%. Repeats of the same question set, incomplete tests, future/old results and percentage-only cloud summaries cannot create qualifying mock evidence. A single correct answer cannot produce a large readiness score.

New checked/submitted answers have encrypted review timestamps; older saves use their existing session dates. Wrong answers count toward answered/remaining progress, while readiness coverage requires correct answers.
