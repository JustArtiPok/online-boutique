#!/usr/bin/env bash
# Определяет затронутые сервисы. Изменения в protos/ (общий код) затрагивают все сервисы.
# Использование: detect_changed.sh <before_sha> <head_sha>
set -euo pipefail
BEFORE="${1:-}"; HEAD="${2:-HEAD}"
if [[ -z "$BEFORE" || "$BEFORE" =~ ^0+$ ]]; then BEFORE="$(git rev-parse "$HEAD~1")"; fi
SERVICES=(adservice cartservice checkoutservice currencyservice emailservice frontend paymentservice productcatalogservice recommendationservice shippingservice loadgenerator)
CHANGED="$(git diff --name-only "$BEFORE" "$HEAD")"
sel=()
if grep -q '^protos/' <<<"$CHANGED"; then
  sel=("${SERVICES[@]}")
else
  for s in "${SERVICES[@]}"; do grep -q "^src/$s/" <<<"$CHANGED" && sel+=("$s"); done
fi
json="["; first=1
for s in "${sel[@]:-}"; do
  [[ -z "$s" ]] && continue
  if [[ -f "src/$s/Dockerfile" ]]; then ctx="src/$s"; else ctx="src/$s/src"; fi
  [[ $first -eq 0 ]] && json+=","; first=0
  json+="{\"name\":\"$s\",\"context\":\"$ctx\"}"
done
json+="]"
any=false; [[ $first -eq 0 ]] && any=true
echo "matrix=$json" >> "${GITHUB_OUTPUT:-/dev/stdout}"
echo "any=$any"    >> "${GITHUB_OUTPUT:-/dev/stdout}"
