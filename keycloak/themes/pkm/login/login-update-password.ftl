<#--
  PKM ERP 비밀번호 변경 페이지 (standalone)
  Keycloak 폼 계약 유지: action=url.loginAction, name=password-new/password-confirm
-->
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Hyundai Parts — 비밀번호 변경</title>
  <link rel="icon" type="image/svg+xml" href="${url.resourcesPath}/img/favicon.svg">
  <link rel="stylesheet" href="${url.resourcesPath}/css/custom.css">
</head>
<body class="pkm-body">
  <main class="pkm-card">
    <!-- 로고 -->
    <img class="pkm-logo" src="${url.resourcesPath}/img/favicon.svg" alt="Hyundai Parts" />

    <h1 class="pkm-title">비밀번호 변경</h1>
    <p class="pkm-subtitle">새 비밀번호를 입력해 주세요</p>

    <#-- 강제 모드(PENDING 첫 로그인, required action) 안내.
         KC 기본 영어 경고("You need to change your password...")를 한글로 대체.
         자율 모드(MY-01/account 콘솔, isAppInitiatedAction)에서는 미노출. -->
    <#if !(isAppInitiatedAction??)>
      <div class="pkm-alert pkm-alert-warning">
        보안을 위해 최초 로그인 시 비밀번호를 변경해야 합니다.
      </div>
    </#if>

    <#-- 실제 에러(폼 단위) 메시지. 정보/경고성 summary 는 위에서 처리하므로 error 만 노출 -->
    <#if message?? && message.type == 'error' && message.summary?has_content && !messagesPerField.existsError('password','password-confirm')>
      <div class="pkm-alert pkm-alert-error">
        ${kcSanitize(message.summary)?no_esc}
      </div>
    </#if>

    <form id="kc-passwd-update-form" action="${url.loginAction}" method="post" autocomplete="off">
      <!-- 새 비밀번호 -->
      <label class="pkm-label" for="password-new">새 비밀번호</label>
      <div class="pkm-field">
        <span class="pkm-field-icon">🔒</span>
        <input id="password-new" name="password-new" type="password"
               class="pkm-input"
               placeholder="••••••••"
               autofocus autocomplete="new-password" />
        <button type="button" class="pkm-eye" data-toggle="password-new" aria-label="비밀번호 표시">
          <svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M1 12s4-7 11-7 11 7 11 7-4 7-11 7-11-7-11-7z"/><circle cx="12" cy="12" r="3"/>
          </svg>
        </button>
      </div>
      <#if messagesPerField.existsError('password')>
        <div class="pkm-alert pkm-alert-error">
          ${kcSanitize(messagesPerField.get('password'))?no_esc}
        </div>
      </#if>

      <!-- 비밀번호 확인 -->
      <label class="pkm-label" for="password-confirm">비밀번호 확인</label>
      <div class="pkm-field">
        <span class="pkm-field-icon">🔒</span>
        <input id="password-confirm" name="password-confirm" type="password"
               class="pkm-input"
               placeholder="••••••••"
               autocomplete="new-password" />
        <button type="button" class="pkm-eye" data-toggle="password-confirm" aria-label="비밀번호 표시">
          <svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M1 12s4-7 11-7 11 7 11 7-4 7-11 7-11-7-11-7z"/><circle cx="12" cy="12" r="3"/>
          </svg>
        </button>
      </div>
      <#if messagesPerField.existsError('password-confirm')>
        <div class="pkm-alert pkm-alert-error">
          ${kcSanitize(messagesPerField.get('password-confirm'))?no_esc}
        </div>
      </#if>

      <!-- 다른 세션 로그아웃 (KC 기본 제공 시) -->
      <#if isAppInitiatedAction?? || (logoutOtherSessions?? && logoutOtherSessions)>
        <label class="pkm-remember">
          <input type="checkbox" id="logout-sessions" name="logout-sessions" value="on" checked />
          <span>다른 모든 기기에서 로그아웃</span>
        </label>
      </#if>

      <!-- 제출 -->
      <button type="submit" class="pkm-btn">비밀번호 변경</button>

      <#-- 앱이 시작한 변경이면 취소 버튼 노출 -->
      <#if isAppInitiatedAction??>
        <button type="submit" name="cancel-aia" value="true" class="pkm-btn-secondary">취소</button>
      </#if>
    </form>
  </main>

  <script>
    // eye / eye-off 아이콘 (Feather)
    var PKM_EYE = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1 12s4-7 11-7 11 7 11 7-4 7-11 7-11-7-11-7z"/><circle cx="12" cy="12" r="3"/></svg>';
    var PKM_EYE_OFF = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19m-6.72-1.07a3 3 0 1 1-4.24-4.24"/><line x1="1" y1="1" x2="23" y2="23"/></svg>';

    // 비밀번호 표시 토글 (눈 아이콘별)
    document.querySelectorAll('.pkm-eye[data-toggle]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var input = document.getElementById(btn.getAttribute('data-toggle'));
        var show = input.type === 'password';
        input.type = show ? 'text' : 'password';
        btn.innerHTML = show ? PKM_EYE_OFF : PKM_EYE;
      });
    });
  </script>
</body>
</html>
