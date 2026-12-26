#!/usr/bin/env bash
# Read-only LOQTA preflight. Does not deploy, invoke functions, or delete data.
set -euo pipefail
P=nashwanapp-8c598
WORK="$HOME/loqta-firebase-review"
mkdir -p "$WORK"
echo "LOQTA preflight — $P (read-only)"
TOKEN="$(gcloud auth print-access-token --quiet)"
api() { curl --fail --silent --show-error -H "Authorization: Bearer $TOKEN" "$@"; }
RULESET="$(api "https://firebaserules.googleapis.com/v1/projects/$P/releases/cloud.firestore" | python3 -c 'import json,sys; print(json.load(sys.stdin)["rulesetName"])')"
api "https://firebaserules.googleapis.com/v1/$RULESET" | python3 -c 'import json,sys; f=json.load(sys.stdin)["source"]["files"]; assert len(f)==1; print(f[0]["content"],end="")' > "$WORK/current.rules"
printf 'RULES_SHA256='
sha256sum "$WORK/current.rules" | cut -d' ' -f1
gcloud functions list --project="$P" --filter='name:processPendingAccountDeletions OR name:adminDeleteUserCompletely' --format=json > "$WORK/functions.json"
python3 - "$WORK/functions.json" <<'PY'
import json,sys
fs=json.load(open(sys.argv[1]))
for f in fs:
    print("FUNCTION",f.get("name"),"runtime:",f.get("runtime",f.get("buildConfig",{}).get("runtime","unknown")),"status:",f.get("status",f.get("state","unknown")))
if len(fs)!=2: print("STOP: both existing functions were not verified.")
PY
echo "SCHEDULER (existing job; no invocation)"
gcloud scheduler jobs list --project="$P" --location=us-central1 --filter='name:firebase-schedule-processPendingAccountDeletions' --format='table(name,state,schedule,timeZone,scheduleTime)' || echo 'STOP: scheduler status not verified'
echo "ACCOUNT DELETION QUEUE (aggregate count only)"
if api -H 'Content-Type: application/json' -X POST -d '{"structuredAggregationQuery":{"structuredQuery":{"from":[{"collectionId":"users"}],"where":{"fieldFilter":{"field":{"fieldPath":"accountDeletionPending"},"op":"EQUAL","value":{"booleanValue":true}}}},"aggregations":[{"alias":"pending","count":{}}]}}' "https://firestore.googleapis.com/v1/projects/$P/databases/(default)/documents:runAggregationQuery" > "$WORK/pending-count.json"; then
  python3 - "$WORK/pending-count.json" <<'PY'
import json,sys
results=json.load(open(sys.argv[1]))
values=[r.get("result",{}).get("aggregateFields",{}).get("pending",{}).get("integerValue") for r in results]
values=[v for v in values if v is not None]
print("PENDING_ACCOUNT_DELETIONS="+str(values[-1]) if values else "STOP: pending count not verified")
PY
else
  echo 'STOP: queue count not verified.'
fi
unset TOKEN
echo "Preflight complete. No production changes made."
