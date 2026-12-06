import logging
from typing import Any

from .agent import TOOLS
from .config import Settings

log = logging.getLogger("quran_ai")


class Fallback:
    """Try each model in turn, then the last one once more (timeouts are often passing).

    The error raised is the last one. LangChain's own fallback raises the first,
    which reported "out of quota" when the real problem was something else.
    """

    def __init__(self, models: list[Any]):
        self.models = models

    async def ainvoke(self, messages):
        for model in self.models:
            try:
                return await self.call(model, messages)
            except Exception as error:  # noqa: BLE001
                if "API_KEY_INVALID" in str(error) or "API key not valid" in str(error):
                    raise
                log.info("Model failed, trying the next: %s", str(error)[:120])
        return await self.call(self.models[-1], messages)

    @staticmethod
    async def call(model, messages):
        reply = await model.ainvoke(messages)
        # Every turn must use a tool. None means it rambled to the output limit.
        if not reply.tool_calls:
            raise RuntimeError("The model returned no tool call")
        return reply


def gemini(settings: Settings, api_key: str) -> Fallback:
    """Gemini with tools bound."""
    from langchain_google_genai import ChatGoogleGenerativeAI

    # No built-in retries: a model that is out of quota should hand over at once.
    return Fallback([
        ChatGoogleGenerativeAI(
            # The cap stops a model that starts repeating itself.
            model=name, google_api_key=api_key, max_retries=0, timeout=30, max_output_tokens=1500
        ).bind_tools(TOOLS, tool_choice="any")
        for name in settings.models
    ])
