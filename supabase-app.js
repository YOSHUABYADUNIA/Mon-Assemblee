(function () {
  'use strict';

  const config = window.SUPABASE_CONFIG || {};
  const MAIN_KEYS = ['members', 'monthlyReports', 'elderTasks', 'weeks', 'ministryActivities', 'assemblyPublications', 'assemblyRequests', 'territories', 'memberFunctions', 'memberAssemblyRoles', 'ministryAssignments'];
  const TABLE_BY_KEY = {
    members: 'members',
    monthlyReports: 'service_reports',
    elderTasks: 'tasks',
    weeks: 'meeting_programs',
    ministryActivities: 'ministry_activities',
    assemblyPublications: 'assembly_publications',
    assemblyRequests: 'assembly_requests',
    territories: 'territories',
    memberFunctions: 'member_functions',
    memberAssemblyRoles: 'member_assembly_roles',
    ministryAssignments: 'ministry_assignments'
  };
  const LOCAL_MODULES_KEY = 'jw_assemblee_modules_v2';
  let client = null;
  let hooks = {};
  let profile = null;
  let congregationId = null;
  let syncTimer = null;
  let syncing = false;
  let syncQueued = false;
  let mfaFactorId = null;
  let mfaChallengeId = null;
  let handlingSession = false;
  let platformAdmin = false;
  let currentFunctionRoles = [];
  let synced = emptySynced();

  function emptySynced() {
    const result = {};
    MAIN_KEYS.forEach(key => { result[key] = new Map(); });
    return result;
  }

  function byId(id) {
    return document.getElementById(id);
  }

  function isConfigured() {
    return Boolean(
      config.url && config.publishableKey
      && !String(config.url).includes('__SUPABASE_')
      && !String(config.publishableKey).includes('__SUPABASE_')
    );
  }

  function setMessage(text, isError) {
    const el = byId('supabaseAuthMessage');
    if (!el) return;
    el.textContent = text || '';
    el.style.color = isError ? '#B91C1C' : '#475569';
    el.setAttribute('role', isError ? 'alert' : 'status');
    el.setAttribute('aria-live', isError ? 'assertive' : 'polite');
  }

  function setAuthButtonBusy(id, busy, pendingLabel) {
    const button = byId(id);
    if (!button) return;
    if (busy) {
      if (!button.dataset.idleLabel) button.dataset.idleLabel = button.textContent.trim();
      button.disabled = true;
      button.setAttribute('aria-busy', 'true');
      button.textContent = pendingLabel;
    } else {
      button.disabled = false;
      button.removeAttribute('aria-busy');
      if (button.dataset.idleLabel) button.textContent = button.dataset.idleLabel;
    }
  }

  function showPanel(name) {
    ['login', 'signup', 'mfa', 'pending'].forEach(panel => {
      const el = byId('supabase' + panel.charAt(0).toUpperCase() + panel.slice(1) + 'Panel');
      if (el) el.style.display = panel === name ? 'block' : 'none';
    });
  }

  function ensureAuthScreen() {
    if (byId('supabaseAuthScreen')) return;
    const screen = document.createElement('div');
    screen.id = 'supabaseAuthScreen';
    screen.className = 'lock-screen';
    screen.style.display = 'none';
    screen.innerHTML = `
      <style>
        .supabase-auth-card { max-width: 480px; width: 100%; }
        .supabase-auth-field { display: block; width: 100%; margin: 10px 0; padding: 11px 12px; border: 1px solid var(--border-strong, #CBD5E1); border-radius: 10px; background: var(--card, #fff); color: var(--text, #0F172A); }
        .supabase-auth-field input { box-sizing: border-box; min-height: 44px; margin-top: 6px; }
        .supabase-auth-field:focus-within { border-color: var(--accent, #B68A55); }
        .supabase-auth-actions { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 12px; }
        .supabase-auth-actions .btn { min-height: 42px; }
        .supabase-auth-actions .btn:disabled { opacity: .65; cursor: wait; }
        .supabase-auth-message { min-height: 22px; margin: 10px 0; }
        .supabase-auth-hint { font-size: 12px; line-height: 1.45; color: var(--text-muted, #64748B); margin: 6px 0 12px; }
        .supabase-auth-card input:focus { outline: 2px solid var(--accent, #2F6F9F); outline-offset: 1px; }
        .supabase-mfa-qr { max-width: 210px; width: 100%; margin: 10px auto; display: block; }
        .supabase-mfa-secret { font-size: 12px; word-break: break-all; color: var(--muted, #64748B); }
      </style>
      <div class="lock-card supabase-auth-card">
        <div class="lock-icon">✓</div>
        <h2>Mon Assemblée</h2>
        <p>Connectez-vous pour accéder aux données autorisées par votre rôle.</p>
        <div class="supabase-auth-message" id="supabaseAuthMessage" role="status" aria-live="polite" aria-atomic="true"></div>
        <div id="supabaseLoginPanel">
          <label class="supabase-auth-field">E-mail<input class="supabase-auth-field" type="email" id="supabaseLoginEmail" autocomplete="email" placeholder="frere@exemple.org" /></label>
          <label class="supabase-auth-field">Mot de passe<input class="supabase-auth-field" type="password" id="supabaseLoginPassword" autocomplete="current-password" /></label>
          <div class="supabase-auth-actions"><button class="btn btn-primary" id="supabaseLoginBtn">Connexion</button></div>
        </div>
        <div id="supabaseSignupPanel" style="display:none">
          <label class="supabase-auth-field">Nom complet<input class="supabase-auth-field" type="text" id="supabaseSignupName" autocomplete="name" maxlength="120" required /></label>
          <label class="supabase-auth-field">E-mail<input class="supabase-auth-field" type="email" id="supabaseSignupEmail" autocomplete="email" inputmode="email" required /></label>
          <label class="supabase-auth-field">Mot de passe<input class="supabase-auth-field" type="password" id="supabaseSignupPassword" autocomplete="new-password" minlength="8" required /></label>
          <label class="supabase-auth-field">Nom de l’assemblée<input class="supabase-auth-field" type="text" id="supabaseSignupCongregationName" autocomplete="organization" required /></label>
          <p class="supabase-auth-hint">Saisissez le nom exact de votre assemblée. Si une seule assemblée active correspond, votre compte sera rattaché automatiquement.</p>
          <div class="supabase-auth-actions"><button class="btn btn-primary" id="supabaseSignupBtn" type="button">Créer mon compte</button></div>
        </div>
        <div id="supabaseMfaPanel" style="display:none">
          <p>Votre rôle nécessite la double authentification (2FA).</p>
          <img class="supabase-mfa-qr" id="supabaseMfaQr" alt="QR code TOTP" style="display:none" />
          <div class="supabase-mfa-secret" id="supabaseMfaSecret"></div>
          <label class="supabase-auth-field">Code à 6 chiffres<input class="supabase-auth-field" type="text" id="supabaseMfaCode" inputmode="numeric" maxlength="6" /></label>
          <div class="supabase-auth-actions">
            <button class="btn btn-primary" id="supabaseMfaVerifyCodeBtn">Valider le code</button>
            <button class="btn btn-secondary" id="supabaseMfaEnrollBtn">Configurer la 2FA</button>
            <button class="btn btn-secondary" id="supabaseMfaVerifyBtn">J’ai déjà un facteur 2FA</button>
          </div>
        </div>
        <div id="supabasePendingPanel" style="display:none">
          <p>Votre compte est en attente d’attribution à une assemblée par un administrateur.</p>
          <div class="supabase-auth-actions"><button class="btn btn-secondary" id="supabaseLogoutPending">Déconnexion</button></div>
        </div>
        <div class="supabase-auth-actions">
          <button class="btn btn-secondary btn-sm" id="supabaseToggleAuth">Créer un compte</button>
          <button class="btn btn-secondary btn-sm" id="supabaseLogoutBtn" style="display:none">Déconnexion</button>
        </div>
      </div>`;
    document.body.insertBefore(screen, document.body.firstChild);
    byId('supabaseToggleAuth').addEventListener('click', () => {
      const signup = byId('supabaseSignupPanel').style.display !== 'none';
      showPanel(signup ? 'login' : 'signup');
      byId('supabaseToggleAuth').textContent = signup ? 'Créer un compte' : 'J’ai déjà un compte';
      setMessage('', false);
    });
    byId('supabaseLoginBtn').addEventListener('click', login);
    byId('supabaseSignupBtn').addEventListener('click', signup);
    byId('supabaseLogoutBtn').addEventListener('click', logout);
    byId('supabaseLogoutPending').addEventListener('click', logout);
    byId('supabaseMfaEnrollBtn').addEventListener('click', enrollMfa);
    byId('supabaseMfaVerifyBtn').addEventListener('click', verifyExistingMfa);
    byId('supabaseMfaVerifyCodeBtn').addEventListener('click', verifyMfa);
  }

  function showAuth() {
    ensureAuthScreen();
    byId('supabaseAuthScreen').style.display = 'flex';
    document.querySelector('.app-shell').style.display = 'none';
    byId('bottomNav').style.display = 'none';
    byId('lockScreen').style.display = 'none';
  }

  function showApp() {
    byId('supabaseAuthScreen').style.display = 'none';
    document.querySelector('.app-shell').style.display = '';
    byId('bottomNav').style.display = '';
  }

  function showLogin() {
    showAuth();
    showPanel('login');
    byId('supabaseLogoutBtn').style.display = 'none';
    byId('supabaseToggleAuth').style.display = '';
  }

  function showPending() {
    showAuth();
    showPanel('pending');
    byId('supabaseLogoutBtn').style.display = '';
    setMessage('Compte en attente de validation par un administrateur.', false);
  }

  function showMfa() {
    showAuth();
    showPanel('mfa');
    byId('supabaseLogoutBtn').style.display = '';
    setMessage('Double authentification requise pour votre rôle.', false);
  }

  async function login() {
    if (!client) {
      setMessage('La configuration Supabase est manquante ou invalide. Contactez l’administrateur.', true);
      return;
    }
    const email = byId('supabaseLoginEmail').value.trim().toLowerCase();
    const password = byId('supabaseLoginPassword').value;
    if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      setMessage('Saisissez une adresse e-mail valide.', true);
      byId('supabaseLoginEmail').focus();
      return;
    }
    if (!password) {
      setMessage('Saisissez votre mot de passe.', true);
      byId('supabaseLoginPassword').focus();
      return;
    }
    if (byId('supabaseLoginBtn').disabled) return;
    setAuthButtonBusy('supabaseLoginBtn', true, 'Connexion…');
    setMessage('Connexion en cours…', false);
    try {
      const { error } = await client.auth.signInWithPassword({ email, password });
      if (error) {
        const message = /invalid login credentials/i.test(error.message)
          ? 'E-mail ou mot de passe incorrect.'
          : /email not confirmed/i.test(error.message)
            ? 'Votre adresse e-mail n’est pas encore confirmée. Consultez votre boîte de réception.'
            : error.message;
        setMessage(message, true);
      }
    } catch (error) {
      setMessage(error.message || 'Connexion impossible. Vérifiez votre réseau puis réessayez.', true);
    } finally {
      setAuthButtonBusy('supabaseLoginBtn', false);
    }
  }

  async function signup() {
    if (!client) {
      setMessage('La configuration Supabase est manquante ou invalide.', true);
      return;
    }
    if (byId('supabaseSignupBtn').disabled) return;
    const fullName = byId('supabaseSignupName').value.trim();
    const email = byId('supabaseSignupEmail').value.trim().toLowerCase();
    const password = byId('supabaseSignupPassword').value;
    const congregationName = byId('supabaseSignupCongregationName').value.trim();
    if (!fullName || fullName.length > 120) {
      setMessage('Saisissez un nom complet valide (120 caractères maximum).', true);
      byId('supabaseSignupName').focus();
      return;
    }
    if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      setMessage('Saisissez une adresse e-mail valide.', true);
      byId('supabaseSignupEmail').focus();
      return;
    }
    if (password.length < 8) {
      setMessage('Le mot de passe doit contenir au moins 8 caractères.', true);
      byId('supabaseSignupPassword').focus();
      return;
    }
    if (!congregationName) {
      setMessage('Saisissez le nom de votre assemblée.', true);
      byId('supabaseSignupCongregationName').focus();
      return;
    }
    setAuthButtonBusy('supabaseSignupBtn', true, 'Création du compte…');
    setMessage('Création du compte…', false);
    try {
      const { data, error } = await client.auth.signUp({
        email,
        password,
        options: {
          emailRedirectTo: window.location.origin,
          data: {
            full_name: fullName,
            congregation_name: congregationName
          }
        }
      });
      if (error) {
        const code = String(error.code || '');
        const status = Number(error.status || 0);
        const message = String(error.message || '');
        if (/535|BadCredentials|Username and Password not accepted/i.test(message)) {
          setMessage('Le serveur Gmail a refusé l’authentification SMTP. L’administrateur doit vérifier dans Supabase que le nom d’utilisateur est l’adresse Gmail expéditrice et que le mot de passe est le mot de passe d’application Google correspondant, sans espaces.', true);
        } else if (status === 504 || code === 'request_timeout' || /context deadline exceeded|request timeout/i.test(message)) {
          setMessage('Le serveur e-mail ne répond pas assez vite. Votre compte a peut-être déjà été créé : ne recommencez pas immédiatement l’inscription. Vérifiez votre boîte de réception et les courriers indésirables, puis réessayez plus tard ou utilisez Connexion si votre compte apparaît déjà.', true);
        } else if (status === 429 || code === 'over_email_send_rate_limit' || /email rate limit exceeded/i.test(message)) {
          setMessage('Le service e-mail a atteint sa limite temporaire d’envoi. Ne recréez pas votre compte : si votre demande a déjà été enregistrée, elle reste en attente. Patientez avant de demander un nouvel e-mail de confirmation, puis vérifiez aussi les courriers indésirables.', true);
        } else if (code === 'email_address_invalid' || /invalid email/i.test(message)) {
          setMessage('Cette adresse e-mail semble invalide. Vérifiez son orthographe puis réessayez.', true);
        } else if (code === 'user_already_exists' || /already registered|user already registered/i.test(message)) {
          setMessage('Cette adresse e-mail possède déjà un compte. Utilisez Connexion ou la procédure de récupération du mot de passe.', true);
        } else {
          setMessage(message || 'Inscription impossible. Vérifiez votre connexion puis réessayez.', true);
        }
        return;
      }
      if (data.session) await handleSession(data.session);
      else setMessage('Compte créé. Consultez votre e-mail pour confirmer votre adresse, puis connectez-vous. Si le nom de l’assemblée ne correspond pas à une assemblée active unique, un administrateur devra valider votre demande.', false);
    } catch (error) {
      setMessage(error.message || 'Création du compte impossible. Vérifiez votre réseau puis réessayez.', true);
    } finally {
      setAuthButtonBusy('supabaseSignupBtn', false);
    }
  }

  async function logout() {
    if (client) await client.auth.signOut();
    reset();
    showLogin();
  }

  function reset() {
    profile = null;
    congregationId = null;
    platformAdmin = false;
    currentFunctionRoles = [];
    mfaFactorId = null;
    mfaChallengeId = null;
    synced = emptySynced();
    if (hooks.setState && hooks.normalizeState) hooks.setState(hooks.normalizeState({}));
  }

  async function handleSession(session) {
    if (!session || handlingSession) return;
    handlingSession = true;
    try {
      setMessage('Chargement de votre profil…', false);
      const { data: profileData, error } = await client.from('profiles').select('*').eq('id', session.user.id).maybeSingle();
      if (error) throw error;
      if (!profileData) {
        profile = null;
        showPending();
        setMessage('Profil introuvable. Contactez un administrateur.', true);
        return;
      }
      profile = profileData;
      congregationId = profile.congregation_id;
      const { data: adminOk, error: adminError } = await client.rpc('is_platform_admin');
      if (adminError) throw adminError;
      platformAdmin = Boolean(adminOk);
      const technicalAccess = profile.role_id === 'TECHNICAL_ADMIN' || platformAdmin;
      if (profile.status !== 'active' || (!congregationId && !technicalAccess)) {
        showPending();
        return;
      }
      const { data: mfaOk, error: mfaError } = await client.rpc('mfa_satisfied');
      if (mfaError) throw mfaError;
      if (!mfaOk) {
        showMfa();
        return;
      }
      await loadData();
    } catch (error) {
      setMessage(error.message || 'Erreur de chargement Supabase.', true);
      showAuth();
    } finally {
      handlingSession = false;
    }
  }

  function readLocalModules() {
    try {
      const raw = localStorage.getItem(LOCAL_MODULES_KEY);
      return raw ? JSON.parse(raw) : {};
    } catch (error) {
      return {};
    }
  }

  function rows(response) {
    if (response.error) throw response.error;
    return (response.data || []).map(row => {
      const payload = row.payload || {};
      const columns = Object.assign({}, row);
      delete columns.payload;
      const result = Object.assign({}, payload, columns, { id: row.id || payload.id });
      if (result.group === undefined && result.group_name !== undefined) result.group = result.group_name;
      if (row.member_id !== undefined) result.memberId = row.member_id;
      if (row.assignee_member_id !== undefined) result.assigneeId = row.assignee_member_id;
      if (row.bible_studies !== undefined) result.bibleStudies = row.bible_studies;
      if (row.week_start !== undefined && row.week_start !== null) result.date = row.week_start;
      if (row.year !== undefined) result.year = row.year;
      if (row.month !== undefined) result.month = row.month;
      if (row.hours !== undefined) result.hours = row.hours;
      if (row.notes !== undefined) result.notes = row.notes;
      if (row.author_user_id !== undefined) result.authorUserId = row.author_user_id;
      if (row.author_name !== undefined) result.authorName = row.author_name;
      if (row.author_role !== undefined) result.authorRole = row.author_role;
      if (row.member_name !== undefined) result.memberName = row.member_name;
      if (row.request_type !== undefined) result.requestType = row.request_type;
      if (row.published_at !== undefined) result.publishedAt = row.published_at;
      if (row.assigned_date !== undefined) result.assignedDate = row.assigned_date;
      if (row.due_date !== undefined) result.dueDate = row.due_date;
      if (row.created_at !== undefined) result.createdAt = row.created_at;
      if (row.role_id !== undefined) result.roleId = row.role_id;
      if (row.assigned_by !== undefined) result.assignedBy = row.assigned_by;
      if (row.adjoint_member_id !== undefined) result.adjointMemberId = row.adjoint_member_id;
      if (row.adjoint_member_name !== undefined) result.adjointMemberName = row.adjoint_member_name;
      return result;
    });
  }

  function snapshotMap(items) {
    return new Map((items || []).filter(item => item.id).map(item => [item.id, JSON.parse(JSON.stringify(item))]));
  }

  function makeSynced(state) {
    const result = emptySynced();
    MAIN_KEYS.forEach(key => {
      result[key] = snapshotMap(state[key]);
    });
    return result;
  }

  function loadWithoutCongregation() {
    const next = hooks.normalizeState({});
    next.congregationName = 'Administration technique';
    synced = makeSynced(next);
    hooks.setState(next);
    if (hooks.onStateLoaded) hooks.onStateLoaded();
    showApp();
    updateRoleUI();
    hooks.render();
    setMessage('', false);
  }

  async function loadData() {
    setMessage('Chargement de vos données…', false);
    const technicalAccess = Boolean(profile && (profile.role_id === 'TECHNICAL_ADMIN' || platformAdmin));
    if (!congregationId && !technicalAccess) {
      loadWithoutCongregation();
      return;
    }
    const [membersResponse, reportsResponse, tasksResponse, weeksResponse, activitiesResponse, publicationsResponse, requestsResponse, territoriesResponse, functionsResponse, assemblyRolesResponse, ministryAssignmentsResponse, congregationResponse] = await Promise.all([
      client.from('members').select('id, congregation_id, user_id, group_id, group_name, role, address, birth_date, baptism_date, payload'),
      client.from('service_reports').select('id, member_id, owner_user_id, group_id, is_locked, payload'),
      client.from('tasks').select('id, assignee_user_id, assignee_member_id, group_id, payload'),
      client.from('meeting_programs').select('id, week_start, payload'),
      client.from('ministry_activities').select('id, member_id, year, month, hours, bible_studies, notes, payload'),
      client.from('assembly_publications').select('id, author_user_id, author_name, author_role, title, content, published_at, payload'),
      client.from('assembly_requests').select('id, member_id, member_name, author_user_id, author_name, request_type, title, content, status, response, created_at, payload'),
      client.from('territories').select('id, member_id, member_name, code, name, area, assigned_date, due_date, progress, status, notes, payload'),
      client.from('member_functions').select('id, member_id, member_name, role_id, assigned_by, created_at'),
      client.from('member_assembly_roles').select('id, member_id, member_name, role_id, adjoint_member_id, adjoint_member_name, assigned_by, created_at'),
      client.from('ministry_assignments').select('id, member_id, member_name, role_id, assigned_by, created_at'),
      congregationId
        ? client.from('congregations').select('name').eq('id', congregationId).maybeSingle()
        : Promise.resolve({ data: null, error: null })
    ]);
    if (congregationResponse.error) throw congregationResponse.error;
    const next = hooks.normalizeState(readLocalModules());
    next.congregationName = congregationId
      ? (congregationResponse.data ? congregationResponse.data.name : next.congregationName)
      : 'Administration technique';
    next.members = rows(membersResponse);
    next.monthlyReports = rows(reportsResponse);
    next.elderTasks = rows(tasksResponse);
    next.weeks = rows(weeksResponse).map(item => Object.assign({}, item, {
      date: item.date || item.week_start || '',
      parts: (Array.isArray(item.parts) ? item.parts : []).map(part => Object.assign({}, part, {
        memberName: part.memberName || (findMember(next, part.memberId) || {}).name || '',
        partnerName: part.partnerName || (findMember(next, part.partnerId) || {}).name || ''
      }))
    }));
    next.ministryActivities = rows(activitiesResponse).map(item => Object.assign({}, item, {
      memberId: item.memberId || item.member_id,
      year: Number(item.year),
      month: Number(item.month),
      hours: Number(item.hours) || 0,
      bibleStudies: Number(item.bibleStudies !== undefined ? item.bibleStudies : item.studies) || 0
    }));
    next.assemblyPublications = rows(publicationsResponse);
    next.assemblyRequests = rows(requestsResponse);
    next.territories = rows(territoriesResponse);
    next.memberFunctions = rows(functionsResponse);
    const ownMember = next.members.find(member => profile && member.user_id === profile.id);
    currentFunctionRoles = ownMember
      ? next.memberFunctions.filter(item => item.member_id === ownMember.id).map(item => item.role_id)
      : [];
    next.memberAssemblyRoles = rows(assemblyRolesResponse);
    next.ministryAssignments = rows(ministryAssignmentsResponse);
    synced = makeSynced(next);
    hooks.setState(next);
    if (hooks.onStateLoaded) hooks.onStateLoaded();
    showApp();
    updateRoleUI();
    hooks.render();
    setMessage('', false);
  }

  function allowedPages() {
    const pagesByRole = {
      PROCLAIMER: ['home', 'ministry'],
      GROUP_OVERSEER: ['home', 'vie', 'coord', 'service', 'ministry'],
      SERVICE_OVERSEER: ['home', 'service', 'ministry'],
      SECRETARY: ['home', 'coord', 'secretaire', 'ministry'],
      COBE: ['home', 'vie', 'coord', 'secretaire', 'service', 'ministry'],
      COBE_COORDINATOR: ['home', 'vie', 'coord', 'ministry'],
      LOCAL_ADMIN: ['home', 'vie', 'coord', 'secretaire', 'service', 'ministry'],
      VCM_COORDINATOR: ['home', 'vie', 'coord', 'ministry'],
      TECHNICAL_ADMIN: ['home', 'ministry']
    };
    const allowed = (pagesByRole[profile && profile.role_id] || ['home', 'ministry']).slice();
    if (!allowed.includes('home')) allowed.push('home');
    if (!allowed.includes('ministry')) allowed.push('ministry');
    const functionPages = { ACCUEIL: 'coord', SONORISATION: 'coord', PROPRETE_SALLE: 'service', PUBLICATIONS: 'ministry', COMPTABLE: 'secretaire' };
    currentFunctionRoles.forEach(role => {
      const page = functionPages[role];
      if (page && !allowed.includes(page)) allowed.push(page);
    });
    return allowed;
  }

  function applyRoleVisibility() {
    if (!profile) return;
    const allowed = allowedPages();
    document.querySelectorAll('[data-page], [data-goto]').forEach(el => {
      const page = el.dataset.page || el.dataset.goto;
      el.style.display = allowed.includes(page) ? '' : 'none';
    });
    const addMembers = canAddMembers();
    const editMembers = canEditMembers();
    const deleteMembers = canDeleteMembers();
    const quickAdd = byId('btnQuickAddMember');
    if (quickAdd) quickAdd.style.display = addMembers ? '' : 'none';
    document.querySelectorAll('[data-action="add-member"], #mAddNew').forEach(el => {
      el.style.display = addMembers ? '' : 'none';
    });
    document.querySelectorAll('[data-edit-member]').forEach(el => {
      el.style.display = editMembers ? '' : 'none';
    });
    document.querySelectorAll('[data-del-member]').forEach(el => {
      el.style.display = deleteMembers ? '' : 'none';
    });
  }

  function canAddMembers() {
    return Boolean(profile && (platformAdmin || ['LOCAL_ADMIN', 'GROUP_OVERSEER', 'COBE_COORDINATOR', 'SECRETARY', 'COBE', 'TECHNICAL_ADMIN'].includes(profile.role_id)));
  }

  function canEditMembers() {
    return Boolean(profile && (platformAdmin || ['LOCAL_ADMIN', 'GROUP_OVERSEER', 'COBE_COORDINATOR', 'SECRETARY', 'TECHNICAL_ADMIN'].includes(profile.role_id)));
  }

  function canManageMembers() {
    return canAddMembers() || canEditMembers() || canDeleteMembers();
  }

  function canDeleteMembers() {
    return Boolean(profile && (platformAdmin || ['LOCAL_ADMIN', 'COBE_COORDINATOR', 'SECRETARY', 'TECHNICAL_ADMIN'].includes(profile.role_id)));
  }

  function canPublishAssemblyContent() {
    return Boolean(profile && ['COBE_COORDINATOR', 'SECRETARY', 'VCM_COORDINATOR', 'SERVICE_OVERSEER', 'COBE', 'LOCAL_ADMIN'].includes(profile.role_id));
  }

  function canManageAssignments() {
    return Boolean(profile && (canManageCongregations() || (congregationId && (profile.role_id === 'COBE_COORDINATOR' || profile.role_id === 'LOCAL_ADMIN'))));
  }

  function canManageMeetingAssignments() {
    return Boolean(profile && congregationId && (profile.role_id === 'COBE_COORDINATOR' || profile.role_id === 'VCM_COORDINATOR' || profile.role_id === 'LOCAL_ADMIN'));
  }

  function canManageCongregations() {
    return Boolean(profile && (platformAdmin || profile.role_id === 'TECHNICAL_ADMIN'));
  }

  function canManageAllUsers() {
    return Boolean(profile && (platformAdmin || profile.role_id === 'TECHNICAL_ADMIN'));
  }

  function canManageUsers() {
    return Boolean(profile && (canManageAllUsers() || ['COBE_COORDINATOR', 'SECRETARY', 'LOCAL_ADMIN'].includes(profile.role_id)));
  }

  function canManageRoles() {
    return Boolean(profile && (platformAdmin || profile.role_id === 'COBE_COORDINATOR' || profile.role_id === 'TECHNICAL_ADMIN'));
  }

  function canAssignElevatedRoles() {
    return Boolean(profile && (platformAdmin || profile.role_id === 'TECHNICAL_ADMIN'));
  }

  function getProfile() {
    return profile ? Object.assign({}, profile) : null;
  }

  function getFunctionRoles() {
    return currentFunctionRoles.slice();
  }

  function updateRoleUI() {
    applyRoleVisibility();
    let logoutButton = byId('btnSupabaseLogout');
    if (!logoutButton) {
      logoutButton = document.createElement('button');
      logoutButton.id = 'btnSupabaseLogout';
      logoutButton.className = 'btn btn-secondary btn-sm';
      logoutButton.textContent = 'Déconnexion';
      logoutButton.addEventListener('click', logout);
      document.querySelector('.topbar-actions').appendChild(logoutButton);
    }
    logoutButton.style.display = '';
    byId('btnLockApp').style.display = 'none';
    const brandSub = document.querySelector('.brand-sub');
    if (brandSub) brandSub.textContent = 'Supabase • Rôles';
    const footerNote = document.querySelector('.sidebar-footer div:last-child');
    if (footerNote) footerNote.textContent = 'Programmes, profils et activité synchronisés avec Supabase.';
  }

  function saveState(state) {
    const localModules = Object.assign({}, state);
    MAIN_KEYS.forEach(key => delete localModules[key]);
    try {
      localStorage.setItem(LOCAL_MODULES_KEY, JSON.stringify(localModules));
    } catch (error) {}
    if (client && profile && (congregationId || canManageCongregations())) {
      clearTimeout(syncTimer);
      syncTimer = setTimeout(() => syncMainData(state), 400);
    }
  }

  function findMember(state, id) {
    return (state.members || []).find(member => member.id === id) || null;
  }

  function buildRow(key, item, state) {
    if (key === 'members') {
      return {
        id: item.id,
        congregation_id: item.congregation_id || congregationId,
        user_id: item.user_id || null,
        group_id: item.group_id || null,
        group_name: item.group || item.group_name || null,
        role: item.role || 'Proclamateur',
        address: item.address || null,
        birth_date: item.birth_date || null,
        baptism_date: item.baptism_date || null,
        payload: item
      };
    }
    if (key === 'monthlyReports') {
      const member = findMember(state, item.memberId || item.publisherId);
      return {
        id: item.id,
        congregation_id: congregationId,
        member_id: item.memberId || item.publisherId || null,
        owner_user_id: item.owner_user_id || item.user_id || (member && member.user_id) || null,
        group_id: item.group_id || (member && member.group_id) || null,
        payload: item,
        is_locked: Boolean(item.is_locked)
      };
    }
    if (key === 'weeks') {
      const payload = Object.assign({}, item, {
        parts: (item.parts || []).map(part => Object.assign({}, part, {
          memberName: part.memberName || (findMember(state, part.memberId) || {}).name || '',
          partnerName: part.partnerName || (findMember(state, part.partnerId) || {}).name || ''
        }))
      });
      return {
        id: item.id,
        congregation_id: congregationId,
        week_start: item.date || item.week_start || null,
        payload
      };
    }
    if (key === 'ministryActivities') {
      const member = findMember(state, item.memberId);
      const month = Number(item.month);
      const year = Number(item.year || (item.month && String(item.month).slice(0, 4)));
      return {
        id: item.id,
        congregation_id: congregationId,
        member_id: item.memberId || (member && member.id) || null,
        year,
        month,
        hours: Number(item.hours) || 0,
        bible_studies: Number(item.bibleStudies !== undefined ? item.bibleStudies : item.studies) || 0,
        notes: item.notes || null,
        payload: item
      };
    }
    if (key === 'assemblyPublications') {
      return {
        id: item.id,
        congregation_id: congregationId,
        author_user_id: item.authorUserId || item.author_user_id || (profile && profile.id) || null,
        author_name: item.authorName || item.author_name || (profile && profile.full_name) || '',
        author_role: item.authorRole || item.author_role || (profile && profile.role_id) || 'PROCLAIMER',
        title: item.title || '',
        content: item.content || '',
        published_at: item.publishedAt || item.published_at || new Date().toISOString(),
        payload: item
      };
    }
    if (key === 'assemblyRequests') {
      const member = findMember(state, item.memberId);
      return {
        id: item.id,
        congregation_id: congregationId,
        member_id: item.memberId || (member && member.id) || null,
        member_name: item.memberName || item.member_name || (member && member.name) || '',
        author_user_id: item.authorUserId || item.author_user_id || (profile && profile.id) || null,
        author_name: item.authorName || item.author_name || (profile && profile.full_name) || '',
        request_type: item.requestType || item.request_type || 'avis',
        title: item.title || '',
        content: item.content || '',
        status: item.status || 'En attente',
        response: item.response || null,
        created_at: item.createdAt || item.created_at || new Date().toISOString(),
        payload: item
      };
    }
    if (key === 'territories') {
      const member = findMember(state, item.memberId);
      return {
        id: item.id,
        congregation_id: congregationId,
        member_id: item.memberId || null,
        member_name: item.memberName || item.member_name || (member && member.name) || null,
        code: item.code || '',
        name: item.name || '',
        area: item.area || null,
        assigned_date: item.assignedDate || item.assigned_date || null,
        due_date: item.dueDate || item.due_date || null,
        progress: Number(item.progress) || 0,
        status: item.status || 'Libre',
        notes: item.notes || null,
        payload: item
      };
    }
    if (key === 'memberFunctions' || key === 'ministryAssignments') {
      const member = findMember(state, item.memberId);
      return {
        id: item.id,
        congregation_id: item.congregation_id || item.congregationId || (member && member.congregation_id) || congregationId,
        member_id: item.memberId || (member && member.id) || null,
        member_name: item.memberName || item.member_name || (member && member.name) || '',
        role_id: item.roleId || item.role_id || null,
        assigned_by: item.assignedBy || item.assigned_by || (profile && profile.id) || null,
        created_at: item.createdAt || item.created_at || new Date().toISOString()
      };
    }
    if (key === 'memberAssemblyRoles') {
      const member = findMember(state, item.memberId);
      const adjoint = findMember(state, item.adjointMemberId);
      return {
        id: item.id,
        congregation_id: item.congregation_id || item.congregationId || (member && member.congregation_id) || congregationId,
        member_id: item.memberId || (member && member.id) || null,
        member_name: item.memberName || item.member_name || (member && member.name) || '',
        role_id: item.roleId || item.role_id || null,
        adjoint_member_id: item.adjointMemberId || item.adjoint_member_id || null,
        adjoint_member_name: item.adjointMemberName || item.adjoint_member_name || (adjoint && adjoint.name) || null,
        assigned_by: item.assignedBy || item.assigned_by || (profile && profile.id) || null,
        created_at: item.createdAt || item.created_at || new Date().toISOString()
      };
    }
    const member = findMember(state, item.assigneeId || item.memberId);
    return {
      id: item.id,
      congregation_id: congregationId,
      assignee_user_id: item.assignee_user_id || item.assigneeUserId || item.user_id || (member && member.user_id) || null,
      assignee_member_id: item.assignee_member_id || item.assigneeId || item.memberId || null,
      group_id: item.group_id || (member && member.group_id) || null,
      payload: item
    };
  }

  async function syncMainData(state) {
    if (syncing) {
      syncQueued = true;
      return;
    }
    syncing = true;
    try {
      do {
        syncQueued = false;
        for (const key of MAIN_KEYS) {
          if (!congregationId && !['memberFunctions', 'memberAssemblyRoles', 'ministryAssignments'].includes(key)) continue;
          const table = TABLE_BY_KEY[key];
          if (key === 'weeks') state[key] = (state[key] || []).map(item => buildRow(key, item, state).payload);
          const current = new Map((state[key] || []).filter(item => item.id).map(item => [item.id, item]));
          const previous = synced[key];
          for (const id of previous.keys()) {
            if (!current.has(id)) {
              const { error } = await client.from(table).delete().eq('id', id);
              if (error) throw error;
            }
          }
          for (const [id, item] of current) {
            if (JSON.stringify(previous.get(id)) === JSON.stringify(item)) continue;
            const { error } = await client.from(table).upsert(buildRow(key, item, state), { onConflict: 'id' });
            if (error) throw error;
          }
          synced[key] = snapshotMap(Array.from(current.values()));
        }
      } while (syncQueued);
    } catch (error) {
      if (hooks.toast) hooks.toast('Synchronisation Supabase : ' + error.message, 'error');
    } finally {
      syncing = false;
    }
  }

  async function enrollMfa() {
    if (!client) return;
    const { data, error } = await client.auth.mfa.enroll({ factorType: 'totp' });
    if (error) {
      setMessage(error.message, true);
      return;
    }
    mfaFactorId = data.id;
    byId('supabaseMfaQr').src = data.totp.qr_code;
    byId('supabaseMfaQr').style.display = 'block';
    byId('supabaseMfaSecret').textContent = data.totp.secret;
    const challenge = await client.auth.mfa.challenge({ factorId: data.id });
    if (challenge.error) {
      setMessage(challenge.error.message, true);
      return;
    }
    mfaChallengeId = challenge.data.id;
    setMessage('Scannez le QR code puis saisissez le code à 6 chiffres.', false);
  }

  async function verifyExistingMfa() {
    if (!client) return;
    const { data, error } = await client.auth.mfa.listFactors();
    if (error) {
      setMessage(error.message, true);
      return;
    }
    const factors = data.all || [];
    const factor = factors.find(item => item.status === 'verified') || factors[0];
    if (!factor) {
      setMessage('Aucun facteur 2FA enregistré. Configurez d’abord la 2FA.', true);
      return;
    }
    mfaFactorId = factor.id;
    const challenge = await client.auth.mfa.challenge({ factorId: factor.id });
    if (challenge.error) {
      setMessage(challenge.error.message, true);
      return;
    }
    mfaChallengeId = challenge.data.id;
    setMessage('Saisissez le code généré par votre application 2FA.', false);
  }

  async function verifyMfa() {
    if (!client || !mfaFactorId || !mfaChallengeId) {
      setMessage('Configurez ou sélectionnez d’abord un facteur 2FA.', true);
      return;
    }
    const { error } = await client.auth.mfa.verify({
      factorId: mfaFactorId,
      challengeId: mfaChallengeId,
      code: byId('supabaseMfaCode').value.trim()
    });
    if (error) {
      setMessage(error.message, true);
      return;
    }
    const refreshed = await client.auth.refreshSession();
    if (refreshed.error) {
      setMessage(refreshed.error.message, true);
      return;
    }
    await handleSession(refreshed.data.session);
  }

  async function listRoles() {
    const { data, error } = await client.from('roles').select('id, label_fr, is_appointed, category, parent_role_id, is_adjoint').order('label_fr');
    if (error) throw error;
    return data || [];
  }

  async function listProfiles() {
    const { data, error } = await client.from('profiles').select('id, full_name, email, phone, role_id, congregation_id, group_id, status, created_at').order('full_name');
    if (error) throw error;
    return data || [];
  }

  async function listServiceGroups(targetCongregationId) {
    let query = client.from('service_groups').select('id, name, congregation_id').order('name');
    if (targetCongregationId) query = query.eq('congregation_id', targetCongregationId);
    const { data, error } = await query;
    if (error) throw error;
    return data || [];
  }

  function isEdgeFunctionUnavailable(error) {
    if (!error) return false;
    const status = Number((error.context && error.context.status) || error.status || 0);
    const msg = String(error.message || '');
    return status === 404
      || /failed to send a request to the edge function|function not found|relay error|not_found/i.test(msg);
  }

  async function invokeManageUsers(payload) {
    if (!client || !client.functions) {
      const err = new Error('Le service serveur de gestion des utilisateurs n’est pas disponible.');
      err.functionUnavailable = true;
      throw err;
    }
    const { data, error } = await client.functions.invoke('manage-users', { body: payload });
    if (error) {
      if (isEdgeFunctionUnavailable(error)) {
        const unavailableErr = new Error('La fonction serveur manage-users n’est pas encore déployée sur Supabase.');
        unavailableErr.functionUnavailable = true;
        throw unavailableErr;
      }
      let message = error.message || 'Erreur lors de la gestion de l’utilisateur.';
      if (error.context && typeof error.context.json === 'function') {
        try {
          const parsed = await error.context.json();
          if (parsed && parsed.error) message = parsed.error;
        } catch (parseErr) {}
      }
      throw new Error(message);
    }
    if (data && data.error) throw new Error(data.error);
    return data;
  }

  async function createUser(values) {
    if (!canManageUsers()) throw new Error('Vous n’êtes pas autorisé à ajouter des utilisateurs.');
    const technical = canManageAllUsers();
    const payload = {
      action: 'create',
      full_name: String(values.full_name || '').trim(),
      email: String(values.email || '').trim().toLowerCase(),
      password: String(values.password || ''),
      phone: String(values.phone || '').trim() || null,
      congregation_id: technical ? (values.congregation_id || null) : congregationId,
      group_id: values.group_id || null,
      role_id: technical ? (values.role_id || 'PROCLAIMER') : (profile.role_id === 'COBE_COORDINATOR' ? (values.role_id || 'PROCLAIMER') : 'PROCLAIMER'),
      status: values.status || 'active'
    };
    if (!payload.full_name) throw new Error('Le nom complet est obligatoire.');
    if (!payload.email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(payload.email)) throw new Error('Saisissez une adresse e-mail valide.');
    if (payload.password.length < 8) throw new Error('Le mot de passe doit contenir au moins 8 caractères.');
    if (payload.role_id === 'TECHNICAL_ADMIN') {
      payload.congregation_id = null;
      payload.group_id = null;
    } else if (payload.status === 'active' && !payload.congregation_id) {
      throw new Error('Sélectionnez une assemblée locale pour ce compte actif.');
    }
    try {
      const result = await invokeManageUsers(payload);
      return result.user;
    } catch (error) {
      if (error.functionUnavailable) {
        throw new Error('Pour créer un compte de connexion (e-mail + mot de passe), déployez la fonction Edge Supabase « manage-users » incluse dans le dépôt.');
      }
      throw error;
    }
  }

  async function updateUser(userId, values) {
    if (!canManageUsers()) throw new Error('Vous n’êtes pas autorisé à modifier des utilisateurs.');
    if (!userId) throw new Error('Identifiant utilisateur manquant.');
    const technical = canManageAllUsers();
    const isSelf = userId === profile.id;
    const payload = {
      action: 'update',
      user_id: userId,
      full_name: values.full_name !== undefined ? String(values.full_name).trim() : undefined,
      phone: values.phone !== undefined ? (String(values.phone).trim() || null) : undefined
    };
    if (values.email !== undefined && technical) payload.email = String(values.email).trim().toLowerCase();
    if (values.password) payload.password = String(values.password);
    if (!isSelf) {
      if (values.group_id !== undefined) payload.group_id = values.group_id || null;
      if (values.status !== undefined) payload.status = values.status;
      if (technical) {
        if (values.congregation_id !== undefined) payload.congregation_id = values.congregation_id || null;
        if (values.role_id !== undefined) payload.role_id = values.role_id;
        if (payload.role_id === 'TECHNICAL_ADMIN') {
          payload.congregation_id = null;
          payload.group_id = null;
        }
      } else if (profile.role_id === 'COBE_COORDINATOR' && values.role_id !== undefined) {
        payload.role_id = values.role_id;
      }
    }
    if (payload.full_name !== undefined && !payload.full_name) {
      throw new Error('Le nom complet est obligatoire.');
    }
    if (payload.password && payload.password.length < 8) {
      throw new Error('Le nouveau mot de passe doit contenir au moins 8 caractères.');
    }
    const needsAuthAdmin = Boolean(payload.password || (payload.email !== undefined && payload.email !== values.current_email));
    try {
      const result = await invokeManageUsers(payload);
      return result.user;
    } catch (error) {
      if (!error.functionUnavailable || needsAuthAdmin) {
        if (error.functionUnavailable && needsAuthAdmin) {
          throw new Error('Modifier l’e-mail ou le mot de passe nécessite la fonction Edge Supabase « manage-users ». Vous pouvez déjà modifier les autres champs sans changer l’e-mail ni le mot de passe.');
        }
        throw error;
      }
      // Safe fallback to direct RLS-protected profiles update when Auth credentials are unchanged.
      const dbValues = {};
      if (payload.full_name !== undefined) dbValues.full_name = payload.full_name;
      if (payload.phone !== undefined) dbValues.phone = payload.phone;
      if (!isSelf) {
        if (payload.group_id !== undefined) dbValues.group_id = payload.group_id;
        if (payload.status !== undefined) dbValues.status = payload.status;
        if (technical && payload.congregation_id !== undefined) dbValues.congregation_id = payload.congregation_id;
        if (payload.role_id !== undefined) dbValues.role_id = payload.role_id;
      }
      const { data, error: dbError } = await client
        .from('profiles')
        .update(dbValues)
        .eq('id', userId)
        .select('id, full_name, email, phone, role_id, congregation_id, group_id, status, created_at')
        .maybeSingle();
      if (dbError) throw dbError;
      if (!data) throw new Error('Utilisateur introuvable ou modification refusée.');
      return data;
    }
  }

  async function deleteUser(userId) {
    if (!canManageUsers()) throw new Error('Vous n’êtes pas autorisé à supprimer des utilisateurs.');
    if (!userId) throw new Error('Identifiant utilisateur manquant.');
    if (userId === profile.id) throw new Error('Vous ne pouvez pas supprimer votre propre compte.');
    try {
      return await invokeManageUsers({ action: 'delete', user_id: userId });
    } catch (error) {
      if (!error.functionUnavailable) throw error;
      const { data, error: dbError } = await client
        .from('profiles')
        .delete()
        .eq('id', userId)
        .select('id')
        .maybeSingle();
      if (dbError) throw dbError;
      if (!data) throw new Error('Utilisateur introuvable ou suppression refusée.');
      return { deleted: true, id: userId, profileOnly: true };
    }
  }

  async function listCongregations() {
    if (!canManageCongregations()) throw new Error('Vous n’êtes pas autorisé à gérer les assemblées.');
    const { data, error } = await client.from('congregations').select('id, name, code, status, created_at').order('name');
    if (error) throw error;
    return data || [];
  }

  async function saveCongregation(id, values) {
    if (!canManageCongregations()) throw new Error('Vous n’êtes pas autorisé à gérer les assemblées.');
    const payload = {
      name: String(values.name || '').trim(),
      code: String(values.code || '').trim().toUpperCase(),
      status: values.status === 'suspended' ? 'suspended' : 'active'
    };
    if (!payload.name || !payload.code) throw new Error('Le nom et le code de l’assemblée sont obligatoires.');
    const response = id
      ? await client.from('congregations').update(payload).eq('id', id).select()
      : await client.from('congregations').insert(payload).select();
    if (response.error) throw response.error;
    if (!response.data || !response.data.length) throw new Error('Assemblée introuvable ou enregistrement refusé.');
    return response.data[0];
  }

  async function listPendingProfiles() {
    if (!canManageCongregations()) throw new Error('Accès réservé aux administrateurs techniques.');
    const { data, error } = await client.from('profiles')
      .select('id, full_name, email, status, created_at')
      .eq('status', 'pending')
      .is('congregation_id', null)
      .order('created_at', { ascending: true });
    if (error) throw error;
    return data || [];
  }

  async function assignPendingProfile(profileId, congregationIdValue) {
    if (!canManageCongregations()) throw new Error('Accès réservé aux administrateurs techniques.');
    if (!profileId || !congregationIdValue) throw new Error('Sélectionnez un compte et une assemblée.');
    const { data, error } = await client.from('profiles')
      .update({ congregation_id: congregationIdValue, role_id: 'PROCLAIMER', status: 'active', group_id: null })
      .eq('id', profileId)
      .eq('status', 'pending')
      .is('congregation_id', null)
      .select('id, full_name, email, congregation_id, role_id, status')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Compte introuvable, déjà traité ou modification refusée.');
    return data;
  }

  async function saveMember(memberId, values) {
    if (!profile || (memberId ? !canEditMembers() : !canAddMembers())) throw new Error('Vous n’êtes pas autorisé à gérer les membres.');
    const technical = canManageCongregations();
    let existing = null;
    if (memberId) {
      const { data, error } = await client.from('members').select('*').eq('id', memberId).maybeSingle();
      if (error) throw error;
      if (!data) throw new Error('Membre introuvable.');
      existing = data;
    }
    const congregationIdValue = technical
      ? (values.congregation_id || (existing && existing.congregation_id))
      : profile.congregation_id;
    if (!congregationIdValue) throw new Error('Sélectionnez une assemblée.');
    if (existing && existing.congregation_id !== congregationIdValue) {
      throw new Error('La congrégation d’un membre ne peut pas être modifiée.');
    }
    if (!technical && existing && existing.congregation_id !== profile.congregation_id) {
      throw new Error('Vous ne pouvez modifier que les membres de votre assemblée.');
    }
    const name = String(values.name || '').trim();
    if (!name) throw new Error('Le nom complet est obligatoire.');
    if (!memberId && !values.id) throw new Error('Identifiant du membre manquant.');
    const role = String(values.role || (existing && existing.role) || 'Proclamateur');
    const group = String(values.group || '').trim();
    const previousPayload = existing && existing.payload ? existing.payload : {};
    const address = values.address !== undefined ? String(values.address).trim() : (previousPayload.address || '');
    const birthDate = values.birth_date !== undefined ? values.birth_date : (previousPayload.birth_date || null);
    const baptismDate = values.baptism_date !== undefined ? values.baptism_date : (previousPayload.baptism_date || null);
    const payload = Object.assign({}, previousPayload, {
      id: memberId || values.id,
      name,
      gender: values.gender || previousPayload.gender || 'H',
      role,
      group,
      phone: String(values.phone || '').trim(),
      address,
      birth_date: birthDate,
      baptism_date: baptismDate,
      notes: String(values.notes || '').trim()
    });
    if (existing && existing.user_id) payload.user_id = existing.user_id;
    const groupId = existing && (existing.group_name === group || previousPayload.group === group)
      ? existing.group_id
      : null;
    const row = {
      congregation_id: congregationIdValue,
      group_id: groupId,
      group_name: group || null,
      role,
      address: address || null,
      birth_date: birthDate,
      baptism_date: baptismDate,
      payload
    };
    if (!memberId) {
      row.id = values.id;
      row.user_id = values.user_id || null;
    }
    const response = memberId
      ? await client.from('members').update(row).eq('id', memberId).select('*').maybeSingle()
      : await client.from('members').insert(row).select('*').maybeSingle();
    if (response.error) throw response.error;
    if (!response.data) throw new Error('Membre introuvable ou enregistrement refusé.');
    return response.data;
  }

  async function deleteMember(memberId) {
    if (!profile || !canDeleteMembers()) throw new Error('Vous n’êtes pas autorisé à supprimer des membres.');
    if (!memberId) throw new Error('Membre introuvable.');
    const { data, error } = await client.from('members').delete().eq('id', memberId).select('id').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Membre introuvable ou suppression refusée.');
    return data;
  }

  async function updateOwnProfile(changes) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const values = {};
    if (changes.full_name !== undefined) values.full_name = String(changes.full_name).trim();
    if (changes.phone !== undefined) values.phone = String(changes.phone).trim() || null;
    if (!values.full_name) throw new Error('Le nom complet est obligatoire.');
    const { data, error } = await client.from('profiles').update(values).eq('id', profile.id).select('*').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Profil introuvable ou modification refusée.');
    profile = data;
    await loadData();
    return profile;
  }

  function canManageFunctionEntries(functionType) {
    if (!profile) return false;
    if (platformAdmin || ['COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN'].includes(profile.role_id)) return true;
    if (profile.role_id === 'SECRETARY' && ['PUBLICATIONS', 'COMPTABLE'].includes(functionType)) return true;
    return currentFunctionRoles.includes(functionType);
  }

  async function listFunctionEntries(functionType) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('assistant_function_entries').select('*').eq('function_type', functionType).order('entry_date', { ascending: false });
    if (error) throw error;
    return data || [];
  }

  async function saveFunctionEntry(values) {
    if (!profile || !canManageFunctionEntries(values.function_type)) {
      throw new Error('Vous n’êtes pas autorisé à gérer ce module de fonction.');
    }
    const congregationIdValue = values.congregation_id || profile.congregation_id;
    if (!congregationIdValue) throw new Error('Sélectionnez une assemblée.');
    const title = String(values.title || '').trim();
    if (!title || !values.entry_date) throw new Error('Renseignez la date et le titre.');
    const row = {
      id: values.id || 'ae_' + Math.random().toString(36).slice(2, 10),
      congregation_id: congregationIdValue,
      function_type: values.function_type,
      member_id: values.member_id || null,
      assignee_user_id: values.assignee_user_id || null,
      group_id: values.group_id || null,
      group_name: values.group_name || null,
      entry_date: values.entry_date,
      title,
      status: values.status || 'Programmé',
      payload: values.payload || {},
      created_by: profile.id
    };
    if (row.member_id && !row.assignee_user_id) {
      const { data: member, error: memberError } = await client.from('members').select('user_id').eq('id', row.member_id).maybeSingle();
      if (memberError) throw memberError;
      row.assignee_user_id = member ? member.user_id : null;
    }
    const response = values.id
      ? await client.from('assistant_function_entries').update(row).eq('id', values.id).select('*').maybeSingle()
      : await client.from('assistant_function_entries').insert(row).select('*').maybeSingle();
    if (response.error) throw response.error;
    if (!response.data) throw new Error('Entrée introuvable ou enregistrement refusé.');
    return response.data;
  }

  async function deleteFunctionEntry(entryId) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data: entry, error: entryError } = await client.from('assistant_function_entries').select('function_type').eq('id', entryId).maybeSingle();
    if (entryError) throw entryError;
    if (!entry || !canManageFunctionEntries(entry.function_type)) throw new Error('Vous n’êtes pas autorisé à supprimer cette entrée.');
    const { data, error } = await client.from('assistant_function_entries').delete().eq('id', entryId).select('id').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Entrée introuvable ou suppression refusée.');
    return data;
  }

  async function listPreachingReports() {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('preaching_reports').select('*').order('report_date', { ascending: false });
    if (error) throw error;
    return data || [];
  }

  async function savePreachingReport(values) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const technical = canManageCongregations();
    const congregationIdValue = values.congregation_id || profile.congregation_id;
    if (!congregationIdValue) throw new Error('Sélectionnez une assemblée.');
    const ownerUserId = technical ? (values.owner_user_id || profile.id) : profile.id;
    const content = String(values.content || '').trim();
    if (!content) throw new Error('Le rapport est obligatoire.');
    const pioneerRole = values.pioneer_role || null;
    const pioneerHours = {
      PIONNIER_AUXILIAIRE: 30,
      PIONNIER_PERMANENT: 50,
      PIONNIER_SPECIAL: 100,
      MISSIONNAIRE: 100
    };
    if (pioneerRole && !pioneerHours[pioneerRole]) throw new Error('Rôle de pionnier invalide.');
    let memberId = values.member_id || null;
    if (!memberId) {
      const { data: member, error: memberError } = await client.from('members').select('id').eq('user_id', ownerUserId).maybeSingle();
      if (memberError) throw memberError;
      memberId = member ? member.id : null;
    }
    const row = {
      id: values.id || 'pr_' + Math.random().toString(36).slice(2, 10),
      congregation_id: congregationIdValue,
      member_id: memberId,
      owner_user_id: ownerUserId,
      report_date: values.report_date || new Date().toISOString().slice(0, 10),
      pioneer_role: pioneerRole,
      hours: pioneerRole ? pioneerHours[pioneerRole] : Number(values.hours) || 0,
      bible_studies: Number(values.bible_studies !== undefined ? values.bible_studies : values.bibleStudies) || 0,
      content,
      status: values.status || 'Envoyé'
    };
    const response = values.id
      ? await client.from('preaching_reports').update(row).eq('id', values.id).select('*').maybeSingle()
      : await client.from('preaching_reports').insert(row).select('*').maybeSingle();
    if (response.error) throw response.error;
    if (!response.data) throw new Error('Rapport introuvable ou enregistrement refusé.');
    return response.data;
  }

  async function deletePreachingReport(reportId) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('preaching_reports').delete().eq('id', reportId).select('id').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Rapport introuvable ou suppression refusée.');
    return data;
  }

  async function listNotifications() {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('notifications').select('*').order('created_at', { ascending: false });
    if (error) throw error;
    return data || [];
  }

  async function markNotificationRead(notificationId) {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('notifications').update({ is_read: true }).eq('id', notificationId).select('*').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Notification introuvable ou modification refusée.');
    return data;
  }

  async function listMeetingAssignments() {
    if (!profile) throw new Error('Aucun profil connecté.');
    const { data, error } = await client.from('meeting_program_assignments').select('*').order('week_start', { ascending: false });
    if (error) throw error;
    return data || [];
  }

  async function saveMeetingAssignment(values) {
    if (!profile || (!canManageMeetingAssignments() && !canManageCongregations())) {
      throw new Error('Vous n’êtes pas autorisé à gérer les attributions de programme.');
    }
    const congregationIdValue = values.congregation_id || congregationId;
    if (!congregationIdValue) throw new Error('Sélectionnez une assemblée.');
    const title = String(values.title || '').trim();
    if (!title || !values.week_start || !values.member_id) throw new Error('Renseignez la semaine, le membre et le titre.');
    const { data: member, error: memberError } = await client.from('members').select('id, user_id, congregation_id').eq('id', values.member_id).maybeSingle();
    if (memberError) throw memberError;
    if (!member || member.congregation_id !== congregationIdValue) throw new Error('Le membre appartient à une autre assemblée.');
    const assigneeUserId = values.assignee_user_id || member.user_id;
    if (!assigneeUserId) throw new Error('Le membre doit être lié à un compte pour recevoir l’attribution.');
    const row = {
      id: values.id || 'ma_' + Math.random().toString(36).slice(2, 10),
      congregation_id: congregationIdValue,
      meeting_program_id: values.meeting_program_id || null,
      member_id: values.member_id,
      assignee_user_id: assigneeUserId,
      week_start: values.week_start,
      session: values.session === 'week-end' ? 'week-end' : 'semaine',
      title,
      notes: String(values.notes || '').trim() || null,
      assigned_by: profile.id
    };
    const response = values.id
      ? await client.from('meeting_program_assignments').update(row).eq('id', values.id).select('*').maybeSingle()
      : await client.from('meeting_program_assignments').insert(row).select('*').maybeSingle();
    if (response.error) throw response.error;
    if (!response.data) throw new Error('Attribution introuvable ou enregistrement refusé.');
    return response.data;
  }

  async function deleteMeetingAssignment(assignmentId) {
    if (!profile || (!canManageMeetingAssignments() && !canManageCongregations())) {
      throw new Error('Vous n’êtes pas autorisé à gérer les attributions de programme.');
    }
    const { data, error } = await client.from('meeting_program_assignments').delete().eq('id', assignmentId).select('id').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Attribution introuvable ou suppression refusée.');
    return data;
  }

  async function adminUpdateProfile(profileId, values) {
    if (!canManageCongregations()) throw new Error('Accès réservé aux administrateurs techniques.');
    if (!profileId) throw new Error('Profil introuvable.');
    const changes = {};
    if (values.full_name !== undefined) {
      const fullName = String(values.full_name).trim();
      if (!fullName) throw new Error('Le nom complet est obligatoire.');
      changes.full_name = fullName;
    }
    if (values.email !== undefined) {
      const email = String(values.email).trim().toLowerCase();
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('Saisissez une adresse e-mail valide.');
      changes.email = email;
    }
    if (values.phone !== undefined) changes.phone = String(values.phone).trim() || null;
    if (values.congregation_id !== undefined) changes.congregation_id = values.congregation_id || null;
    if (values.status !== undefined) {
      if (!['pending', 'active', 'suspended'].includes(values.status)) throw new Error('Statut de profil invalide.');
      changes.status = values.status;
    }
    if (values.group_id !== undefined) changes.group_id = values.group_id || null;
    if (!Object.keys(changes).length) throw new Error('Aucune modification à enregistrer.');
    const { data, error } = await client.from('profiles').update(changes).eq('id', profileId).select('*').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Profil introuvable ou modification refusée.');
    return data;
  }

  async function deleteProfile(profileId) {
    if (!canManageCongregations()) throw new Error('Accès réservé aux administrateurs techniques.');
    if (!profileId) throw new Error('Profil introuvable.');
    const { data, error } = await client.from('profiles').delete().eq('id', profileId).select('id').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Profil introuvable ou suppression refusée.');
    return data;
  }

  async function assignRole(profileId, roleId) {
    if (!canManageRoles()) throw new Error('Vous n’êtes pas autorisé à attribuer des rôles.');
    const accessRoles = ['PROCLAIMER', 'GROUP_OVERSEER', 'SERVICE_OVERSEER', 'SECRETARY', 'COBE', 'COBE_COORDINATOR', 'LOCAL_ADMIN', 'VCM_COORDINATOR', 'TECHNICAL_ADMIN'];
    if (!accessRoles.includes(roleId)) throw new Error('Ce rôle doit être attribué depuis le gestionnaire des fonctions et attributions.');
    const technical = canAssignElevatedRoles();
    if (!technical && ['COBE_COORDINATOR', 'LOCAL_ADMIN', 'TECHNICAL_ADMIN'].includes(roleId)) throw new Error('Ce rôle est réservé à l’administrateur technique.');
    if (profileId === profile.id) throw new Error('Vous ne pouvez pas modifier votre propre rôle.');
    const updates = { role_id: roleId };
    if (roleId === 'TECHNICAL_ADMIN') {
      updates.congregation_id = null;
      updates.group_id = null;
    }
    const { data, error } = await client.from('profiles').update(updates).eq('id', profileId).select('*').maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Profil introuvable.');
    return data;
  }

  async function init(options) {
    hooks = options || {};
    ensureAuthScreen();
    showAuth();
    showLogin();
    if (!isConfigured()) {
      setMessage('Configuration Supabase manquante. Configurez SUPABASE_URL et SUPABASE_PUBLISHABLE_KEY dans les secrets GitHub/Pages.', true);
      return;
    }
    if (!window.supabase) {
      setMessage('Le client Supabase ne peut pas être chargé. Vérifiez votre connexion internet.', true);
      return;
    }
    client = window.supabase.createClient(config.url, config.publishableKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
    });
    try {
      const sessionResult = await client.auth.getSession();
      if (sessionResult.error) throw sessionResult.error;
      if (sessionResult.data.session) await handleSession(sessionResult.data.session);
      client.auth.onAuthStateChange((event, session) => {
        if (event === 'SIGNED_OUT') {
          reset();
          showLogin();
        } else if (session && event !== 'INITIAL_SESSION') {
          Promise.resolve(handleSession(session)).catch(error => {
            setMessage(error.message || 'Impossible de charger votre session. Reconnectez-vous.', true);
            showAuth();
          });
        }
      });
    } catch (error) {
      setMessage(error.message || 'Connexion au service d’authentification impossible. Vérifiez votre réseau.', true);
      showLogin();
    }
  }

  window.SupabaseApp = {
    init,
    saveState,
    loadData,
    getProfile,
    getFunctionRoles,
    canManageRoles,
    canAssignElevatedRoles,
    canManageMembers,
    canAddMembers,
    canEditMembers,
    canDeleteMembers,
    canPublishAssemblyContent,
    canManageAssignments,
    canManageMeetingAssignments,
    canManageFunctionEntries,
    canManageCongregations,
    canManageUsers,
    canManageAllUsers,
    applyRoleVisibility,
    listRoles,
    listProfiles,
    listServiceGroups,
    listCongregations,
    saveCongregation,
    listPendingProfiles,
    assignPendingProfile,
    saveMember,
    deleteMember,
    listFunctionEntries,
    saveFunctionEntry,
    deleteFunctionEntry,
    listPreachingReports,
    savePreachingReport,
    deletePreachingReport,
    listNotifications,
    markNotificationRead,
    listMeetingAssignments,
    saveMeetingAssignment,
    deleteMeetingAssignment,
    adminUpdateProfile,
    deleteProfile,
    createUser,
    updateUser,
    deleteUser,
    updateOwnProfile,
    assignRole,
    enabled: true
  };
})();
