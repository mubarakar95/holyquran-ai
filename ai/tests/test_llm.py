import pytest

from quran_ai.llm import Fallback


class Reply:
    def __init__(self, *tool_calls):
        self.tool_calls = list(tool_calls)


OK = Reply("call")


class Model:
    def __init__(self, *outcomes):
        self.outcomes, self.calls = list(outcomes), 0

    async def ainvoke(self, _):
        self.calls += 1
        outcome = self.outcomes.pop(0)
        if isinstance(outcome, Exception):
            raise outcome
        return outcome


async def test_moves_on_and_retries_the_last_model():
    first, last = Model(RuntimeError("429")), Model(RuntimeError("504"), OK)
    assert await Fallback([first, last]).ainvoke([]) is OK
    assert (first.calls, last.calls) == (1, 2)


async def test_reports_the_last_error_not_the_first():
    with pytest.raises(RuntimeError, match="504"):
        await Fallback([Model(RuntimeError("429")), Model(RuntimeError("504"), RuntimeError("504"))]).ainvoke([])


async def test_a_bad_key_stops_at_once():
    second = Model(OK)
    with pytest.raises(RuntimeError, match="API key"):
        await Fallback([Model(RuntimeError("API key not valid")), second]).ainvoke([])
    assert second.calls == 0


async def test_a_reply_without_a_tool_call_is_retried():
    model = Model(Reply(), OK)
    assert await Fallback([model]).ainvoke([]) is OK and model.calls == 2
