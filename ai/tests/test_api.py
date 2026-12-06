import json

from conftest import FakeModel, search, submit
from fastapi.testclient import TestClient

from quran_ai.api import create_app
from quran_ai.config import Settings


def client(retriever, keys=None, **settings):
    def model_for(key):
        if keys is not None:
            keys.append(key)
        return FakeModel(search(), submit(("About apples.", ["1:1"])))

    config = Settings(_env_file=None, **settings)
    return TestClient(create_app(config, retriever, model_for))


def test_uses_the_callers_own_key(retriever):
    keys = []
    c = client(retriever, keys, gemini_api_key="server-key", use_server_key=False)
    assert c.post("/ask", json={"question": "apples?"}).status_code == 401
    reply = c.post("/ask", json={"question": "apples?"}, headers={"X-Gemini-Key": "mine"})
    assert reply.json()["kind"] == "answer" and keys == ["mine"]


def test_server_key_only_when_switched_on(retriever):
    keys = []
    client(retriever, keys, gemini_api_key="server-key", use_server_key=True).post("/ask", json={"question": "apples?"})
    assert keys == ["server-key"]


def test_streams_progress_then_the_answer(retriever):
    reply = client(retriever).post("/ask/stream", json={"question": "apples?"}, headers={"X-Gemini-Key": "k"})
    events = [block.split("\n") for block in reply.text.strip().split("\n\n")]
    assert [e[0] for e in events] == ["event: status", "event: answer"]
    assert json.loads(events[1][1][6:])["ayahs"][0]["key"] == "1:1"


def test_provider_errors_are_not_echoed(retriever):
    class Broken:
        async def ainvoke(self, _):
            raise RuntimeError("API key not valid: sk-secret-value")

    c = TestClient(create_app(Settings(_env_file=None), retriever, lambda _: Broken()))
    reply = c.post("/ask", json={"question": "apples?"}, headers={"X-Gemini-Key": "k"})
    assert reply.status_code == 401 and "secret" not in reply.text
    streamed = c.post("/ask/stream", json={"question": "apples?"}, headers={"X-Gemini-Key": "k"})
    assert "rejected this API key" in streamed.text and "secret" not in streamed.text


def test_limits_input_and_rate(retriever):
    c = client(retriever, requests_per_minute=2)
    assert c.post("/ask", json={"question": "x" * 501}).status_code == 422
    for _ in range(2):
        c.post("/ask", json={"question": "apples?"}, headers={"X-Gemini-Key": "k"})
    assert c.post("/ask", json={"question": "apples?"}, headers={"X-Gemini-Key": "k"}).status_code == 429
    assert c.get("/health").json() == {"status": "ok", "ayahs": 3, "vector_search": False}
