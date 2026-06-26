#!/usr/bin/env bash
# Keycloak: preferred_username 클레임을 employee_number(사번)로 매핑(라이브 적용·kcadm).
# realm-export.json 수정은 --import-realm 의 IGNORE_EXISTING 때문에 기존 realm 에 반영되지 않으므로
# 이 스크립트가 유일한 적용 경로다. fresh import 후에도 이 스크립트를 한 번 돌려야 한다. 멱등(재실행 안전).
#
# 핵심 설계(적대 검수 + realm-export 실측 반영):
#  - KC 26.2.5 에서 username->preferred_username 매퍼는 클라이언트 전용이 아니라 '공유 기본 client scope'
#    (basic/profile, --import-realm 시 자동 프로비저닝)에 들어 있다. realm-export 에는 clientScopes 키가 없다.
#    => claim.name=preferred_username 을 쓰는 매퍼를 '모든 client-scope'에서 제거한 뒤 대상 client 에
#       employee_number 매퍼를 dedicated 로 둔다. 경쟁 소스를 0 으로 만들어 priority 의존 없이 결정적으로.
#  - unmanagedAttributePolicy 가 realm 에 미설정(=DISABLED)이라 kcadm 로 넣은 employee_number 가 조용히
#    거부될 수 있다 => 먼저 ADMIN_EDIT 로 켠다. (read-back 으로 실제 반영도 강제 확인)
#  - 모든 JSON 파싱/디코드는 HOST python3 로 한다(KC 이미지엔 curl/python3/jq 없음). 토큰검증 curl 도 HOST.
#  - service account(aichat/pkm-backend)는 employee_number 가 없어 공유 username 매퍼 제거 시 토큰의
#    preferred_username 이 사라진다 => 해당 client 엔 username 폴백 매퍼(낮은 priority)도 둔다.
#  - 사용자 attribute 는 employee_number/tenancy_type/tenancy_code 모두 명시(머지 안전) 후 GET read-back.
#  - create-before-delete 로 어떤 중단에도 client 의 preferred_username 소스가 0 이 되지 않게 한다.
set -euo pipefail

# ============================ 변수 ============================
KC_CONTAINER="${KC_CONTAINER:-gotcha-keycloak}"   # 단독 compose 면: KC_CONTAINER=pkm-keycloak
REALM="${REALM:-pkm-erp}"
KCADM="/opt/keycloak/bin/kcadm.sh"
KC_HOST_PORT="${KC_HOST_PORT:-}"                   # 토큰검증용 HOST published 포트. 미지정 시 자동탐지.
NEW_MAPPER_NAME="preferred_username-from-empno"
FALLBACK_MAPPER_NAME="preferred_username-username-fallback"

# 이 realm 의 토큰 소비 client 전체(realm 에 client 4개뿐).
CLIENTS=("erp-gateway" "pkm-mobile" "aichat" "pkm-backend")
SVC_ACCT_CLIENTS=("aichat" "pkm-backend")         # service-account 토큰을 내는 client(username 폴백 대상)

# username -> employee_number : tenancy_type : tenancy_code (tenancy 보존/명시 set)
USER_MAP=(
  "t_admin:ADMIN:HQ:WH-HQ-001"
  "t_hqmanager:HQ001:HQ:WH-HQ-001"
  "t_hqstaff:HQ002:HQ:WH-HQ-001"
  "t_branchmanager:BR001:BRANCH:WH-BR-001"
  "t_branchstaff:BR002:BRANCH:WH-BR-001"
)

kc() { docker exec -i "$KC_CONTAINER" "$KCADM" "$@"; }
# CSV 단일컬럼 첫 줄 안전 추출(head 미사용 → SIGPIPE/pipefail abort 회피).
first_line() { local s; s="$(tr -d '\r')"; printf '%s' "${s%%$'\n'*}"; }
# clientId 정확매칭으로 cid 추출(contains 오매칭 방지).
cid_of() {
  kc get clients -r "$REALM" -q "clientId=$1" --fields id,clientId --format csv --noquotes \
    | tr -d '\r' | python3 -c '
import sys
t=sys.argv[1]
for line in sys.stdin:
    line=line.rstrip("\n")
    if not line: continue
    p=line.rsplit(",",1)
    if len(p)==2 and p[1]==t: print(p[0]); break
' "$1"
}

echo "==> 컨테이너: $KC_CONTAINER / realm: $REALM"

