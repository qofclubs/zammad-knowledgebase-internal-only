#!/usr/bin/env bash
# Anonymous checks against a live Zammad. Run after installing the package and restarting Zammad.
#
# Usage: BASE=https://zammad.example.com ./smoke-test.sh [answer-path] [attachment-id]
#   BASE           your Zammad URL (required)
#   LOCALE         help site locale (default: en-us)
#   answer-path    e.g. /help/en-us/12-some-category/66-some-answer
#   attachment-id  id of a file attached to a KB answer
set -u
: "${BASE:?set BASE to your Zammad URL, e.g. BASE=https://zammad.example.com}"
BASE=${BASE%/}
LOCALE=${LOCALE:-en-us}
fail=0

check() { # name expected-status-regex method path [json-body]
  local got
  if [ "$3" = POST ]; then
    got=$(curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d "$5" "$BASE$4")
  else
    got=$(curl -s -o /dev/null -w '%{http_code}' "$BASE$4")
  fi
  if [[ "$got" =~ ^($2)$ ]]; then echo "ok    $1 ($got)"; else echo "FAIL  $1: got $got, want $2"; fail=1; fi
}

check "help index"     302 GET  "/help/$LOCALE"
check "help root feed" 302 GET  "/help/$LOCALE/feed"
check "help tag"       302 GET  "/help/$LOCALE/tag/x"
[ -n "${1:-}" ] && check "help answer" 302 GET "$1"
check "kb search api"  401 POST /api/v1/knowledge_bases/search '{"query":"a"}'
[ -n "${2:-}" ] && check "kb attachment" '403|404' GET "/api/v1/attachments/$2"

# a 302 alone proves nothing: /help redirects to /help/<locale> even without the package
for p in /help "/help/$LOCALE"; do
  loc=$(curl -s -o /dev/null -w '%{redirect_url}' "$BASE$p")
  [[ "$loc" == *"/#login" ]] && echo "ok    $p -> $loc" || { echo "FAIL  $p redirects to '$loc', want /#login"; fail=1; }
done

exit $fail
