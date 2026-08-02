"""Read-only enterprise engineering tool prompts and validation."""

from __future__ import annotations

from collections.abc import Callable


class KnowledgeTools:
    def __init__(self, ask: Callable[[str], str], max_input_characters: int = 20_000):
        self.ask = ask
        self.max_input_characters = max_input_characters

    def _validated(self, value: str, field: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError(f"{field} must not be empty")
        if len(cleaned) > self.max_input_characters:
            raise ValueError(f"{field} exceeds {self.max_input_characters} characters")
        return cleaned

    def search(self, question: str) -> str:
        question = self._validated(question, "question")
        return self.ask(
            "Answer the following engineering question using only approved enterprise knowledge. "
            "Cite the source documents and clearly label any missing information.\n\n"
            f"Question:\n{question}"
        )

    def review_terraform(self, terraform_code: str, objective: str = "") -> str:
        terraform_code = self._validated(terraform_code, "terraform_code")
        objective = objective.strip()
        default_objective = "General security, reliability, and maintainability review"
        if len(objective) > 2_000:
            raise ValueError("objective exceeds 2000 characters")
        return self.ask(
            "Perform a read-only Terraform review against approved enterprise Azure standards. "
            "Do not claim that the code was executed. Return findings by severity, cite applicable "
            "standards, and propose a minimal patch when evidence is available.\n\n"
            f"Objective:\n{objective or default_objective}"
            f"\n\nTerraform:\n```hcl\n{terraform_code}\n```"
        )

    def find_runbook(self, incident: str) -> str:
        incident = self._validated(incident, "incident")
        return self.ask(
            "Find the approved operational runbook relevant to this incident. Return "
            "prerequisites, "
            "diagnostic steps, escalation conditions, and source citations. Never invent commands "
            "or procedures that are absent from the knowledge base.\n\n"
            f"Incident:\n{incident}"
        )

    def explain_azure_error(self, error: str, context: str = "") -> str:
        error = self._validated(error, "error")
        context = context.strip()
        if len(context) > 5_000:
            raise ValueError("context exceeds 5000 characters")
        return self.ask(
            "Explain this Azure error using approved troubleshooting guidance. Separate verified "
            "causes from hypotheses, provide safe diagnostic steps, and cite sources. "
            "Do not request "
            "or reproduce credentials.\n\n"
            f"Error:\n{error}\n\nContext:\n{context or 'No additional context provided'}"
        )
