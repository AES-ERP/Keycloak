<#--
  PKM ERP 커스텀 로그인 페이지 (standalone)
  Keycloak 폼 계약 유지: action=url.loginAction, name=username/password/rememberMe
-->
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>현대 파츠 — 통합 부품 관리 시스템</title>
  <link rel="icon" type="image/svg+xml" href="${url.resourcesPath}/img/favicon.svg">
  <link rel="stylesheet" href="${url.resourcesPath}/css/custom.css">
</head>
<body class="pkm-body">
  <main class="pkm-card">
    <!-- 로고 -->
    <div class="pkm-logo" aria-hidden="true">
      <span class="pkm-logo-mark"></span>
    </div>

    <h1 class="pkm-title">현대 파츠</h1>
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
        <button type="button" class="pkm-eye" id="togglePw" aria-label="비밀번호 표시">👁</button>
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
    // 비밀번호 표시 토글
    document.getElementById('togglePw').addEventListener('click', function () {
      var pw = document.getElementById('password');
      pw.type = pw.type === 'password' ? 'text' : 'password';
    });
  </script>
</body>
</html>
