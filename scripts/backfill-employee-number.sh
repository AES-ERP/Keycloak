#!/usr/bin/env bash
# 기존 유저 백필: employee_number 속성이 없는 유저에 username(=사번) 값을 채운다.
#
# 배경: preferred_username 매퍼(preferred_username-from-empno)가 employee_number 속성을 읽는데,
# 앱(userbackend)이 그 속성을 안 박던 시기에 만들어진 유저는 값이 비어 게이트웨이 oauth2 로그인이
# invalid_user_info_response 로 실패했다. createUser 가 employee_number 를 박도록 고쳤지만(향후 유저),
# 이미 생성된 유저는 이 스크립트로 메운다. (username 폴백 매퍼가 토큰 레벨에선 이미 막아주지만,
# employee_number 를 주 소스로 되돌리고 데이터 정합을 맞추기 위함.) 멱등(재실행 안전).
#
# 모든 JSON 파싱은 HOST python3 로 한다(KC 이미지엔 python3 없음).
set -euo pipefail

KC_CONTAINER="${KC_CONTAINER:-gotcha-keycloak}"   # 단독 compose 면: KC_CONTAINER=pkm-keycloak
REALM="${REALM:-pkm-erp}"
KCADM="/opt/keycloak/bin/kcadm.sh"

kc() { docker exec -i "$KC_CONTAINER" "$KCADM" "$@"; }

echo "==> 컨테이너: $KC_CONTAINER / realm: $REALM"
command -v python3 >/dev/null 2>&1 || { echo "    !! HOST 에 python3 필요"; exit 1; }
docker inspect -f '{{.State.Running}}' "$KC_CONTAINER" >/dev/null 2>&1 \
  || { echo "    !! 컨테이너 '$KC_CONTAINER' 미실행 (KC_CONTAINER 확인)"; exit 1; }

echo "==> [1/3] master realm 관리자 인증"
docker exec -i "$KC_CONTAINER" bash -lc '
  "'"$KCADM"'" config credentials \
    --server http://localhost:8080 --realm master \
    --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD"
' >/dev/null
echo "    OK"

echo "==> [2/3] unmanagedAttributePolicy=ADMIN_EDIT 보장(employee_number 거부 방지)"
prof="$(kc get users/profile -r "$REALM" 2>/dev/null || echo '{}')"
printf '%s' "$prof" | python3 -c '
import sys,json
try: d=json.load(sys.stdin)
except Exception: d={}
d["unmanagedAttributePolicy"]="ADMIN_EDIT"
print(json.dumps(d))
' | kc update users/profile -r "$REALM" -f - >/dev/null && echo "    set ADMIN_EDIT" \
  || echo "    (정책 설정 실패 — 계속 진행, set 단계서 확인)"

echo "==> [3/3] employee_number 누락 유저 백필(= username)"
# id \t username \t employee_number(빈문자열이면 누락) 출력
kc get users -r "$REALM" -q max=2000 --fields id,username,attributes \
| python3 -c '
import sys,json
for u in json.load(sys.stdin):
    a=u.get("attributes") or {}
    emp=(a.get("employee_number") or [None])[0]
    print("%s\t%s\t%s" % (u.get("id"), u.get("username") or "", emp or ""))
' | while IFS=$'\t' read -r uid uname emp; do
  [ -z "$uid" ] || [ -z "$uname" ] && continue
  if [ -n "$emp" ]; then
    echo "    skip $uname (employee_number=$emp)"
    continue
  fi
  # 나머지 attribute(tenancy 등) 보존 — kcadm 의 -s attributes.X 는 부분 병합.
  kc update "users/$uid" -r "$REALM" \
    -s "attributes.employee_number=[\"$uname\"]" >/dev/null
  # read-back 검증
  got="$(kc get "users/$uid" -r "$REALM" | python3 -c '
import sys,json
d=json.load(sys.stdin); a=d.get("attributes") or {}
print((a.get("employee_number") or [None])[0])
')"
  if [ "$got" = "$uname" ]; then
    echo "    set  $uname -> employee_number=$uname"
  else
    echo "    !! $uname 백필 실패: 기대=$uname 실제=$got"; exit 1
  fi
done

echo "==> DONE"
