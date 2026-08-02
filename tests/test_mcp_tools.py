import os
import sys
import unittest
from pathlib import Path
from unittest import mock

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "apps" / "mcp"))

from agent_client import extract_output_text  # noqa: E402
from settings import Settings  # noqa: E402
from tools import KnowledgeTools  # noqa: E402


class KnowledgeToolsTests(unittest.TestCase):
    def setUp(self):
        self.prompts: list[str] = []
        self.tools = KnowledgeTools(self._ask, max_input_characters=100)

    def _ask(self, prompt: str) -> str:
        self.prompts.append(prompt)
        return "grounded answer"

    def test_search_requires_citations(self):
        self.assertEqual(self.tools.search("private endpoint standard"), "grounded answer")
        self.assertIn("Cite the source documents", self.prompts[0])

    def test_terraform_review_is_read_only(self):
        self.tools.review_terraform('resource "x" "y" {}', "Review networking")
        self.assertIn("read-only Terraform review", self.prompts[0])
        self.assertIn("```hcl", self.prompts[0])

    def test_empty_and_oversized_inputs_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "must not be empty"):
            self.tools.find_runbook("  ")
        with self.assertRaisesRegex(ValueError, "exceeds"):
            self.tools.search("x" * 101)

    def test_error_tool_separates_hypotheses(self):
        self.tools.explain_azure_error("403", "private endpoint")
        self.assertIn("verified causes from hypotheses", self.prompts[0])


class McpSettingsTests(unittest.TestCase):
    def test_https_is_required(self):
        with mock.patch.dict("os.environ", {"AGENT_ENDPOINT": "http://example.test"}):
            with self.assertRaisesRegex(ValueError, "HTTPS"):
                Settings.from_env()


class McpResponseParserTests(unittest.TestCase):
    def test_extracts_text(self):
        payload = {"output": [{"content": [{"type": "output_text", "text": "answer"}]}]}
        self.assertEqual(extract_output_text(payload), "answer")

    def test_invalid_payload_is_empty(self):
        self.assertEqual(extract_output_text({"output": "invalid"}), "")


class McpServerContractTests(unittest.IsolatedAsyncioTestCase):
    async def test_stdio_server_initializes_and_lists_read_only_tools(self):
        parameters = StdioServerParameters(
            command=sys.executable,
            args=[str(ROOT / "apps" / "mcp" / "server.py")],
            env={**os.environ, "AGENT_ENDPOINT": "https://example.invalid/responses"},
        )
        async with stdio_client(parameters) as (read, write):
            async with ClientSession(read, write) as session:
                await session.initialize()
                result = await session.list_tools()

        names = {tool.name for tool in result.tools}
        self.assertEqual(
            names,
            {
                "search_enterprise_knowledge",
                "review_terraform",
                "find_runbook",
                "explain_azure_error",
            },
        )


if __name__ == "__main__":
    unittest.main()
