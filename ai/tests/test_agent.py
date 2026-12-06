from conftest import FakeModel, search, submit

from quran_ai import agent


async def ask(model, retriever, question="apples?", language="en"):
    events = [e async for e in agent.run(model, retriever, "key", question, language)]
    return events, events[-1][1]


async def test_searches_then_answers_with_verbatim_ayahs(retriever):
    model = FakeModel(search(), submit(("About apples.", ["1:1"])))
    events, result = await ask(model, retriever)
    assert events[0] == ("status", {"searching": "apple"})
    assert result["kind"] == "answer" and result["notice"]
    assert result["ayahs"][0] | {} == {
        "key": "1:1", "surah": 1, "ayah": 1, "surah_name": "Sample",
        "arabic": "ar-1:1", "en": "alpha apple orchard", "ml": "ആപ്പിൾ തോട്ടം",
    }


async def test_a_citation_the_search_never_returned_is_rejected(retriever):
    _, result = await ask(FakeModel(search(), submit(("Invented.", ["1:2"]))), retriever)
    assert result["kind"] == "not_found" and result["ayahs"] == []


async def test_answering_without_searching_is_rejected(retriever):
    _, result = await ask(FakeModel(submit(("From memory.", ["1:1"]))), retriever)
    assert result["kind"] == "not_found"


async def test_ruling_requests_never_reach_the_model(retriever):
    model = FakeModel()
    _, result = await ask(model, retriever, "Is it halal for me?", "ml")
    assert result["kind"] == "ruling" and "പണ്ഡിത" in result["message"]
    assert model.seen_messages == []


async def test_the_model_can_decline(retriever):
    _, result = await ask(FakeModel(("decline", {"reason": "off_topic"})), retriever)
    assert result["kind"] == "off_topic" and result["points"] == []


async def test_a_model_that_never_finishes_is_stopped(retriever):
    model = FakeModel()
    _, result = await ask(model, retriever)
    assert result["kind"] == "not_found"
    assert sum(m.type == "ai" for m in model.seen_messages) == agent.MAX_TURNS - 1


async def test_tools_return_reference_and_surah_details(retriever):
    model = FakeModel(("get_ayahs", {"reference": "1:2"}), ("get_surah", {"number": 1}), submit(("Beta.", ["1:2"])))
    _, result = await ask(model, retriever)
    assert result["kind"] == "answer"
    assert any("Sample: 3 ayahs" in str(m.content) for m in model.seen_messages)
