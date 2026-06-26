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
          <svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <path d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7zM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27zM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2zm4.31-.78l3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01z"/>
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
          <svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <path d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7zM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27zM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2zm4.31-.78l3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01z"/>
          </svg>
        </button>
      </div>
      <#if messagesPerField.existsError('password-confirm')>
        <div class="pkm-alert pkm-alert-error">
          ${kcSanitize(messagesPerField.get('password-confirm'))?no_esc}
        </div>
      </#if>

      <!-- 비밀번호 규칙 (입력값 실시간 검증, 백엔드 정책과 동일: 8자+영문+숫자) -->
      <div class="pkm-rules" aria-live="polite">
        <p class="pkm-rules-title">비밀번호 규칙</p>
        <ul class="pkm-rules-list">
          <li class="pkm-rule" data-rule="length"><span class="pkm-rule-mark" aria-hidden="true"></span>8자 이상</li>
          <li class="pkm-rule" data-rule="letter"><span class="pkm-rule-mark" aria-hidden="true"></span>영문 포함</li>
          <li class="pkm-rule" data-rule="digit"><span class="pkm-rule-mark" aria-hidden="true"></span>숫자 포함</li>
          <li class="pkm-rule" data-rule="match"><span class="pkm-rule-mark" aria-hidden="true"></span>새 비밀번호 확인 일치</li>
        </ul>
      </div>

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
    // eye(보임) / eye-off(숨김) 아이콘 (Material visibility)
    var PKM_EYE = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 4.5C7 4.5 2.73 7.61 1 12c1.73 4.39 6 7.5 11 7.5s9.27-3.11 11-7.5c-1.73-4.39-6-7.5-11-7.5zM12 17c-2.76 0-5-2.24-5-5s2.24-5 5-5 5 2.24 5 5-2.24 5-5 5zm0-8c-1.66 0-3 1.34-3 3s1.34 3 3 3 3-1.34 3-3-1.34-3-3-3z"/></svg>';
    var PKM_EYE_OFF = '<svg class="pkm-eye-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 7c2.76 0 5 2.24 5 5 0 .65-.13 1.26-.36 1.83l2.92 2.92c1.51-1.26 2.7-2.89 3.43-4.75-1.73-4.39-6-7.5-11-7.5-1.4 0-2.74.25-3.98.7l2.16 2.16C10.74 7.13 11.35 7 12 7zM2 4.27l2.28 2.28.46.46C3.08 8.3 1.78 10.02 1 12c1.73 4.39 6 7.5 11 7.5 1.55 0 3.03-.3 4.38-.84l.42.42L19.73 22 21 20.73 3.27 3 2 4.27zM7.53 9.8l1.55 1.55c-.05.21-.08.43-.08.65 0 1.66 1.34 3 3 3 .22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53-2.76 0-5-2.24-5-5 0-.79.2-1.53.53-2.2zm4.31-.78l3.15 3.15.02-.16c0-1.66-1.34-3-3-3l-.17.01z"/></svg>';

    // 비밀번호 표시 토글: 숨김=감은눈(EYE_OFF), 보임=뜬눈(EYE)
    document.querySelectorAll('.pkm-eye[data-toggle]').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var input = document.getElementById(btn.getAttribute('data-toggle'));
        var show = input.type === 'password';
        input.type = show ? 'text' : 'password';
        btn.innerHTML = show ? PKM_EYE : PKM_EYE_OFF;
      });
    });

    // 비밀번호 규칙 실시간 검증 — 충족 시 체크 표시
    (function () {
      var pw = document.getElementById('password-new');
      var cf = document.getElementById('password-confirm');
      var rules = {
        length: function (v) { return v.length >= 8; },
        letter: function (v) { return /[A-Za-z]/.test(v); },
        digit:  function (v) { return /[0-9]/.test(v); },
        match:  function (v) { return v.length > 0 && v === cf.value; }
      };
      function refresh() {
        var v = pw.value;
        document.querySelectorAll('.pkm-rule').forEach(function (li) {
          li.classList.toggle('is-valid', rules[li.getAttribute('data-rule')](v));
        });
      }
      pw.addEventListener('input', refresh);
      cf.addEventListener('input', refresh);
      refresh();
    })();
  </script>
</body>
</html>
