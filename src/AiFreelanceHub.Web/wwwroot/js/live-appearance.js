"use strict";

const toggle = document.querySelector("#hub-appearance");
const appearancePreference = "skill-circuit-live-appearance";
function applyAppearance(mode) {
    document.body.dataset.appearance = mode;
    document.documentElement.dataset.bsTheme = mode;
    toggle.setAttribute("aria-pressed", String(mode === "dark"));
    toggle.title = mode === "dark" ? "Switch to light mode" : "Switch to dark mode";
}
try {
    applyAppearance(localStorage.getItem(appearancePreference) === "light" ? "light" : "dark");
} catch {
    applyAppearance("dark");
}
toggle.addEventListener("click", () => {
    const mode = document.body.dataset.appearance === "dark" ? "light" : "dark";
    applyAppearance(mode);
    try { localStorage.setItem(appearancePreference, mode); }
    catch { /* The current page still supports both modes. */ }
});
