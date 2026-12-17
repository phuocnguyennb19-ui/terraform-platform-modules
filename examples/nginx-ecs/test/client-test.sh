#!/usr/bin/env bash
# Client-side smoke test: client -> ALB (HTTP redirect, HTTPS with certificate verification) -> nginx.
# Usage: ./client-test.sh <hostname> [alb-address] [ca-file]
#   hostname     public name on the ALB certificate, e.g. web.example.com
#   alb-address  optional host[:port] to connect to instead of DNS (e.g. the ALB DNS name before the record exists)
#   ca-file      optional CA bundle, only for a private/self-signed certificate
# Exit code is the number of failed checks.
set -uo pipefail

host="${1:?usage: $0 <hostname> [alb-address] [ca-file]}"
addr="${2:-}"
ca="${3:-}"

args=(--silent --show-error --max-time 10)
if [[ -n "$addr" ]]; then
  ip_or_name="${addr%%:*}"
  port="${addr##*:}"; [[ "$port" == "$addr" ]] && port=""
  if [[ ! "$ip_or_name" =~ ^[0-9.]+$ ]]; then
    ip_or_name="$(dig +short "$ip_or_name" | grep -E '^[0-9.]+$' | head -1)"
  fi
  args+=(--connect-to "${host}:443:${ip_or_name}:${port:-443}" --connect-to "${host}:80:${ip_or_name}:${port:-80}")
fi
[[ -n "$ca" ]] && args+=(--cacert "$ca")

fail=0
check() { # name expected actual
  if [[ "$2" == "$3" ]]; then echo "PASS  $1 ($3)"; else echo "FAIL  $1: expected $2, got $3"; fail=$((fail + 1)); fi
}

code=$(curl "${args[@]}" -o /dev/null -w '%{http_code}' "http://${host}/")
check "HTTP redirects to HTTPS" 301 "$code"

loc=$(curl "${args[@]}" -o /dev/null -w '%{redirect_url}' "http://${host}/")
check "redirect target" "https://${host}/" "$loc"

code=$(curl "${args[@]}" -o /tmp/nginx-body.$$ -w '%{http_code}' "https://${host}/")
check "HTTPS (certificate verified) reaches nginx" 200 "$code"
grep -q '<title>Welcome to nginx!</title>' /tmp/nginx-body.$$ && title=ok || title=missing
check "nginx welcome page" ok "$title"
rm -f /tmp/nginx-body.$$

ok=0
for _ in $(seq 20); do
  [[ "$(curl "${args[@]}" -o /dev/null -w '%{http_code}' "https://${host}/")" == 200 ]] && ok=$((ok + 1))
done
check "20 consecutive requests" 20 "$ok"

code=$(curl "${args[@]}" -o /dev/null -w '%{http_code}' "https://${host}/does-not-exist")
check "unknown path answered by nginx" 404 "$code"

if curl "${args[@]}" --tls-max 1.1 -o /dev/null "https://${host}/" 2>/dev/null; then r=accepted; else r=rejected; fi
check "TLS 1.1 rejected by the ALB policy" rejected "$r"

exit "$fail"