# ============================ 0) 사전 점검 ============================
echo "==> [0/5] 사전 점검(컨테이너 가동 / 호스트 python3)"
docker inspect -f '{{.State.Running}}' "$KC_CONTAINER" >/dev/null 2>&1 \
  || { echo "    !! 컨테이너 '$KC_CONTAINER' 가 실행 중이 아닙니다. (KC_CONTAINER 확인)"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "    !! HOST 에 python3 가 필요합니다."; exit 1; }

# ============================ 1) 인증 ============================
echo "==> [1/5] master realm 관리자 인증"
docker exec -i "$KC_CONTAINER" bash -lc '
  "'"$KCADM"'" config credentials \
    --server http://localhost:8080 --realm master \
    --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD"
' >/dev/null
echo "    OK"

# ============================ 2) 사용자 attribute set + read-back ============================
echo "==> [2/5] unmanagedAttributePolicy 를 ADMIN_EDIT 로 보장(employee_number 거부 방지)"
prof="$(kc get users/profile -r "$REALM" 2>/dev/null || echo '{}')"
printf '%s' "$prof" | python3 -c '
import sys,json
try: d=json.load(sys.stdin)
except Exception: d={}
cur=d.get("unmanagedAttributePolicy")
sys.stderr.write("    before = %s\n"%(cur or "DISABLED"))
d["unmanagedAttributePolicy"]="ADMIN_EDIT"
print(json.dumps(d))
' | kc update users/profile -r "$REALM" -f - >/dev/null && echo "    set ADMIN_EDIT" \
  || echo "    (정책 설정 실패 — read-back 으로 확인)"

echo "==> [2/5] 사용자 5명 employee_number / tenancy_type / tenancy_code set + read-back"
for row in "${USER_MAP[@]}"; do
  IFS=":" read -r uname emp ttype tcode <<<"$row"
  uid="$(kc get users -r "$REALM" -q "username=$uname" -q exact=true --fields id --format csv --noquotes | first_line)"
  if [ -z "$uid" ]; then echo "    !! $uname : user not found (skip)"; continue; fi
  kc update "users/$uid" -r "$REALM" \
    -s "attributes.employee_number=[\"$emp\"]" \
    -s "attributes.tenancy_type=[\"$ttype\"]" \
    -s "attributes.tenancy_code=[\"$tcode\"]" >/dev/null
  got="$(kc get "users/$uid" -r "$REALM" | python3 -c '
import sys,json
d=json.load(sys.stdin); a=d.get("attributes") or {}
g=lambda k:(a.get(k) or [None])[0]
print("%s|%s|%s"%(g("employee_number"),g("tenancy_type"),g("tenancy_code")))
')"
  if [ "$got" != "$emp|$ttype|$tcode" ]; then
    echo "    !! $uname read-back 불일치: 기대=$emp|$ttype|$tcode 실제=$got"; exit 1
  fi
  echo "    OK $uname ($uid) -> $got"
done

# ============================ 3) 충돌 소스 제거(모든 client-scope) ============================
echo "==> [3/5] 모든 client-scope 에서 preferred_username 매퍼 제거(공유 username 매퍼 포함)"
scope_ids="$(kc get client-scopes -r "$REALM" --fields id --format csv --noquotes | tr -d '\r')"
for sid in $scope_ids; do
  [ -z "$sid" ] && continue
  sjson="$(kc get "client-scopes/$sid/protocol-mappers/models" -r "$REALM" 2>/dev/null || echo '[]')"
  rm_ids="$(printf '%s' "$sjson" | python3 -c '
import sys,json
try: ms=json.load(sys.stdin)
except Exception: ms=[]
for m in ms:
    cfg=m.get("config",{}) or {}
    if cfg.get("claim.name")=="preferred_username" and m.get("protocolMapper") in (
        "oidc-usermodel-property-mapper","oidc-usermodel-attribute-mapper"):
        print(m["id"])
')"
  for mid in $rm_ids; do
    [ -z "$mid" ] && continue
    kc delete "client-scopes/$sid/protocol-mappers/models/$mid" -r "$REALM" >/dev/null
    echo "    removed scope-level preferred_username mapper: scope=$sid mapper=$mid"
  done
done

