"""Reject deployment plans that change anything outside the existing app fleet."""
import json
import sys

allowed = {"module.compute.aws_launch_template.app", "module.compute.aws_autoscaling_group.app"}
plan = json.load(sys.stdin)
for resource in plan.get("resource_changes", []):
    actions = resource["change"]["actions"]
    if actions in (["no-op"], ["read"]):
        continue
    if resource["address"] not in allowed or actions != ["update"]:
        sys.exit(f"Release rejected: {resource['address']} ({', '.join(actions)})")
