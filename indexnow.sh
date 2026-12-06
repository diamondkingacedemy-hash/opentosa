#!/usr/bin/env bash
# Submits the homepage + job pages first seen in the last 2 hours to IndexNow (Bing, Yandex, others).
K=$(tr -d '\r\n' < indexnow.key)
URLS=$(tr -d '\r' < data/new-urls.txt | grep . | python -c "import sys,json;print(json.dumps([l.strip() for l in sys.stdin]))")
BODY="{\"host\":\"diamondkingacedemy-hash.github.io\",\"key\":\"$K\",\"keyLocation\":\"https://diamondkingacedemy-hash.github.io/opentosa/$K.txt\",\"urlList\":$URLS}"
curl -s -o /dev/null -w "indexnow %{http_code}\n" -X POST https://api.indexnow.org/indexnow \
  -H "Content-Type: application/json; charset=utf-8" -d "$BODY"
