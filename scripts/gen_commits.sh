#!/usr/bin/env bash
# Генерирует N тестовых коммитов в ветке bench и ждёт завершения обоих пайплайнов после каждого.
# Профиль как в модели: 10% общий код (protos/), иначе 1/2/3/5 сервисов с вероятностями 60/25/10/5.
# Требуется: git, gh (авторизован), запущено в корне клона вашего форка.
set -euo pipefail
N="${1:-40}"
SERVICES=(adservice cartservice checkoutservice currencyservice emailservice frontend paymentservice productcatalogservice recommendationservice shippingservice)
git checkout -B bench >/dev/null 2>&1
for i in $(seq 1 "$N"); do
  r=$((RANDOM % 100))
  if   (( r < 10 )); then kind=shared; echo "// bench $i" >> protos/demo.proto
  else
    r=$((RANDOM % 100))
    if   (( r < 60 )); then k=1; elif (( r < 85 )); then k=2; elif (( r < 95 )); then k=3; else k=5; fi
    kind=$k
    for s in $(printf '%s\n' "${SERVICES[@]}" | shuf -n "$k"); do
      if [[ -f "src/$s/Dockerfile" ]]; then d="src/$s"; else d="src/$s/src"; fi
      echo "$i $(date +%s)" > "$d/.bench"
    done
  fi
  git add -A; git commit -qm "bench #$i kind=$kind"
  git push -q origin bench
  echo "[$i/$N] kind=$kind pushed, waiting..."
  sleep 20
  while [[ -n "$(gh run list --branch bench --status in_progress --status queued --json databaseId -q '.[].databaseId')" ]]; do sleep 15; done
done
