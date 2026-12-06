"""Focused checks for answer extraction and conservative wording changes."""
import unittest

from collect_licensed_questions import parse_quiz, fingerprint
from prepare_licensed_questions import rewrite


HTML = '''<h1>Practice fixture</h1>
<script>const question_quantity = 2; const time = 45;
const solution = {"p0":"r7","p1":"r2,r5"};</script>
<div class="container_question" data-id_question="p0">
<div class="question">Which of the following letters comes first?</div>
<ul class="container_answer">
<li><label><input data-id_answer="r8">B</label></li>
<li><label><input data-id_answer="r7">A</label></li></ul>
<div class="container_explication">A comes before B.</div></div>
<div class="container_question" data-id_question="p1">
<div class="question">Which TWO of the following are vowels?</div>
<ul class="container_answer">
<li><label><input data-id_answer="r2" type="checkbox">A</label></li>
<li><label><input data-id_answer="r3" type="checkbox">B</label></li>
<li><label><input data-id_answer="r5" type="checkbox">E</label></li></ul>
<div class="container_explication">A and E are vowels.</div></div>'''


class ImportTests(unittest.TestCase):
    def test_extracts_correct_answers_by_source_id_not_position(self):
        quiz = parse_quiz(HTML, 'https://lifeintheuktestweb.co.uk/test-1/')
        first, second = quiz['questions']
        self.assertEqual([c['is_correct'] for c in first['choices']], [False, True])
        self.assertFalse(first['multiple'])
        self.assertEqual([c['label'] for c in second['choices'] if c['is_correct']], ['A', 'E'])
        self.assertTrue(second['multiple'])

    def test_missing_answer_causes_failure(self):
        with self.assertRaises(AssertionError):
            parse_quiz(HTML.replace('"p0":"r7"', '"p0":"missing"'), 'https://lifeintheuktestweb.co.uk/test-1/')

    def test_fingerprint_ignores_choice_order_but_keeps_correctness(self):
        a = [{'label': 'A', 'is_correct': True}, {'label': 'B', 'is_correct': False}]
        self.assertEqual(fingerprint('Which letter?', a), fingerprint('Which letter?', a[::-1]))
        b = [{'label': 'A', 'is_correct': False}, {'label': 'B', 'is_correct': True}]
        self.assertNotEqual(fingerprint('Which letter?', a), fingerprint('Which letter?', b))

    def test_wording_keeps_negation_and_selection_count(self):
        body = 'Which TWO of the following statements are NOT correct?'
        revised = rewrite(body, [{'label': 'A'}, {'label': 'B'}, {'label': 'C'}])
        self.assertNotEqual(revised, body)
        self.assertIn('TWO', revised)
        self.assertIn('NOT', revised)

    def test_true_false_statement_is_not_inverted(self):
        revised = rewrite('People cannot vote twice.', [{'label': 'True'}, {'label': 'False'}])
        self.assertEqual(revised, 'Is this statement true or false? People cannot vote twice.')


if __name__ == '__main__':
    unittest.main()
