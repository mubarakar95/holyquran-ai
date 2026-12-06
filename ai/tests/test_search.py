from quran_ai.search import fuse, tokenize


async def test_finds_stemmed_english_and_malayalam(retriever):
    assert set(await retriever.search("apples", "")) == {"1:1", "1:3"}
    assert await retriever.search("ചെറി", "") == ["1:3"]
    assert await retriever.search("zebra", "") == []


def test_tokenizer_keeps_malayalam_vowel_signs_and_drops_filler():
    assert tokenize("What does the Quran say about fasting?") == ["fast"]
    assert tokenize("തോട്ടം") == ["തോട്ടം"]


def test_fusion_prefers_what_both_searches_found():
    assert fuse([["a", "b"], ["c", "b"]], 3)[0] == "b"


def test_references_resolve_only_to_real_ayahs(corpus):
    assert [a.key for a in corpus.resolve("1:2-9")] == ["1:2", "1:3"]
    assert corpus.resolve("9:9") == [] and corpus.resolve("drop table") == []
