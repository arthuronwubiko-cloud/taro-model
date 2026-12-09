(function () {
  'use strict';

  function initMotion() {
    var targets = document.querySelectorAll('.reveal-target');
    if (!targets.length) return;

    var reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced || !('IntersectionObserver' in window)) {
      targets.forEach(function (el) {
        el.classList.add('is-visible');
      });
      return;
    }

    var observer = new IntersectionObserver(
      function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-visible');
            observer.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.01, rootMargin: '140px 0px 140px 0px' }
    );

    var targetList = Array.prototype.slice.call(targets);

    function revealPassedTargets() {
      var cutoff = (window.innerHeight || document.documentElement.clientHeight || 800) + 140;
      var remaining = [];
      targetList.forEach(function (el) {
        if (el.classList.contains('is-visible')) return;
        if (el.getBoundingClientRect().top <= cutoff) {
          el.classList.add('is-visible');
          observer.unobserve(el);
        } else {
          remaining.push(el);
        }
      });
      targetList = remaining;
      if (!targetList.length) {
        window.removeEventListener('scroll', revealPassedTargets);
        window.removeEventListener('hashchange', revealPassedTargets);
      }
    }

    targetList.forEach(function (el) {
      observer.observe(el);
    });

    revealPassedTargets();
    if (targetList.length) {
      window.addEventListener('scroll', revealPassedTargets, { passive: true });
      window.addEventListener('hashchange', revealPassedTargets);
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initMotion);
  } else {
    initMotion();
  }
})();
