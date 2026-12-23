(function() {
  'use strict';

  const systemTheme = window.matchMedia('(prefers-color-scheme: dark)');
  const modes = ['auto', 'light', 'dark'];
  const icons = { auto: 'circle-half', light: 'sun-fill', dark: 'moon-fill' };
  const savedTheme = localStorage.getItem('theme');
  // Keep the selected mode separate from the light/dark theme applied to Bootstrap.
  let mode = modes.includes(savedTheme) ? savedTheme : 'auto';

  function applyTheme() {
    const theme = mode === 'auto' ? (systemTheme.matches ? 'dark' : 'light') : mode;
    document.documentElement.setAttribute('data-bs-theme', theme);

    const button = document.getElementById('theme-toggle');
    if (button) {
      button.querySelector('i').className = 'bi bi-' + icons[mode];
      const label = 'Theme: ' + mode + ' (switch to ' + modes[(modes.indexOf(mode) + 1) % modes.length] + ')';
      button.setAttribute('aria-label', label);
      button.setAttribute('title', label);
    }
  }

  // Manual selections override system changes until auto mode is selected again.
  systemTheme.addEventListener('change', function() {
    if (mode === 'auto') applyTheme();
  });

  document.addEventListener('DOMContentLoaded', function() {
    const button = document.getElementById('theme-toggle');
    if (button) {
      button.addEventListener('click', function() {
        mode = modes[(modes.indexOf(mode) + 1) % modes.length];
        try {
          localStorage.setItem('theme', mode);
        } finally {
          applyTheme();
        }
      });
      // The script runs in the head, so update the button once it exists.
      applyTheme();
    }
  });

  // Apply the theme before the page renders to avoid a flash of the wrong theme.
  applyTheme();
})();
