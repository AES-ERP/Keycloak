# Keycloak ECS(Fargate) 이미지 — realm + 커스텀 테마를 굽는다.
# Fargate는 로컬 볼륨 bind-mount가 안 돼서, compose처럼 ./keycloak·./themes 를 못 붙인다 → 이미지에 포함.
# DB/hostname/admin 등 환경별 값은 이미지에 굽지 않고 ECS task def env로 주입(기동 시 start가 auto-build).
# 빌드 컨텍스트 = 이 디렉토리(keycloak/keycloak): realm-export.json·themes/ 가 옆에 있어야 한다.
FROM quay.io/keycloak/keycloak:26.2.5

# realm 자동 import — start --import-realm 시 /opt/keycloak/data/import/*.json 로드
COPY realm-export.json /opt/keycloak/data/import/realm-export.json

# 커스텀 로그인 테마(pkm). 테마는 DB가 아니라 파일이라 이미지에 있어야 realm의 loginTheme=pkm 이 적용됨
COPY themes/ /opt/keycloak/themes/

ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
CMD ["start", "--import-realm"]
