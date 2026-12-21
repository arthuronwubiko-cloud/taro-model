(function () {
  'use strict';

  var DATA = window.TAROS_DATA || {};

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (typeof text === 'string') node.textContent = text;
    return node;
  }

  function showToast(msg) {
    var toast = document.getElementById('site-toast');
    if (!toast) return;
    toast.textContent = msg;
    toast.classList.remove('hidden');
    window.clearTimeout(showToast._timer);
    showToast._timer = window.setTimeout(function () {
      toast.classList.add('hidden');
    }, 2400);
  }

  function initThemeToggle() {
    var root = document.documentElement;
    var btn = document.getElementById('theme-toggle');
    var stored = null;
    try {
      stored = window.localStorage.getItem('taros-folio-theme');
    } catch (e) {
      stored = null;
    }
    if (stored === 'day') {
      root.setAttribute('data-theme', 'day');
    }

    function syncLabel() {
      if (!btn) return;
      var isDay = root.getAttribute('data-theme') === 'day';
      btn.textContent = isDay ? 'Night Folio' : 'Day Vellum';
      btn.setAttribute('aria-pressed', isDay ? 'true' : 'false');
      btn.setAttribute('aria-label', isDay ? 'Switch to Night Folio theme' : 'Switch to Day Vellum theme');
    }

    syncLabel();
    if (btn) {
      btn.addEventListener('click', function () {
        var isDay = root.getAttribute('data-theme') === 'day';
        if (isDay) {
          root.removeAttribute('data-theme');
        } else {
          root.setAttribute('data-theme', 'day');
        }
        try {
          window.localStorage.setItem('taros-folio-theme', isDay ? 'night' : 'day');
        } catch (e) {
          // ignore storage unavailability
        }
        syncLabel();
      });
    }
  }

  function initMobileNav() {
    var toggle = document.getElementById('nav-toggle');
    var menu = document.getElementById('primary-nav');
    if (!toggle || !menu) return;

    function closeMenu() {
      menu.classList.remove('is-open');
      toggle.setAttribute('aria-expanded', 'false');
    }

    toggle.addEventListener('click', function () {
      var open = menu.classList.toggle('is-open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });

    document.addEventListener('keydown', function (ev) {
      if (ev.key === 'Escape') closeMenu();
    });

    menu.querySelectorAll('a').forEach(function (link) {
      link.addEventListener('click', closeMenu);
    });
  }

  function initCopyButtons() {
    document.addEventListener('click', function (ev) {
      var btn = ev.target && ev.target.closest ? ev.target.closest('[data-copy]') : null;
      if (!btn) return;
      var text = btn.getAttribute('data-copy');
      if (!text) {
        var box = btn.closest('.code-box');
        var pre = box ? box.querySelector('pre') : null;
        text = pre ? pre.textContent : '';
      }
      if (!text) return;

      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(
          function () { showToast('Copied command to clipboard.'); },
          function () { showToast('Clipboard permission unavailable — select text to copy.'); }
        );
      } else {
        showToast('Clipboard API unavailable — copy manually from code block.');
      }
    });
  }

  function initSkillTreePlanner() {
    var container = document.getElementById('skill-tree-app');
    if (!container || !DATA.SKILL_NODES) return;

    var branchTabs = document.getElementById('skill-branch-tabs');
    var tiersHost = document.getElementById('skill-tiers-host');
    var spCountEl = document.getElementById('planner-sp');
    var unlockedCountEl = document.getElementById('planner-unlocked');
    var goldCountEl = document.getElementById('planner-gold');
    var creativeToggle = document.getElementById('planner-creative-btn');
    var respecBtn = document.getElementById('planner-respec-btn');
    var respecConfirmGroup = document.getElementById('planner-respec-confirm-group');
    var respecConfirmBtn = document.getElementById('planner-respec-confirm');
    var respecCancelBtn = document.getElementById('planner-respec-cancel');
    var searchInput = document.getElementById('skill-search');
    var clearFilterBtn = document.getElementById('skill-filter-clear');
    var matchCountEl = document.getElementById('skill-match-count');
    var tagChipsHost = document.getElementById('skill-tag-chips');
    var masteryGrid = document.getElementById('skill-mastery-grid');
    var routeBanner = document.getElementById('skill-route-banner');
    var buildSummaryHost = document.getElementById('skill-build-summary');

    var state = {
      activeBranch: 'combat',
      skillPoints: 20,
      creative: false,
      goldSpent: 0,
      query: '',
      activeTag: '',
      previewTargetId: '',
      respecArmed: false,
      unlocked: new Set()
    };

    var nodeById = {};
    DATA.SKILL_NODES.forEach(function (n) {
      nodeById[n.id] = n;
    });

    function canUnlock(node) {
      if (state.unlocked.has(node.id)) return false;
      if (!state.creative && state.skillPoints < node.cost) return false;
      return node.requires.every(function (req) {
        return state.unlocked.has(req);
      });
    }

    function isLeaf(nodeId) {
      if (!state.unlocked.has(nodeId)) return false;
      return !DATA.SKILL_NODES.some(function (other) {
        return state.unlocked.has(other.id) && other.requires.indexOf(nodeId) !== -1;
      });
    }

    function getUnlockPath(targetId) {
      if (!nodeById[targetId] || state.unlocked.has(targetId)) return [];
      var visited = new Set();
      var path = [];
      function dfs(nid) {
        if (visited.has(nid) || !nodeById[nid] || state.unlocked.has(nid)) return;
        visited.add(nid);
        (nodeById[nid].requires || []).forEach(function (rid) { dfs(rid); });
        path.push(nid);
      }
      dfs(targetId);
      return path;
    }

    function getUnlockPathCost(path) {
      return path.reduce(function (sum, nid) {
        return sum + (nodeById[nid] ? nodeById[nid].cost : 0);
      }, 0);
    }

    function unlockPathTo(targetId) {
      var path = getUnlockPath(targetId);
      if (!path.length) return;
      var cost = getUnlockPathCost(path);
      if (!state.creative && state.skillPoints < cost) {
        showToast('Need ' + String(cost) + ' SP to unlock full path.');
        return;
      }
      path.forEach(function (nid) { state.unlocked.add(nid); });
      if (!state.creative) state.skillPoints -= cost;
      state.respecArmed = false;
      showToast('Unlocked full path (' + String(path.length) + ' nodes, ' + String(cost) + ' SP) -> ' + nodeById[targetId].name);
      render();
    }

    function getMatchedSet() {
      var q = state.query.trim().toLowerCase();
      var tokens = q ? q.split(/\s+/) : [];
      var matched = new Set();
      DATA.SKILL_NODES.forEach(function (n) {
        if (state.activeTag && (!n.tags || n.tags.indexOf(state.activeTag) === -1)) return;
        if (tokens.length) {
          var hay = (n.id + ' ' + n.name + ' ' + n.desc + ' ' + n.branch + ' ' + (n.tags || []).join(' ')).toLowerCase();
          var ok = tokens.every(function (tk) { return hay.indexOf(tk) !== -1; });
          if (!ok) return;
        }
        matched.add(n.id);
      });
      return matched;
    }

    function syncPlannedRouteVisuals() {
      var path = state.previewTargetId ? getUnlockPath(state.previewTargetId) : [];
      var plannedSet = new Set(path);
      tiersHost.querySelectorAll('[data-node-id]').forEach(function (cardEl) {
        var nid = cardEl.getAttribute('data-node-id');
        cardEl.classList.toggle('is-planned', plannedSet.has(nid));
      });
      tiersHost.querySelectorAll('[data-preview-node-id]').forEach(function (btnEl) {
        var pid = btnEl.getAttribute('data-preview-node-id');
        var active = Boolean(state.previewTargetId && state.previewTargetId === pid);
        btnEl.textContent = active ? 'Hide Route' : 'Preview Route';
        btnEl.setAttribute('aria-pressed', active ? 'true' : 'false');
      });
      if (!routeBanner) return;
      while (routeBanner.firstChild) routeBanner.removeChild(routeBanner.firstChild);
      if (!path.length) {
        routeBanner.classList.add('hidden');
        return;
      }
      routeBanner.classList.remove('hidden');
      var cost = getUnlockPathCost(path);
      var canAfford = state.creative || state.skillPoints >= cost;
      var chain = path.map(function (nid) { return nodeById[nid] ? nodeById[nid].name : nid; }).join(' -> ');

      var txtWrap = el('div', 'route-banner-text');
      txtWrap.appendChild(el('strong', '', 'Planned Route (' + (state.creative ? 'Free' : String(cost) + ' SP') + '): '));
      txtWrap.appendChild(document.createTextNode(chain));
      routeBanner.appendChild(txtWrap);

      if (path.length > 1) {
        var btn = el('button', 'btn btn-arcane btn-sm', canAfford ? ('Unlock Full Path (' + (state.creative ? 'Free' : String(cost) + ' SP') + ')') : ('Need ' + String(cost) + ' SP'));
        btn.type = 'button';
        btn.disabled = !canAfford;
        btn.addEventListener('click', function () {
          unlockPathTo(state.previewTargetId);
        });
        routeBanner.appendChild(btn);
      }
    }

    function syncRespecControls() {
      var hasAny = state.unlocked.size > 0;
      if (!hasAny) state.respecArmed = false;
      if (respecBtn) {
        respecBtn.classList.toggle('hidden', state.respecArmed);
        respecBtn.textContent = state.creative ? 'Full Respec (Free)' : 'Full Respec (50g)';
        respecBtn.disabled = !hasAny;
      }
      if (respecConfirmGroup) {
        respecConfirmGroup.classList.toggle('hidden', !state.respecArmed || !hasAny);
      }
      if (respecConfirmBtn) {
        respecConfirmBtn.textContent = state.creative ? 'Confirm Respec (Free)' : 'Confirm Respec (-50g)';
      }
    }

    function renderTagChips(matchedSet) {
      if (!tagChipsHost || !DATA.SKILL_TAGS) return;
      while (tagChipsHost.firstChild) tagChipsHost.removeChild(tagChipsHost.firstChild);
      DATA.SKILL_TAGS.forEach(function (tagName) {
        var chip = el('button', 'tag-chip' + (state.activeTag === tagName ? ' is-active' : ''), tagName);
        chip.type = 'button';
        chip.setAttribute('aria-pressed', state.activeTag === tagName ? 'true' : 'false');
        chip.addEventListener('click', function () {
          state.activeTag = state.activeTag === tagName ? '' : tagName;
          render();
        });
        tagChipsHost.appendChild(chip);
      });
      var filterActive = Boolean(state.query.trim() || state.activeTag);
      if (clearFilterBtn) clearFilterBtn.classList.toggle('hidden', !filterActive);
      if (matchCountEl) {
        matchCountEl.textContent = filterActive
          ? ('Matches: ' + String(matchedSet.size) + ' / ' + String(DATA.SKILL_NODES.length))
          : (String(DATA.SKILL_NODES.length) + ' / ' + String(DATA.SKILL_NODES.length) + ' Nodes');
      }
    }

    function renderMasteryGrid() {
      if (!masteryGrid) return;
      while (masteryGrid.firstChild) masteryGrid.removeChild(masteryGrid.firstChild);
      DATA.SKILL_BRANCHES.forEach(function (b) {
        var bNodes = DATA.SKILL_NODES.filter(function (n) { return n.branch === b.id; });
        var unlockedCnt = bNodes.filter(function (n) { return state.unlocked.has(n.id); }).length;
        var ksUnlocked = bNodes.filter(function (n) { return n.tier === 4 && state.unlocked.has(n.id); }).length;
        var mastered = unlockedCnt >= bNodes.length;

        var card = el('div', 'mastery-card' + (mastered ? ' is-mastered' : ''));
        var head = el('div', 'mastery-head');
        head.appendChild(el('strong', '', b.title.split('(')[0].trim()));
        head.appendChild(el('span', '', String(unlockedCnt) + '/' + String(bNodes.length) + ' · K ' + String(ksUnlocked) + '/2' + (mastered ? ' ★' : '')));
        card.appendChild(head);

        var prog = document.createElement('progress');
        prog.className = 'mastery-progress';
        prog.setAttribute('max', String(bNodes.length));
        prog.setAttribute('value', String(unlockedCnt));
        card.appendChild(prog);

        masteryGrid.appendChild(card);
      });
    }

    function deriveArchetypeTitle(branchCounts, activeKeystones) {
      if (state.unlocked.size === 0) return 'Unawakened Wanderer';
      if (state.unlocked.size >= DATA.SKILL_NODES.length) return 'Grand Astral Paragon';
      if (activeKeystones.length >= 3) return 'Transcendent Polymath';
      var ordered = Object.keys(branchCounts).sort(function (a, b) { return branchCounts[b] - branchCounts[a]; });
      var dom = ordered[0] || 'combat';
      var sec = ordered[1] || '';
      var secCnt = branchCounts[sec] || 0;
      if (activeKeystones.length === 1) {
        return activeKeystones[0].name.replace('KEYSTONE: ', '') + ' Ascendant';
      }
      var names = { combat: 'Vanguard', grapple: 'Tether', waypoint: 'Astral', arcane: 'Arcane', aura: 'Aura' };
      if (sec && secCnt >= 2) {
        return names[dom] + '-' + names[sec] + ' Hybrid';
      }
      return names[dom] + ' Specialist';
    }

    function renderBuildSummary() {
      if (!buildSummaryHost) return;
      while (buildSummaryHost.firstChild) buildSummaryHost.removeChild(buildSummaryHost.firstChild);

      var branchCounts = { combat: 0, grapple: 0, waypoint: 0, arcane: 0, aura: 0 };
      var activeKeystones = [];
      DATA.SKILL_NODES.forEach(function (n) {
        if (state.unlocked.has(n.id)) {
          branchCounts[n.branch] = (branchCounts[n.branch] || 0) + 1;
          if (n.tier === 4) activeKeystones.push(n);
        }
      });

      var head = el('div', 'build-summary-head');
      head.appendChild(el('h3', '', 'Active Build Summary: ' + deriveArchetypeTitle(branchCounts, activeKeystones)));
      head.appendChild(el('span', 'node-cost', String(state.unlocked.size) + ' / ' + String(DATA.SKILL_NODES.length) + ' Unlocked'));
      buildSummaryHost.appendChild(head);

      var ksLine = activeKeystones.length
        ? ('Active Keystones: ' + activeKeystones.map(function (k) { return k.name.replace('KEYSTONE: ', ''); }).join(', '))
        : 'Active Keystones: None yet (unlock Tier 4 nodes at the outer ring)';
      buildSummaryHost.appendChild(el('p', 'node-desc', ksLine));

      var has = function (id) { return state.unlocked.has(id); };
      var meleePct = (has('c_root') ? 10 : 0) + (has('c_key_titan') ? 20 : 0) + (has('a_arm_power') ? 15 : 0) + (has('a_key_sovereign') ? 25 : 0);
      var grapplePct = (has('g_root') ? 15 : 0) + (has('g_reach') ? 35 : 0);
      var movePct = (has('g_glide') ? 15 : 0) + (has('g_key_wind') ? 25 : 0);
      var drPct = (has('a_arm_power') ? 10 : 0) + (has('a_armor_mast') ? 10 : 0);
      var obsPlus = (has('a_obs_sense') ? 1 : 0) + (has('a_key_sage') ? 2 : 0);
      var statItems = [
        ['Melee DMG', '+' + String(meleePct) + '%'],
        ['Skill CD', has('p_overload') ? '-20%' : '0%'],
        ['Spell-Weave', has('p_weave') ? '+50%' : '+30%'],
        ['Grapple Range', '+' + String(grapplePct) + '%'],
        ['Move Speed', '+' + String(movePct) + '%'],
        ['Armor DR', '+' + String(drPct) + '%'],
        ['Obs Dodges', '+' + String(obsPlus)],
        ['Shop Discount', has('a_diplomat') ? '-15%' : '0%'],
        ['Explore Reward', has('w_key_omni') ? '2.00x' : (has('w_root') ? '1.25x' : '1.00x')],
        ['Pool Bonus', '+' + String(has('a_armor_mast') ? 40 : 0) + ' HP / +' + String(has('p_root') ? 25 : 0) + ' SP']
      ];
      var grid = el('div', 'build-stats-grid');
      statItems.forEach(function (pair) {
        var pill = el('div', 'build-stat-pill');
        pill.appendChild(el('span', '', pair[0]));
        pill.appendChild(el('strong', '', pair[1]));
        grid.appendChild(pill);
      });
      buildSummaryHost.appendChild(grid);
    }

    function renderTabs(matchedSet) {
      while (branchTabs.firstChild) branchTabs.removeChild(branchTabs.firstChild);
      var filterActive = Boolean(state.query.trim() || state.activeTag);
      DATA.SKILL_BRANCHES.forEach(function (b) {
        var bNodes = DATA.SKILL_NODES.filter(function (n) { return n.branch === b.id; });
        var unlockedCnt = bNodes.filter(function (n) { return state.unlocked.has(n.id); }).length;
        var matchCnt = bNodes.filter(function (n) { return matchedSet.has(n.id); }).length;
        var suffix = filterActive ? (' [' + String(matchCnt) + ' match]') : (' (' + String(unlockedCnt) + '/9)');
        var btn = el('button', 'tab-btn' + (state.activeBranch === b.id ? ' is-active' : ''), b.title.split('(')[0].trim() + suffix);
        btn.type = 'button';
        btn.setAttribute('role', 'tab');
        btn.setAttribute('aria-selected', state.activeBranch === b.id ? 'true' : 'false');
        btn.addEventListener('click', function () {
          state.activeBranch = b.id;
          render();
        });
        branchTabs.appendChild(btn);
      });
    }

    function render() {
      var matchedSet = getMatchedSet();
      var filterActive = Boolean(state.query.trim() || state.activeTag);

      renderTagChips(matchedSet);
      renderMasteryGrid();
      renderTabs(matchedSet);

      spCountEl.textContent = state.creative ? 'Unlimited (Creative)' : String(state.skillPoints) + ' SP';
      unlockedCountEl.textContent = String(state.unlocked.size) + ' / ' + String(DATA.SKILL_NODES.length);
      goldCountEl.textContent = String(state.goldSpent) + 'g';
      if (creativeToggle) {
        creativeToggle.textContent = state.creative ? 'Creative Sandbox: ON (Free)' : 'Creative Sandbox: OFF';
        creativeToggle.setAttribute('aria-pressed', state.creative ? 'true' : 'false');
      }

      while (tiersHost.firstChild) tiersHost.removeChild(tiersHost.firstChild);
      var branchNodes = DATA.SKILL_NODES.filter(function (n) {
        return n.branch === state.activeBranch;
      });

      var tierTitles = {
        1: 'Tier 1 — Root Entry',
        2: 'Tier 2 — Left / Right Specialization Fork',
        3: 'Tier 3 — Deep Sub-Branches & Special Attacks',
        4: 'Tier 4 — Build-Defining Keystones (Requires Both Tier-3 Parents)'
      };

      [1, 2, 3, 4].forEach(function (tierNum) {
        var band = el('div', 'tier-band');
        band.appendChild(el('h3', 'tier-heading', tierTitles[tierNum]));
        var grid = el('div', 'tier-nodes');

        branchNodes
          .filter(function (n) { return n.tier === tierNum; })
          .forEach(function (node) {
            var unlocked = state.unlocked.has(node.id);
            var avail = canUnlock(node);
            var dimmed = filterActive && !matchedSet.has(node.id);
            var cls = 'skill-node-card' + (unlocked ? ' is-unlocked' : (avail ? ' is-available' : '')) + (dimmed ? ' is-dimmed' : '');
            var card = el('article', cls);
            card.setAttribute('data-node-id', node.id);

            card.addEventListener('mouseenter', function () {
              state.previewTargetId = unlocked ? '' : node.id;
              syncPlannedRouteVisuals();
            });
            card.addEventListener('focusin', function () {
              state.previewTargetId = unlocked ? '' : node.id;
              syncPlannedRouteVisuals();
            });

            var top = el('div', 'node-top');
            top.appendChild(el('h4', 'node-name', node.name));
            var metaBadges = el('div', 'node-meta-badges');
            metaBadges.appendChild(el('span', 'node-tier-badge', 'Tier ' + String(node.tier)));
            metaBadges.appendChild(el('span', 'node-cost', unlocked ? 'ACTIVE' : String(node.cost) + ' SP'));
            top.appendChild(metaBadges);
            card.appendChild(top);

            if (node.tags && node.tags.length) {
              var tagsRow = el('div', 'node-tags');
              node.tags.slice(0, 4).forEach(function (tg) {
                tagsRow.appendChild(el('span', 'node-tag-badge', tg));
              });
              card.appendChild(tagsRow);
            }

            var reqNames = node.requires.map(function (id) { return nodeById[id] ? nodeById[id].name : id; });
            var reqText = reqNames.length ? 'Requires: ' + reqNames.join(' + ') : 'Root Node';
            card.appendChild(el('div', 'node-req', reqText));
            card.appendChild(el('p', 'node-desc', node.desc));

            var actRow = el('div', 'node-actions');
            if (unlocked) {
              var leaf = isLeaf(node.id);
              var undoLabel = leaf
                ? (state.creative ? 'Undo Node (Free)' : 'Undo Leaf (15g)')
                : 'Unlock Child Dependent';
              var undoBtn = el('button', 'btn btn-secondary btn-sm', undoLabel);
              undoBtn.type = 'button';
              undoBtn.disabled = !leaf;
              undoBtn.addEventListener('click', function () {
                if (!isLeaf(node.id)) return;
                state.unlocked.delete(node.id);
                if (!state.creative) {
                  state.skillPoints += node.cost;
                  state.goldSpent += 15;
                }
                state.previewTargetId = '';
                showToast('Refunded ' + node.name + '.');
                render();
              });
              actRow.appendChild(undoBtn);
            } else {
              var path = getUnlockPath(node.id);
              var pathCost = getUnlockPathCost(path);
              var buyLabel = avail ? ('Unlock (' + node.cost + ' SP)') : 'Prerequisites Locked';
              var buyBtn = el('button', 'btn btn-primary btn-sm', buyLabel);
              buyBtn.type = 'button';
              buyBtn.disabled = !avail;
              buyBtn.addEventListener('click', function () {
                if (!canUnlock(node)) return;
                state.unlocked.add(node.id);
                if (!state.creative) state.skillPoints -= node.cost;
                state.previewTargetId = '';
                showToast('Unlocked ' + node.name + '!');
                render();
              });
              actRow.appendChild(buyBtn);

              if (path.length > 1) {
                var canPath = state.creative || state.skillPoints >= pathCost;
                var pathBtn = el('button', 'btn btn-arcane btn-sm', canPath ? ('Unlock Path (' + String(pathCost) + ' SP)') : ('Path: ' + String(pathCost) + ' SP'));
                pathBtn.type = 'button';
                pathBtn.disabled = !canPath;
                pathBtn.addEventListener('click', function () {
                  unlockPathTo(node.id);
                });
                actRow.appendChild(pathBtn);
              }

              var previewing = state.previewTargetId === node.id;
              var previewBtn = el('button', 'btn btn-secondary btn-sm', previewing ? 'Hide Route' : 'Preview Route');
              previewBtn.type = 'button';
              previewBtn.setAttribute('data-preview-node-id', node.id);
              previewBtn.setAttribute('aria-pressed', previewing ? 'true' : 'false');
              previewBtn.addEventListener('click', function () {
                state.previewTargetId = state.previewTargetId === node.id ? '' : node.id;
                syncPlannedRouteVisuals();
              });
              actRow.appendChild(previewBtn);
            }
            card.appendChild(actRow);
            grid.appendChild(card);
          });

        band.appendChild(grid);
        tiersHost.appendChild(band);
      });

      syncPlannedRouteVisuals();
      syncRespecControls();
      renderBuildSummary();
    }

    if (searchInput) {
      searchInput.addEventListener('input', function () {
        state.query = searchInput.value;
        render();
      });
    }
    if (clearFilterBtn) {
      clearFilterBtn.addEventListener('click', function () {
        state.query = '';
        state.activeTag = '';
        if (searchInput) searchInput.value = '';
        render();
      });
    }
    if (creativeToggle) {
      creativeToggle.addEventListener('click', function () {
        state.creative = !state.creative;
        state.respecArmed = false;
        render();
      });
    }
    if (respecBtn) {
      respecBtn.addEventListener('click', function () {
        if (state.unlocked.size === 0) {
          showToast('No unlocked nodes to reset.');
          return;
        }
        state.respecArmed = true;
        syncRespecControls();
      });
    }
    if (respecConfirmBtn) {
      respecConfirmBtn.addEventListener('click', function () {
        state.unlocked.clear();
        state.skillPoints = 20;
        if (!state.creative) state.goldSpent += 50;
        state.respecArmed = false;
        state.previewTargetId = '';
        showToast('Full Skill Tree Respec complete.');
        render();
      });
    }
    if (respecCancelBtn) {
      respecCancelBtn.addEventListener('click', function () {
        state.respecArmed = false;
        syncRespecControls();
      });
    }

    if (branchTabs) {
      branchTabs.addEventListener('keydown', function (ev) {
        if (ev.key !== 'ArrowLeft' && ev.key !== 'ArrowRight') return;
        var tabs = Array.prototype.slice.call(branchTabs.querySelectorAll('[role="tab"]'));
        if (!tabs.length) return;
        var idx = tabs.indexOf(document.activeElement);
        if (idx === -1) {
          idx = DATA.SKILL_BRANCHES.findIndex(function (b) { return b.id === state.activeBranch; });
          if (idx === -1) idx = 0;
        }
        var step = ev.key === 'ArrowRight' ? 1 : -1;
        var nextIdx = (idx + step + tabs.length) % tabs.length;
        ev.preventDefault();
        state.activeBranch = DATA.SKILL_BRANCHES[nextIdx].id;
        render();
        var updatedTabs = branchTabs.querySelectorAll('[role="tab"]');
        if (updatedTabs[nextIdx]) updatedTabs[nextIdx].focus();
      });
    }

    render();
  }

  function initBestiaryFilter() {
    var listHost = document.getElementById('bestiary-list');
    if (!listHost || !DATA.CREATURES) return;

    var searchInput = document.getElementById('bestiary-search');
    var biomeSelect = document.getElementById('bestiary-biome');
    var classSelect = document.getElementById('bestiary-class');
    var countEl = document.getElementById('bestiary-count');

    function renderCreatures() {
      var q = (searchInput ? searchInput.value : '').trim().toLowerCase();
      var biome = biomeSelect ? biomeSelect.value : 'all';
      var cls = classSelect ? classSelect.value : 'all';

      var filtered = DATA.CREATURES.filter(function (c) {
        if (biome !== 'all' && c.biome !== biome) return false;
        if (cls !== 'all' && c.cls !== cls) return false;
        if (q) {
          var shared = (DATA.SHARED_DROPS[c.cls] || []).join(' ');
          var hay = (c.id + ' ' + c.name + ' ' + c.biome + ' ' + c.cls + ' ' + c.mech + ' ' + c.drop + ' ' + shared).toLowerCase();
          if (hay.indexOf(q) === -1) return false;
        }
        return true;
      });

      if (countEl) {
        countEl.textContent = 'Showing ' + String(filtered.length) + ' of ' + String(DATA.CREATURES.length) + ' species';
      }

      while (listHost.firstChild) listHost.removeChild(listHost.firstChild);

      if (!filtered.length) {
        listHost.appendChild(el('p', 'section-lead', 'No species match those filters. Clear search or switch Biome/Classification.'));
        return;
      }

      filtered.forEach(function (c) {
        var card = el('article', 'creature-card');
        var head = el('div', 'creature-head');
        head.appendChild(el('h3', 'creature-name', c.name));
        head.appendChild(el('span', 'tag', c.cls));
        card.appendChild(head);

        var meta = el('p', 'creature-drops');
        meta.textContent = c.biome + ' · Tier: ' + c.tier + ' · ' + c.temp;
        card.appendChild(meta);

        var mechP = el('p', 'creature-drops');
        mechP.appendChild(el('strong', '', 'Signature Mechanic: '));
        mechP.appendChild(document.createTextNode(c.mech));
        card.appendChild(mechP);

        var dropP = el('p', 'creature-drops');
        dropP.appendChild(el('strong', '', 'Special Drop: '));
        dropP.appendChild(document.createTextNode(c.drop));
        card.appendChild(dropP);

        var shared = (DATA.SHARED_DROPS[c.cls] || []).join(', ');
        var sharedP = el('p', 'creature-drops');
        sharedP.appendChild(el('strong', '', 'Class Shared Drops: '));
        sharedP.appendChild(document.createTextNode(shared));
        card.appendChild(sharedP);

        listHost.appendChild(card);
      });
    }

    if (searchInput) searchInput.addEventListener('input', renderCreatures);
    if (biomeSelect) biomeSelect.addEventListener('change', renderCreatures);
    if (classSelect) classSelect.addEventListener('change', renderCreatures);
    renderCreatures();
  }

  function initInstallPage() {
    var osTabs = document.querySelectorAll('[data-os-tab]');
    var osPanels = document.querySelectorAll('[data-os-panel]');
    if (osTabs.length && osPanels.length) {
      osTabs.forEach(function (tab) {
        tab.addEventListener('click', function () {
          var target = tab.getAttribute('data-os-tab');
          osTabs.forEach(function (t) {
            var active = t.getAttribute('data-os-tab') === target;
            t.classList.toggle('is-active', active);
            t.setAttribute('aria-selected', active ? 'true' : 'false');
          });
          osPanels.forEach(function (panel) {
            var match = panel.getAttribute('data-os-panel') === target;
            panel.classList.toggle('hidden', !match);
          });
        });
      });
    }

    var distroTbody = document.getElementById('linux-distro-tbody');
    var distroFilter = document.getElementById('distro-filter');
    if (distroTbody && DATA.LINUX_DISTROS) {
      function renderDistros() {
        var q = (distroFilter ? distroFilter.value : '').trim().toLowerCase();
        while (distroTbody.firstChild) distroTbody.removeChild(distroTbody.firstChild);

        DATA.LINUX_DISTROS.filter(function (d) {
          if (!q) return true;
          return (d.name + ' ' + d.family + ' ' + d.cmd).toLowerCase().indexOf(q) !== -1;
        }).forEach(function (d) {
          var tr = el('tr');
          tr.appendChild(el('td', '', d.rank));
          var tdName = el('td');
          tdName.appendChild(el('strong', '', d.name));
          tdName.appendChild(el('div', 'section-lead', d.family + ' — ' + d.notes));
          tr.appendChild(tdName);

          var tdCmd = el('td');
          tdCmd.appendChild(el('code', '', d.cmd));
          tr.appendChild(tdCmd);

          var tdAct = el('td');
          var copyBtn = el('button', 'btn btn-secondary btn-sm', 'Copy');
          copyBtn.type = 'button';
          copyBtn.setAttribute('data-copy', d.cmd);
          tdAct.appendChild(copyBtn);
          tr.appendChild(tdAct);

          distroTbody.appendChild(tr);
        });
      }

      if (distroFilter) distroFilter.addEventListener('input', renderDistros);
      renderDistros();
    }
  }

  function initPlayPage() {
    // 1. Controls switcher
    var ctrlTabs = document.querySelectorAll('[data-ctrl-mode]');
    var ctrlTbody = document.getElementById('controls-tbody');
    if (ctrlTabs.length && ctrlTbody && DATA.CONTROLS_MODES) {
      function renderControls(mode) {
        ctrlTabs.forEach(function (t) {
          var active = t.getAttribute('data-ctrl-mode') === mode;
          t.classList.toggle('is-active', active);
          t.setAttribute('aria-selected', active ? 'true' : 'false');
        });
        while (ctrlTbody.firstChild) ctrlTbody.removeChild(ctrlTbody.firstChild);
        (DATA.CONTROLS_MODES[mode] || []).forEach(function (row) {
          var tr = el('tr');
          tr.appendChild(el('td', '', row[0]));
          var tdBind = el('td');
          tdBind.appendChild(el('kbd', '', row[1]));
          tr.appendChild(tdBind);
          ctrlTbody.appendChild(tr);
        });
      }
      ctrlTabs.forEach(function (t) {
        t.addEventListener('click', function () {
          renderControls(t.getAttribute('data-ctrl-mode'));
        });
      });
      renderControls('laptop');
    }

    // 2. Forge Sweet-Spot Calculator
    var heatSlider = document.getElementById('forge-heat');
    var timingSlider = document.getElementById('forge-timing');
    var heatVal = document.getElementById('forge-heat-val');
    var timingVal = document.getElementById('forge-timing-val');
    var forgeResult = document.getElementById('forge-result');
    if (heatSlider && timingSlider && forgeResult) {
      function updateForge() {
        var h = Number(heatSlider.value) / 100;
        var t = Number(timingSlider.value) / 100;
        if (heatVal) heatVal.textContent = String(heatSlider.value) + '%';
        if (timingVal) timingVal.textContent = String(timingSlider.value) + '%';
        var score = 1.0 - (Math.abs(h - 0.72) * 1.4 + Math.abs(t - 0.85) * 1.1);
        var rarity = 'Common (1.00x Damage)';
        if (score >= 0.88) rarity = 'Mythic (2.50x Damage)';
        else if (score >= 0.74) rarity = 'Legendary (1.95x Damage)';
        else if (score >= 0.56) rarity = 'Epic (1.55x Damage)';
        else if (score >= 0.38) rarity = 'Rare (1.25x Damage)';
        forgeResult.textContent = 'Precision Score: ' + (score * 100).toFixed(0) + '% — Rolled Tier: ' + rarity;
      }
      heatSlider.addEventListener('input', updateForge);
      timingSlider.addEventListener('input', updateForge);
      updateForge();
    }

    // 3. Pathways & Races Lore
    var pathWall = document.getElementById('pathway-wall');
    if (pathWall && DATA.PATHWAYS) {
      DATA.PATHWAYS.forEach(function (p, idx) {
        pathWall.appendChild(el('span', 'chip', String(idx + 1).padStart(2, '0') + ' · ' + p));
      });
    }

    var raceTbody = document.getElementById('race-lore-tbody');
    if (raceTbody && DATA.RACES_LORE) {
      DATA.RACES_LORE.forEach(function (r) {
        var tr = el('tr');
        var tdName = el('td');
        tdName.appendChild(el('strong', '', r.name));
        tr.appendChild(tdName);
        tr.appendChild(el('td', '', r.weight));
        tr.appendChild(el('td', '', r.lineage));
        raceTbody.appendChild(tr);
      });
    }

    // 4. Commands Table
    var cmdFilter = document.getElementById('command-filter');
    var cmdTbody = document.getElementById('command-tbody');
    if (cmdTbody && DATA.COMMANDS) {
      function renderCmds() {
        var q = (cmdFilter ? cmdFilter.value : '').trim().toLowerCase();
        while (cmdTbody.firstChild) cmdTbody.removeChild(cmdTbody.firstChild);
        DATA.COMMANDS.filter(function (c) {
          if (!q) return true;
          return (c.cmd + ' ' + c.cat + ' ' + c.desc).toLowerCase().indexOf(q) !== -1;
        }).forEach(function (c) {
          var tr = el('tr');
          var tdCmd = el('td');
          tdCmd.appendChild(el('code', '', c.cmd));
          tr.appendChild(tdCmd);
          tr.appendChild(el('td', '', c.cat));
          tr.appendChild(el('td', '', c.desc));
          var tdCopy = el('td');
          var btn = el('button', 'btn btn-secondary btn-sm', 'Copy');
          btn.type = 'button';
          btn.setAttribute('data-copy', c.cmd);
          tdCopy.appendChild(btn);
          tr.appendChild(tdCopy);
          cmdTbody.appendChild(tr);
        });
      }
      if (cmdFilter) cmdFilter.addEventListener('input', renderCmds);
      renderCmds();
    }
  }

  function initReleaseVersionUi() {
    var rel = window.TAROS_RELEASE;
    if (!rel || !rel.baseUrl || !rel.assets) return;

    document.querySelectorAll('[data-dl-asset]').forEach(function (link) {
      var key = link.getAttribute('data-dl-asset');
      if (key && Object.prototype.hasOwnProperty.call(rel.assets, key)) {
        link.setAttribute('href', rel.baseUrl + '/' + rel.assets[key]);
      }
    });

    document.querySelectorAll('[data-dl-filename]').forEach(function (codeEl) {
      var key = codeEl.getAttribute('data-dl-filename');
      if (key && Object.prototype.hasOwnProperty.call(rel.assets, key)) {
        codeEl.textContent = rel.assets[key];
      }
    });

    var banner = document.getElementById('release-version-banner');
    if (banner) {
      while (banner.firstChild) banner.removeChild(banner.firstChild);
      var label = rel.legacyFilenames
        ? 'Legacy build (' + rel.tag + ', ' + rel.buildDate + ' · ' + rel.commit + ')'
        : 'v' + rel.version;
      if (rel.pendingVersion) {
        banner.appendChild(el('strong', '', 'Live Download: ' + label));
        banner.appendChild(document.createTextNode(' — '));
        banner.appendChild(el('code', '', 'v' + rel.pendingVersion));
        banner.appendChild(document.createTextNode(' is currently building and will replace these links automatically once published.'));
      } else {
        banner.appendChild(el('strong', '', 'Current Release: ' + label));
        banner.appendChild(document.createTextNode(' · Built ' + rel.buildDate + ' · Commit '));
        banner.appendChild(el('code', '', rel.commit));
        banner.appendChild(document.createTextNode(' · Tag '));
        banner.appendChild(el('code', '', rel.tag));
      }
    }
  }

  function initOsDownloadDetect() {
    var rel = window.TAROS_RELEASE || null;
    var hasVersion = rel && rel.version && !rel.legacyFilenames;
    var verPart = hasVersion ? 'v' + rel.version + ' ' : '';
    var baseUrl = (rel && rel.baseUrl)
      ? rel.baseUrl
      : 'https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download';
    var assets = (rel && rel.assets) ? rel.assets : {
      windowsExe: 'LegendsOfTheTaros-Windows-x64.exe',
      macosZip: 'LegendsOfTheTaros-macOS-Universal.zip',
      linuxTar: 'LegendsOfTheTaros-Linux-x86_64.tar.gz'
    };

    var raw = '';
    if (navigator.userAgentData && navigator.userAgentData.platform) {
      raw = String(navigator.userAgentData.platform);
    } else {
      raw = String(navigator.platform || navigator.userAgent || '');
    }
    var low = raw.toLowerCase();
    var detected = '';
    var label = 'Windows / macOS / Linux';
    var url = '';
    var ctaText = '';
    if (low.indexOf('win') !== -1) {
      detected = 'windows';
      label = 'Windows 10/11 (64-bit)';
      url = baseUrl + '/' + assets.windowsExe;
      ctaText = 'Download ' + verPart + 'for Windows (.exe)';
    } else if (low.indexOf('mac') !== -1 || low.indexOf('darwin') !== -1) {
      detected = 'macos';
      label = 'macOS Universal (Apple Silicon & Intel)';
      url = baseUrl + '/' + assets.macosZip;
      ctaText = 'Download ' + verPart + 'for macOS (.zip)';
    } else if (low.indexOf('linux') !== -1 || low.indexOf('x11') !== -1) {
      detected = 'linux';
      label = 'Linux x86_64';
      url = baseUrl + '/' + assets.linuxTar;
      ctaText = 'Download ' + verPart + 'for Linux (.tar.gz)';
    }
    if (!detected) return;

    var heroBtn = document.getElementById('hero-download-btn');
    if (heroBtn && url) {
      heroBtn.setAttribute('href', url);
      heroBtn.textContent = ctaText;
    }

    var noteEl = document.getElementById('detected-os-note');
    if (noteEl) {
      var relNote = hasVersion ? ' (release v' + rel.version + ')' : '';
      noteEl.textContent = 'Detected system: ' + label + relNote + ' — recommended standalone package highlighted below (no Godot install needed).';
    }

    document.querySelectorAll('[data-dl-card]').forEach(function (card) {
      card.classList.toggle('is-recommended', card.getAttribute('data-dl-card') === detected);
    });

    var matchingTab = document.querySelector('[data-os-tab="' + detected + '"]');
    if (matchingTab) {
      matchingTab.click();
    }
  }

  function initAscensionAndWeatherShowcase() {
    var maleBtn = document.getElementById('showcase-body-male');
    var femaleBtn = document.getElementById('showcase-body-female');
    var bodyReadout = document.getElementById('showcase-body-readout');
    var seqTrack = document.getElementById('showcase-seq-track');
    var seqReadout = document.getElementById('showcase-seq-readout');
    var weatherGrid = document.getElementById('showcase-weather-grid');
    var weatherReadout = document.getElementById('showcase-weather-readout');

    var selectedBody = 'male';
    var selectedRank = 9;
    var selectedWeather = 'CLEAR';

    function renderBody() {
      if (!bodyReadout || !DATA.BODY_TYPES) return;
      var info = DATA.BODY_TYPES[selectedBody] || DATA.BODY_TYPES.male;
      if (maleBtn) {
        maleBtn.classList.toggle('is-active', selectedBody === 'male');
        maleBtn.setAttribute('aria-pressed', selectedBody === 'male' ? 'true' : 'false');
        maleBtn.textContent = (selectedBody === 'male' ? '● ' : '○ ') + 'Male Silhouette';
      }
      if (femaleBtn) {
        femaleBtn.classList.toggle('is-active', selectedBody === 'female');
        femaleBtn.setAttribute('aria-pressed', selectedBody === 'female' ? 'true' : 'false');
        femaleBtn.textContent = (selectedBody === 'female' ? '● ' : '○ ') + 'Female Silhouette';
      }
      while (bodyReadout.firstChild) bodyReadout.removeChild(bodyReadout.firstChild);
      bodyReadout.appendChild(el('strong', '', info.label + ': '));
      bodyReadout.appendChild(document.createTextNode(info.tailoring + ' ' + info.creatorFlow));
    }

    function renderSeq() {
      if (!seqTrack || !seqReadout || !DATA.ASCENSION_SEQUENCES) return;
      while (seqTrack.firstChild) seqTrack.removeChild(seqTrack.firstChild);
      DATA.ASCENSION_SEQUENCES.forEach(function (item) {
        var b = el('button', 'seq-step' + (item.rank === selectedRank ? ' is-active' : ''), item.label);
        b.type = 'button';
        b.setAttribute('aria-pressed', item.rank === selectedRank ? 'true' : 'false');
        b.addEventListener('click', function () {
          selectedRank = item.rank;
          renderSeq();
        });
        seqTrack.appendChild(b);
      });
      var cur = DATA.ASCENSION_SEQUENCES.find(function (x) { return x.rank === selectedRank; }) || DATA.ASCENSION_SEQUENCES[0];
      while (seqReadout.firstChild) seqReadout.removeChild(seqReadout.firstChild);
      seqReadout.appendChild(el('strong', '', cur.label + ' — ' + cur.title));
      seqReadout.appendChild(document.createTextNode(' · Spirit Pool: ' + String(cur.spirit) + ' · Pathway Resonance: ' + cur.resonance + ' · Coat Evolution: ' + cur.attireVisual + ' (' + cur.auraHint + ')'));
    }

    function renderWeather() {
      if (!weatherGrid || !weatherReadout || !DATA.WEATHER_STATES) return;
      while (weatherGrid.firstChild) weatherGrid.removeChild(weatherGrid.firstChild);
      DATA.WEATHER_STATES.forEach(function (w) {
        var cls = 'weather-btn' + (w.isCrisis ? ' is-crisis' : '') + (w.id === selectedWeather ? ' is-active' : '');
        var btn = el('button', cls, w.label);
        btn.type = 'button';
        btn.setAttribute('aria-pressed', w.id === selectedWeather ? 'true' : 'false');
        btn.addEventListener('click', function () {
          selectedWeather = w.id;
          renderWeather();
        });
        weatherGrid.appendChild(btn);
      });
      var curW = DATA.WEATHER_STATES.find(function (w) { return w.id === selectedWeather; }) || DATA.WEATHER_STATES[0];
      while (weatherReadout.firstChild) weatherReadout.removeChild(weatherReadout.firstChild);
      weatherReadout.appendChild(el('strong', '', curW.label + ' (' + curW.windSpeed + ')'));
      weatherReadout.appendChild(document.createTextNode(' · Surface: ' + curW.surface + ' · Gameplay: ' + curW.effect + ' · Common Biomes: ' + curW.biomes));
    }

    if (maleBtn) {
      maleBtn.addEventListener('click', function () {
        selectedBody = 'male';
        renderBody();
      });
    }
    if (femaleBtn) {
      femaleBtn.addEventListener('click', function () {
        selectedBody = 'female';
        renderBody();
      });
    }
    renderBody();
    renderSeq();
    renderWeather();
  }

  document.addEventListener('DOMContentLoaded', function () {
    initThemeToggle();
    initMobileNav();
    initCopyButtons();
    initSkillTreePlanner();
    initBestiaryFilter();
    initInstallPage();
    initPlayPage();
    initAscensionAndWeatherShowcase();
    initReleaseVersionUi();
    initOsDownloadDetect();
  });
})();
