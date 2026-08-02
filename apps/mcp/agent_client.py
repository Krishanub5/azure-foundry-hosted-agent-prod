"""Entra-authenticated client for the enterprise Hosted Agent."""

from __future__ import annotations

import logging

import httpx
from azure.identity import DefaultAzureCredential

logger = logging.getLogger(__name__)


def extract_output_text(payload: dict[str, object]) -> str:
    """Extract assistant text from a Responses API payload."""
    output = payload.get("output")
    if not isinstance(output, list):
        return ""

    parts: list[str] = []
    for item in output:
        if not isinstance(item, dict):
            continue
        content = item.get("content")
        if not isinstance(content, list):
            continue
        for entry in content:
            if not isinstance(entry, dict):
                continue
            text = entry.get("text")
            if isinstance(text, str) and text.strip():
                parts.append(text.strip())
    return "\n\n".join(parts)


class AgentClient:
    """Small synchronous client suitable for FastMCP tool handlers."""

    def __init__(self, endpoint: str, timeout_seconds: float = 120.0):
        self.endpoint = endpoint
        self.credential = DefaultAzureCredential(exclude_interactive_browser_credential=True)
        self.client = httpx.Client(
            timeout=httpx.Timeout(timeout_seconds, connect=15.0),
            limits=httpx.Limits(max_connections=20, max_keepalive_connections=10),
        )

    def ask(self, prompt: str) -> str:
        token = self.credential.get_token("https://ai.azure.com/.default")
        response = self.client.post(
            self.endpoint,
            headers={
                "Authorization": f"Bearer {token.token}",
                "Content-Type": "application/json",
            },
            json={"input": prompt, "store": False, "stream": False},
        )
        if response.status_code >= 400:
            logger.error(
                "Knowledge-agent request failed status=%s request_id=%s",
                response.status_code,
                response.headers.get("x-request-id", "unknown"),
            )
            response.raise_for_status()

        answer = extract_output_text(response.json())
        if not answer:
            raise RuntimeError("Knowledge agent returned no text")
        return answer

    def close(self) -> None:
        self.client.close()
        self.credential.close()
