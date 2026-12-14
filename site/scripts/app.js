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
      var btn = ev.target && ev.target.closest ? ev.target.closest('[data-copy], .copy-btn') : null;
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

    var state = {
      activeBranch: 'combat',
      skillPoints: 20,
      creative: false,
      goldSpent: 0,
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

    function renderTabs() {
      while (branchTabs.firstChild) branchTabs.removeChild(branchTabs.firstChild);
      DATA.SKILL_BRANCHES.forEach(function (b) {
        var btn = el('button', 'tab-btn' + (state.activeBranch === b.id ? ' is-active' : ''), b.title);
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
      renderTabs();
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
            var cls = 'skill-node-card' + (unlocked ? ' is-unlocked' : (avail ? ' is-available' : ''));
            var card = el('article', cls);

            var top = el('div', 'node-top');
            top.appendChild(el('h4', 'node-name', node.name));
            top.appendChild(el('span', 'node-cost', unlocked ? 'ACTIVE' : String(node.cost) + ' SP'));
            card.appendChild(top);

            var reqNames = node.requires.map(function (id) { return nodeById[id] ? nodeById[id].name : id; });
            var reqText = reqNames.length ? 'Requires: ' + reqNames.join(' + ') : 'Root Node';
            card.appendChild(el('div', 'node-req', reqText));
            card.appendChild(el('p', 'node-desc', node.desc));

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
                showToast('Refunded ' + node.name + '.');
                render();
              });
              card.appendChild(undoBtn);
            } else {
              var buyLabel = avail ? 'Unlock (' + node.cost + ' SP)' : 'Prerequisites Locked';
              var buyBtn = el('button', 'btn btn-primary btn-sm', buyLabel);
              buyBtn.type = 'button';
              buyBtn.disabled = !avail;
              buyBtn.addEventListener('click', function () {
                if (!canUnlock(node)) return;
                state.unlocked.add(node.id);
                if (!state.creative) state.skillPoints -= node.cost;
                showToast('Unlocked ' + node.name + '!');
                render();
              });
              card.appendChild(buyBtn);
            }

            grid.appendChild(card);
          });

        band.appendChild(grid);
        tiersHost.appendChild(band);
      });
    }

    if (creativeToggle) {
      creativeToggle.addEventListener('click', function () {
        state.creative = !state.creative;
        render();
      });
    }
    if (respecBtn) {
      respecBtn.addEventListener('click', function () {
        if (state.unlocked.size === 0) {
          showToast('No unlocked nodes to reset.');
          return;
        }
        state.unlocked.clear();
        state.skillPoints = 20;
        if (!state.creative) state.goldSpent += 50;
        showToast('Full Skill Tree Respec complete.');
        render();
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

  function initOsDownloadDetect() {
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
      url = 'https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Windows-x64.exe';
      ctaText = 'Download for Windows (.exe)';
    } else if (low.indexOf('mac') !== -1 || low.indexOf('darwin') !== -1) {
      detected = 'macos';
      label = 'macOS Universal (Apple Silicon & Intel)';
      url = 'https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-macOS-Universal.zip';
      ctaText = 'Download for macOS (.zip)';
    } else if (low.indexOf('linux') !== -1 || low.indexOf('x11') !== -1) {
      detected = 'linux';
      label = 'Linux x86_64';
      url = 'https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Linux-x86_64.tar.gz';
      ctaText = 'Download for Linux (.tar.gz)';
    }
    if (!detected) return;

    var heroBtn = document.getElementById('hero-download-btn');
    if (heroBtn && url) {
      heroBtn.setAttribute('href', url);
      heroBtn.textContent = ctaText;
    }

    var noteEl = document.getElementById('detected-os-note');
    if (noteEl) {
      noteEl.textContent = 'Detected system: ' + label + ' — recommended standalone package highlighted below (no Godot install needed).';
    }

    document.querySelectorAll('[data-dl-card]').forEach(function (card) {
      card.classList.toggle('is-recommended', card.getAttribute('data-dl-card') === detected);
    });

    var matchingTab = document.querySelector('[data-os-tab="' + detected + '"]');
    if (matchingTab) {
      matchingTab.click();
    }
  }

  document.addEventListener('DOMContentLoaded', function () {
    initThemeToggle();
    initMobileNav();
    initCopyButtons();
    initSkillTreePlanner();
    initBestiaryFilter();
    initInstallPage();
    initPlayPage();
    initOsDownloadDetect();
  });
})();
