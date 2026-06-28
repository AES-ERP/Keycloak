#!/usr/bin/env bash
# AWS(Fargate) Keycloak용 — preferred_username=employee_number(사번) 매퍼 + tenancy 속성 재적용.
# 원본(apply-preferred-username-mapper.sh)은 docker exec 로 로컬 KC 컨테이너를 쓰지만,
# Fargate엔 docker exec 불가 → 로컬 keycloak 이미지를 '도구 컨테이너'로 띄워 원격 KC REST(공개 URL)를 친다.
# realm overwrite 때마다 kcadm 매퍼가 날아가므로 import 직후 한 번 돌린다. 멱등(재실행 안전).
set -euo pipefail

# ============================ 변수(필요시 override) ============================
KC_SERVER="${KC_SERVER:-https://gotcha-erp.com/auth}"   # 공개 KC base (relative path /auth 포함)
REALM="${REALM:-pkm-erp}"
KC_ADMIN="${KC_ADMIN:-admin}"                            # KC master realm 관리자 username
: "${KC_ADMIN_PW:?KC_ADMIN_PW 에 KC master 관리자 비밀번호를 넣어 실행하세요}"
KC_IMAGE="${KC_IMAGE:-quay.io/keycloak/keycloak:26.2.5}" # 도구용 로컬 이미지(원격 KC와 버전 맞춤)
KCADM="/opt/keycloak/bin/kcadm.sh"
NEW_MAPPER_NAME="preferred_username-from-empno"
FALLBACK_MAPPER_NAME="preferred_username-username-fallback"

CLIENTS=("erp-gateway" "pkm-mobile" "aichat" "pkm-backend")
SVC_ACCT_CLIENTS=("aichat" "pkm-backend")
USER_MAP=(
  "t_admin:ADMIN:HQ:WH-HQ-001"
  "t_hqmanager:HQ001:HQ:WH-HQ-001"
  "t_hqstaff:HQ002:HQ:WH-HQ-001"
  "t_branchmanager:BR001:BRANCH:WH-BR-001"
  "t_branchstaff:BR002:BRANCH:WH-BR-001"
)

# ============================ 도구 컨테이너(원격 kcadm) ============================
command -v python3 >/dev/null 2>&1 || { echo "!! HOST에 python3 필요"; exit 1; }
TOOL="kctool-$$"
echo "==> 도구 컨테이너 기동($KC_IMAGE) — 원격 KC: $KC_SERVER / realm: $REALM"
docker run -d --name "$TOOL" --entrypoint sleep "$KC_IMAGE" infinity >/dev/null
trap 'docker rm -f "$TOOL" >/dev/null 2>&1 || true' EXIT

kc() { docker exec -i "$TOOL" "$KCADM" "$@"; }
first_line() { local s; s="$(tr -d '\r')"; printf '%s' "${s%%$'\n'*}"; }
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

# ============================ 1) 원격 master 인증 ============================
echo "==> [1/5] 원격 master realm 관리자 인증"
docker exec -i "$TOOL" "$KCADM" config credentials \
  --server "$KC_SERVER" --realm master --user "$KC_ADMIN" --password "$KC_ADMIN_PW" >/dev/null
echo "    OK"

# ============================ 2) 사용자 attribute set + read-back ============================
echo "==> [2/5] unmanagedAttributePolicy=ADMIN_EDIT 보장"
prof="$(kc get users/profile -r "$REALM" 2>/dev/null || echo '{}')"
printf '%s' "$prof" | python3 -c '
import sys,json
try: d=json.load(sys.stdin)
except Exception: d={}
d["unmanagedAttributePolicy"]="ADMIN_EDIT"
print(json.dumps(d))
' | kc update users/profile -r "$REALM" -f - >/dev/null && echo "    set ADMIN_EDIT" || echo "    (정책 설정 실패 — read-back로 확인)"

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
  [ "$got" = "$emp|$ttype|$tcode" ] || { echo "    !! $uname read-back 불일치: 기대=$emp|$ttype|$tcode 실제=$got"; exit 1; }
  echo "    OK $uname -> $got"
done

# ============================ 3) 충돌 소스 제거(모든 client-scope) ============================
echo "==> [3/5] 모든 client-scope 에서 preferred_username 매퍼 제거"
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
    echo "    removed scope-level mapper: scope=$sid mapper=$mid"
  done
done

# ============================ 4) 대상 client 매퍼(멱등, create-before-delete) ============================
echo "==> [4/5] 대상 client 에 employee_number 매퍼 적용"
for c in "${CLIENTS[@]}"; do
  echo "  -- client: $c"
  cid="$(cid_of "$c")"
  if [ -z "$cid" ]; then echo "    !! $c : not found (skip)"; continue; fi
  before="$(kc get "clients/$cid/protocol-mappers/models" -r "$REALM")"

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
    docker exec -i "$TOOL" "$KCADM" create "clients/$cid/protocol-mappers/models" -r "$REALM" -f - >/dev/null <<EOF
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
    echo "    keep existing employee_number mapper"
  fi

  # 모든 client 에 username 폴백(priority=10). username==사번이라 폴백 값도 항상 사번.
  # employee_number 누락 시에도 preferred_username 이 비지 않아 oauth2 로그인 실패를 영구 차단.
    exists_fb="$(printf '%s' "$before" | FB="$FALLBACK_MAPPER_NAME" python3 -c '
import sys,os,json
fb=os.environ["FB"]
for m in json.load(sys.stdin):
    if m.get("name")==fb: print(m["id"]); break
')"
    if [ -z "$exists_fb" ]; then
      docker exec -i "$TOOL" "$KCADM" create "clients/$cid/protocol-mappers/models" -r "$REALM" -f - >/dev/null <<EOF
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
      echo "    created $FALLBACK_MAPPER_NAME (username fallback)"
    else
      echo "    keep existing fallback"
    fi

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
    echo "    removed duplicate mapper: $mid"
  done
done

# ============================ 5) 검증(매퍼 배치 교차확인) ============================
echo "==> [5/5] 검증 — client별 preferred_username 매퍼"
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
              "(priority=%s)"%cfg.get("priority"))
print("     preferred_username 매퍼 수:",n)
'
done
echo "==> DONE — 사용자 재로그인(세션 갱신) 후 챗봇 '내 작업 이력' 재시도"
