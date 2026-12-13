#!/usr/bin/env bash
set -euo pipefail

: "${TF_WORKSPACE:?}" "${TF_VAR_artifact_bucket:?}" "${GITHUB_SHA:?}"
case "$TF_WORKSPACE" in dev|test|prod) ;; *) exit 2 ;; esac

case "$OPERATION" in
    publish|deploy) release="$GITHUB_SHA" ;;
    rollback) release="$ROLLBACK_SHA" ;;
    *) exit 2 ;;
esac
[[ "$release" =~ ^[0-9a-f]{40}$ ]]
export TF_VAR_release_sha="$release"
if [[ -n "${ALERT_EMAIL:-}" ]]; then
    export TF_VAR_alert_email="$ALERT_EMAIL"
fi

scratch=$(mktemp -d)
trap 'rm -f -- "$scratch/app.tar.gz" "$scratch/release.tfplan"; rmdir -- "$scratch"' EXIT
bucket="$TF_VAR_artifact_bucket"
key="releases/$release/app.tar.gz"

if [[ "$OPERATION" != rollback ]]; then
    git archive --format=tar.gz --output="$scratch/app.tar.gz" "$release" app
    checksum=$(openssl dgst -sha256 -binary "$scratch/app.tar.gz" | openssl base64 -A)
    existing=$(aws s3api head-object --bucket "$bucket" --key "$key" --checksum-mode ENABLED \
        --query ChecksumSHA256 --output text 2>/dev/null) || existing=""
    if [[ -z "$existing" ]]; then
        aws s3api put-object --bucket "$bucket" --key "$key" --body "$scratch/app.tar.gz" \
            --if-none-match '*' --checksum-sha256 "$checksum" >/dev/null
    elif [[ "$existing" != "$checksum" ]]; then
        echo "Existing artifact differs from the current commit archive." >&2
        exit 1
    fi
else
    aws s3api head-object --bucket "$bucket" --key "$key" >/dev/null
fi
[[ "$OPERATION" != publish ]] || exit 0

: "${STATE_BUCKET:?}" "${LOCK_TABLE:?}" "${TF_VAR_region:?}"
tf() { terraform -chdir=infra "$@"; }
tf init -input=false -lockfile=readonly -reconfigure \
    "-backend-config=bucket=$STATE_BUCKET" "-backend-config=region=$TF_VAR_region" \
    "-backend-config=dynamodb_table=$LOCK_TABLE"

group=$(tf output -raw autoscaling_group_name)
target=$(tf output -raw target_group_arn)
old_version=$(tf output -raw launch_template_version)
refresh() {
    aws autoscaling describe-instance-refreshes --auto-scaling-group-name "$group" --max-records 1 \
        --query 'InstanceRefreshes[0].[InstanceRefreshId,Status]' --output text
}
read -r previous previous_status <<< "$(refresh)"
case "$previous_status" in Pending|InProgress|Baking|Cancelling|RollbackInProgress)
    echo "An instance refresh is still active." >&2
    exit 1 ;;
esac

tf plan -input=false -lock-timeout=60s "-var-file=env/$TF_WORKSPACE.tfvars" "-out=$scratch/release.tfplan"
tf show -json "$scratch/release.tfplan" | python tools/check_release_plan.py
tf apply -input=false -lock-timeout=60s "$scratch/release.tfplan"
new_version=$(tf output -raw launch_template_version)

if [[ "$old_version" != "$new_version" ]]; then
    refreshed=false
    for (( attempt=0; attempt<90; attempt++ )); do
        read -r current status <<< "$(refresh)"
        if [[ -n "$current" && "$current" != None && "$current" != "$previous" ]]; then
            case "$status" in
                Successful) refreshed=true; break ;;
                Failed|Cancelled|RollbackSuccessful|RollbackFailed)
                    echo "Refresh $current ended in $status. Dispatch rollback with a known-good SHA." >&2
                    exit 1 ;;
            esac
        fi
        sleep 20
    done
    [[ "$refreshed" == true ]]
fi

instances=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$group" \
    --query "AutoScalingGroups[0].Instances[?LifecycleState=='InService' && LaunchTemplate.Version=='$new_version'].InstanceId" --output text)
healthy=$(aws elbv2 describe-target-health --target-group-arn "$target" \
    --query 'TargetHealthDescriptions[?TargetHealth.State==`healthy`].Target.Id' --output text)
for instance in $instances; do
    for target_id in $healthy; do
        if [[ "$instance" == "$target_id" ]]; then
            echo "Release $release has a healthy ALB target at launch template version $new_version."
            exit 0
        fi
    done
done
echo "No healthy target is running the selected launch template version." >&2
exit 1
