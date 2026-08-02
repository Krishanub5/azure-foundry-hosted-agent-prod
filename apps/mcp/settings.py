"""Environment-backed configuration for the local MCP server."""

from __future__ import annotations

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    agent_endpoint: str
    request_timeout_seconds: float = 120.0
    max_input_characters: int = 20_000

    @classmethod
    def from_env(cls) -> Settings:
        endpoint = os.environ.get("AGENT_ENDPOINT", "").strip()
        if not endpoint:
            raise ValueError("AGENT_ENDPOINT must contain the Hosted Agent Responses endpoint")
        if not endpoint.startswith("https://"):
            raise ValueError("AGENT_ENDPOINT must use HTTPS")

        return cls(
            agent_endpoint=endpoint,
            request_timeout_seconds=float(os.environ.get("MCP_REQUEST_TIMEOUT_SECONDS", "120")),
            max_input_characters=int(os.environ.get("MCP_MAX_INPUT_CHARACTERS", "20000")),
        )
