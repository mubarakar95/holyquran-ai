import pytest

from quran_ai.guardrails import ANSWER_LANGUAGES, is_ruling_request, messages, verify


@pytest.mark.parametrize("question", [
    "Is it halal to do this?", "Give me a fatwa", "Can I combine my prayers?", "My divorce: is it valid?",
    "എനിക്ക് ഇത് ഹലാലാണോ?",
])
def test_obvious_ruling_requests_are_caught(question):
    assert is_ruling_request(question)


@pytest.mark.parametrize("question", [
    "What does the Quran say about divorce?", "Where can I find ayahs about patience?",
    "What is said about what is halal?", "നോമ്പിനെക്കുറിച്ച് എന്ത് പറയുന്നു?",
])
def test_questions_about_a_subject_are_not(question):
    assert not is_ruling_request(question)


def test_only_cited_retrieved_and_arabic_free_points_survive():
    seen = {"1:1", "1:2"}
    points = [
        {"text": "fine", "refs": "1:1, 1:1"},
        {"text": "made-up reference", "refs": ["1:1", "9:99"]},
        {"text": "no reference", "refs": ""},
        {"text": "broken output", "refs": "1:2],text:"},
        {"text": "quotes قُلْ", "refs": ["1:2"]},
        "not a point",
    ]
    assert verify(points, seen) == [{"text": "fine", "refs": ["1:1"]}]


def test_fixed_texts_exist_for_every_language():
    for code in [*ANSWER_LANGUAGES, "ur", "xx"]:
        assert set(messages(code)) == set(messages("en"))


def test_languages_in_arabic_letters_are_answered_in_english():
    assert not {"ur", "fa", "ps", "ar"} & set(ANSWER_LANGUAGES)