# ============================ 4) 대상 client 매퍼(멱등, create-before-delete) ============================
echo "==> [4/5] 대상 client 에 employee_number 매퍼 적용(create-before-delete)"
for c in "${CLIENTS[@]}"; do
  echo "  -- client: $c"
  cid="$(cid_of "$c")"
  if [ -z "$cid" ]; then echo "    !! $c : client not found (skip)"; continue; fi
  echo "    cid=$cid"

  before="$(kc get "clients/$cid/protocol-mappers/models" -r "$REALM")"

  # 4a) employee_number 매퍼 먼저 생성(없을 때만) → 어떤 중단에도 소스 0 방지.
  exists_new="$(printf '%s' "$before" | python3 -c '
import sys,json
for m in json.load(sys.stdin):
    cfg=m.get("config",{}) or {}
    if (m.get("protocolMapper")=="oidc-usermodel-attribute-mapper"
        and cfg.get("claim.name")=="preferred_username"
        and cfg.get("user.attribute")=="employee_number"):
        print(m["id"]); break
')"
  if [ -z "$exists_new" ]; then
    docker exec -i "$KC_CONTAINER" "$KCADM" create "clients/$cid/protocol-mappers/models" -r "$REALM" -f - >/dev/null <<EOF
{
  "name": "$NEW_MAPPER_NAME",
  "protocol": "openid-connect",
  "protocolMapper": "oidc-usermodel-attribute-mapper",
  "consentRequired": false,
  "config": {
    "user.attribute": "employee_number",
    "claim.name": "preferred_username",
    "jsonType.label": "String",
    "access.token.claim": "true",
    "id.token.claim": "true",
    "userinfo.token.claim": "true",
    "introspection.token.claim": "true",
    "priority": "100"
  }
}
EOF
    echo "    created $NEW_MAPPER_NAME"
  else
    echo "    keep existing employee_number mapper: $exists_new"
  fi

  # 4b) 모든 client 에 username 폴백(priority=10)도 둔다.
  #     username==사번이라 폴백 값도 항상 사번. employee_number(priority=100)가 있으면 그게 이기고,
  #     없으면(앱 누락/신규 유저) username 이 채워 preferred_username 이 비지 않는다 →
  #     게이트웨이 oauth2 invalid_user_info_response(로그인 실패/💿 404/루프) 영구 차단.
  #     (service-account 는 username 이 client명이라 원래도 이 폴백이 유일 소스.)
    exists_fb="$(printf '%s' "$before" | FB="$FALLBACK_MAPPER_NAME" python3 -c '
import sys,os,json
fb=os.environ["FB"]
for m in json.load(sys.stdin):
    if m.get("name")==fb: print(m["id"]); break
')"
    if [ -z "$exists_fb" ]; then
      docker exec -i "$KC_CONTAINER" "$KCADM" create "clients/$cid/protocol-mappers/models" -r "$REALM" -f - >/dev/null <<EOF
{
  "name": "$FALLBACK_MAPPER_NAME",
  "protocol": "openid-connect",
  "protocolMapper": "oidc-usermodel-property-mapper",
  "consentRequired": false,
  "config": {
    "user.attribute": "username",
    "claim.name": "preferred_username",
    "jsonType.label": "String",
    "access.token.claim": "true",
    "id.token.claim": "true",
    "userinfo.token.claim": "true",
    "introspection.token.claim": "true",
    "priority": "10"
  }
}
EOF
      echo "    created $FALLBACK_MAPPER_NAME (username fallback, priority=10)"
    else
      echo "    keep existing username fallback: $exists_fb"
    fi

  # 4c) 우리 두 매퍼 외에 preferred_username 을 내는 잉여 dedicated 매퍼 제거(중복 충돌 정리).
  after="$(kc get "clients/$cid/protocol-mappers/models" -r "$REALM")"
  dup_ids="$(printf '%s' "$after" | NM="$NEW_MAPPER_NAME" FB="$FALLBACK_MAPPER_NAME" python3 -c '
import sys,os,json
keep=(os.environ["NM"],os.environ["FB"])
for m in json.load(sys.stdin):
    cfg=m.get("config",{}) or {}
    if (cfg.get("claim.name")=="preferred_username" and m.get("name") not in keep
        and m.get("protocolMapper") in ("oidc-usermodel-property-mapper","oidc-usermodel-attribute-mapper")):
        print(m["id"])
')"
  for mid in $dup_ids; do
    [ -z "$mid" ] && continue
    kc delete "clients/$cid/protocol-mappers/models/$mid" -r "$REALM" >/dev/null
    echo "    removed duplicate dedicated preferred_username mapper: $mid"
  done
