"""Fail when a saved Terraform plan changes anything outside the pipeline module."""

from __future__ import annotations

import json
import sys

ALLOWED_PREFIX = "module.terraform_pipeline."
FORBIDDEN_TYPES = frozenset(
    {
        "aws_nat_gateway",
        "aws_eip",
        "aws_db_instance",
        "aws_db_subnet_group",
        "aws_budgets_budget",
        "aws_quicksight_account_subscription",
        "aws_cognito_user_pool",
        "aws_bedrockagent_knowledge_base",
        "aws_bedrockagentcore_harness",
        "aws_bedrockagentcore_gateway",
    }
)


def violations(plan: dict) -> list[str]:
    found: list[str] = []
    for change in plan.get("resource_changes") or []:
        if change.get("mode") != "managed":
            continue
        actions = (change.get("change") or {}).get("actions") or []
        if actions == ["no-op"]:
            continue
        address = change.get("address", "")
        resource_type = change.get("type", "")
        outside = not address.startswith(ALLOWED_PREFIX)
        forbidden = resource_type in FORBIDDEN_TYPES
        if outside or forbidden:
            found.append(f"{address} ({', '.join(actions)})")
    return found


def main() -> int:
    plan = json.load(sys.stdin)
    found = violations(plan)
    if found:
        print("Refusing to apply. The plan is limited to module.terraform_pipeline.")
        for line in found:
            print(line)
        return 1
    print("Plan stays inside module.terraform_pipeline.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
