(() => {
  'use strict';

  const statusEl = document.getElementById('auth-status');
  const signedOutView = document.getElementById('signed-out-view');
  const signedInView = document.getElementById('signed-in-view');
  const tabLogin = document.getElementById('tab-login');
  const tabRegister = document.getElementById('tab-register');
  const fieldUsername = document.getElementById('field-username');
  const inputUsername = document.getElementById('input-username');
  const inputEmail = document.getElementById('input-email');
  const inputPassword = document.getElementById('input-password');
  const authForm = document.getElementById('auth-form');
  const authSubmit = document.getElementById('auth-submit');
  const profileUsername = document.getElementById('profile-username');
  const profileEmail = document.getElementById('profile-email');
  const btnLogout = document.getElementById('btn-logout');
  const btnRefreshSave = document.getElementById('btn-refresh-save');
  const cloudSaveSummary = document.getElementById('cloud-save-summary');

  let mode = 'login';

  function setStatus(message, isError = false) {
    if (!statusEl) return;
    statusEl.textContent = message;
    statusEl.classList.toggle('is-error', isError);
  }

  function setMode(nextMode) {
    mode = nextMode;
    const isReg = mode === 'register';
    tabLogin.classList.toggle('is-active', !isReg);
    tabRegister.classList.toggle('is-active', isReg);
    tabLogin.setAttribute('aria-selected', String(!isReg));
    tabRegister.setAttribute('aria-selected', String(isReg));
    fieldUsername.hidden = !isReg;
    inputUsername.required = isReg;
    inputPassword.autocomplete = isReg ? 'new-password' : 'current-password';
    authSubmit.textContent = isReg ? 'Create Free Account' : 'Sign In';
  }

  async function refreshCloudSave() {
    cloudSaveSummary.textContent = 'Checking Cloud Save Slot 1...';
    try {
      const resp = await fetch('/api/saves?slot=1', { credentials: 'same-origin' });
      const data = await resp.json();
      if (!resp.ok) {
        cloudSaveSummary.textContent = data.error || 'Could not read cloud save.';
        return;
      }
      if (!data.found || !data.save) {
        cloudSaveSummary.textContent = 'No cloud save uploaded yet. Sign in from the desktop/VR game to sync Slot 1.';
        return;
      }
      const s = data.save.summary || {};
      cloudSaveSummary.textContent =
        `${s.characterName || 'Hero'} · Lv.${s.level || 1} (${s.pathway || 'Unawakened Mortal'}) · Updated ${data.save.updatedAt || 'recently'}`;
    } catch {
      cloudSaveSummary.textContent = 'Cloud save check unavailable right now.';
    }
  }

  function showSignedIn(user) {
    signedOutView.hidden = true;
    signedInView.hidden = false;
    profileUsername.textContent = user.username || 'Adventurer';
    profileEmail.textContent = user.email || '';
    setStatus('Signed in to Taros Player Network.', false);
    refreshCloudSave();
  }

  function showSignedOut(msg = 'Sign in or create a free account to enable cloud saves.') {
    signedInView.hidden = true;
    signedOutView.hidden = false;
    setStatus(msg, false);
  }

  async function checkSession() {
    try {
      const resp = await fetch('/api/auth/me', { credentials: 'same-origin' });
      const data = await resp.json();
      if (resp.ok && data.authenticated && data.user) {
        showSignedIn(data.user);
      } else {
        showSignedOut();
      }
    } catch {
      showSignedOut('Account API offline in local preview.');
    }
  }

  tabLogin?.addEventListener('click', () => setMode('login'));
  tabRegister?.addEventListener('click', () => setMode('register'));

  authForm?.addEventListener('submit', async (evt) => {
    evt.preventDefault();
    authSubmit.disabled = true;
    setStatus(mode === 'register' ? 'Creating account...' : 'Signing in...');

    const endpoint = mode === 'register' ? '/api/auth/register' : '/api/auth/login';
    const payload = {
      email: inputEmail.value.trim(),
      password: inputPassword.value,
    };
    if (mode === 'register') {
      payload.username = inputUsername.value.trim();
    }

    try {
      const resp = await fetch(endpoint, {
        method: 'POST',
        credentials: 'same-origin',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const data = await resp.json();
      if (!resp.ok) {
        setStatus(data.error || 'Authentication failed.', true);
      } else if (data.user) {
        inputPassword.value = '';
        showSignedIn(data.user);
      }
    } catch {
      setStatus('Network error contacting authentication server.', true);
    } finally {
      authSubmit.disabled = false;
    }
  });

  btnLogout?.addEventListener('click', async () => {
    try {
      await fetch('/api/auth/logout', { method: 'POST', credentials: 'same-origin' });
    } catch {
      // Ignore network errors on sign-out
    }
    showSignedOut('Signed out.');
  });

  btnRefreshSave?.addEventListener('click', refreshCloudSave);

  setMode('login');
  checkSession();
})();