done

# ============================ 5) 검증 ============================
echo "==> [5/5] 검증"
# 5a) 매퍼 배치 교차확인.
for c in "${CLIENTS[@]}"; do
  cid="$(cid_of "$c")"
  [ -z "$cid" ] && { echo "  == $c == (not found)"; continue; }
  echo "  == $c =="
  kc get "clients/$cid/protocol-mappers/models" -r "$REALM" | python3 -c '
import sys,json
n=0
for m in json.load(sys.stdin):
    cfg=m.get("config",{}) or {}
    if cfg.get("claim.name")=="preferred_username":
        n+=1
        print("    ",m["name"],":",m.get("protocolMapper"),cfg.get("user.attribute"),
              "-> preferred_username (priority=%s)"%cfg.get("priority"))
print("     preferred_username 매퍼 수:",n)
'
done

# 5b) 행위 검증: pkm-mobile password grant → 실제 토큰 디코드(HOST curl/python3).
if [ -z "$KC_HOST_PORT" ]; then
  KC_HOST_PORT="$(docker port "$KC_CONTAINER" 8080 2>/dev/null | first_line | sed 's/.*://' | tr -d '[:space:]')"
fi
VERIFY_USER="${VERIFY_USER:-t_branchstaff}"
EXPECT_EMP="${EXPECT_EMP:-BR002}"
VERIFY_PW="${VERIFY_PW:-}"
if [ -z "$VERIFY_PW" ] && [ -t 0 ]; then
  read -r -s -p "    행위검증 password ($VERIFY_USER) [Enter=건너뜀]: " VERIFY_PW || true; echo
fi

if [ -z "${KC_HOST_PORT:-}" ]; then
  echo "    [SKIP] published 포트 미탐지(KC_HOST_PORT 지정 시 행위검증 가능). 매퍼 배치는 5a 로 확인됨."
elif ! command -v curl >/dev/null 2>&1; then
  echo "    [SKIP] HOST 에 curl 없음(KC_HOST_PORT=$KC_HOST_PORT). 매퍼 배치는 5a 로 확인됨."
elif [ -z "$VERIFY_PW" ]; then
  echo "    [SKIP] VERIFY_PW 미제공(비대화식). 재로그인 후 새 토큰으로 수동확인 권장."
else
  echo "    행위검증: http://localhost:$KC_HOST_PORT (pkm-mobile, $VERIFY_USER -> 기대 $EXPECT_EMP)"
  resp="$(curl -s -X POST "http://localhost:$KC_HOST_PORT/realms/$REALM/protocol/openid-connect/token" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    -d grant_type=password -d client_id=pkm-mobile -d scope=openid \
    --data-urlencode "username=$VERIFY_USER" --data-urlencode "password=$VERIFY_PW" || true)"
  printf '%s' "$resp" | EXPECT_EMP="$EXPECT_EMP" python3 -c '
import sys,os,json,base64
tok=json.load(sys.stdin)
at=tok.get("access_token")
if not at:
    print("    NO access_token:",json.dumps(tok)[:300]); sys.exit(1)
p=at.split(".")[1]
d=json.loads(base64.urlsafe_b64decode(p+"="*(-len(p)%4)))
exp=os.environ["EXPECT_EMP"]
print("    preferred_username =",d.get("preferred_username"))
print("    tenancy_type       =",d.get("tenancy_type"))
print("    tenancy_code       =",d.get("tenancy_code"))
print("    PASS" if d.get("preferred_username")==exp else "    FAIL (expected %s)"%exp)
sys.exit(0 if d.get("preferred_username")==exp else 2)
' || echo "    (행위검증 실패 — 위 출력 확인)"
fi

echo "==> DONE"

# ──────────────────────────────────────────────────────────────────────────
# 롤백(원래 동작 preferred_username=username 로 복구):
#   1) 대상 client 4개에서 이름이 preferred_username-from-empno / -username-fallback 인 매퍼 삭제
#   2) basic 스코프에 표준 username 매퍼(oidc-usermodel-attribute-mapper, user.attribute=username,
#      claim.name=preferred_username) 재생성
#   상세 명령은 docs/MR 참고. 롤백 후에도 옛 토큰엔 값이 남으니 재로그인으로 확인.
# ──────────────────────────────────────────────────────────────────────────
