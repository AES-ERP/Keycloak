<#--
  PKM ERP 커스텀 로그인 페이지 (standalone)
  Keycloak 폼 계약 유지: action=url.loginAction, name=username/password/rememberMe
-->
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Hyundai Parts — 통합 부품 관리 시스템</title>
  <link rel="icon" type="image/svg+xml" href="${url.resourcesPath}/img/favicon.svg">
  <link rel="stylesheet" href="${url.resourcesPath}/css/custom.css">
</head>
<body class="pkm-body">
  <main class="pkm-card">
    <!-- 로고 -->
    <img class="pkm-logo" src="${url.resourcesPath}/img/favicon.svg" alt="Hyundai Parts" />

    <h1 class="pkm-title">Hyundai Parts</h1>
    <p class="pkm-subtitle">통합 부품 관리 시스템 로그인</p>

    <#-- 에러 메시지 -->
    <#if message?? && message.summary?has_content>
      <div class="pkm-alert pkm-alert-${message.type}">
        ${kcSanitize(message.summary)?no_esc}
      </div>
    </#if>

    <form id="kc-form-login" action="${url.loginAction}" method="post" autocomplete="off">
      <!-- 사번 또는 이메일 -->
      <label class="pkm-label" for="username">사번 또는 이메일</label>
      <div class="pkm-field">
        <span class="pkm-field-icon">👤</span>
        <input id="username" name="username" type="text"
               class="pkm-input"
               placeholder="HMC0001 또는 name@hyundaiparts.com"
               value="${(login.username!'')}"
               autofocus autocomplete="username" />
      </div>

      <!-- 비밀번호 -->
      <label class="pkm-label" for="password">비밀번호</label>
      <div class="pkm-field">
        <span class="pkm-field-icon">🔒</span>
        <input id="password" name="password" type="password"
               class="pkm-input"
               placeholder="••••••••"
               autocomplete="current-password" />
        <button type="button" class="pkm-eye" id="togglePw" aria-label="비밀번호 표시">
          <svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <path d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7zM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27zM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2zm4.31-.78l3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01z"/>
          </svg>
        </button>
      </div>

      <!-- 로그인 버튼 -->
      <button type="submit" class="pkm-btn">로그인</button>

      <!-- 사번 기억 -->
      <#if realm.rememberMe>
        <label class="pkm-remember">
          <input type="checkbox" name="rememberMe" <#if login.rememberMe??>checked</#if> />
          <span>이 기기에서 사번 기억</span>
        </label>
      </#if>

      <div class="pkm-divider"></div>

      <p class="pkm-footer">
        비밀번호 분실 시
        <a href="https://forms.gle/om5ofS75GopWSWfp8" target="_blank" rel="noopener noreferrer">관리자에게 문의</a>
        해 주세요.
      </p>
    </form>
  </main>

  <script>
    // eye(보임) / eye-off(숨김) 아이콘 (Material visibility)
    var PKM_EYE = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 4.5C7 4.5 2.73 7.61 1 12c1.73 4.39 6 7.5 11 7.5s9.27-3.11 11-7.5c-1.73-4.39-6-7.5-11-7.5zM12 17c-2.76 0-5-2.24-5-5s2.24-5 5-5 5 2.24 5 5-2.24 5-5 5zm0-8c-1.66 0-3 1.34-3 3s1.34 3 3 3 3-1.34 3-3-1.34-3-3-3z"/></svg>';
    var PKM_EYE_OFF = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7zM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27zM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2zm4.31-.78l3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01z"/></svg>';

    // 비밀번호 표시 토글: 숨김=감은눈(EYE_OFF), 보임=뜬눈(EYE)
    document.getElementById('togglePw').addEventListener('click', function () {
      var pw = document.getElementById('password');
      var show = pw.type === 'password';
      pw.type = show ? 'text' : 'password';
      this.innerHTML = show ? PKM_EYE : PKM_EYE_OFF;
    });
  </script>
</body>
</html>
