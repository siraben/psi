const tabs = [...document.querySelectorAll('.hero-tabs [role="tab"]')];
const frame = document.querySelector('#hero-unkernel iframe');

function select(tab) {
  for (const item of tabs) {
    const active = item === tab;
    item.setAttribute('aria-selected', String(active));
    item.tabIndex = active ? 0 : -1;
    document.getElementById(item.getAttribute('aria-controls')).hidden = !active;
  }
  // Keep the guest alive when switching back to the screenshot.
  if (tab.id === 'tab-hero-unkernel' && !frame.hasAttribute('src')) {
    frame.src = frame.dataset.src;
  }
}

for (const [index, tab] of tabs.entries()) {
  tab.addEventListener('click', () => select(tab));
  tab.addEventListener('keydown', event => {
    const next = {
      ArrowLeft: (index + tabs.length - 1) % tabs.length,
      ArrowRight: (index + 1) % tabs.length,
      Home: 0,
      End: tabs.length - 1,
    }[event.key];
    if (next === undefined) return;
    event.preventDefault();
    // Manual activation: Enter or Space starts the guest, not arrow navigation.
    tabs.find(item => item.tabIndex === 0).tabIndex = -1;
    tabs[next].tabIndex = 0;
    tabs[next].focus();
  });
}

document.querySelector('.hero-tabs').hidden = false;
