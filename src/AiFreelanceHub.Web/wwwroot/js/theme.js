(() => {
    const menu = document.querySelector(".palette-menu");
    const options = document.getElementById("palette-options");
    if (!menu || !options) return;

    const palettes = [
        ["lagoon", "Lagoon"], ["ink-lilac", "Ink Lilac"],
        ["terracotta", "Terracotta"], ["alpine", "Alpine"],
        ["olive-paper", "Olive Paper"], ["rosewood", "Rosewood"],
        ["petrol-citrus", "Petrol Citrus"], ["plum-amber", "Plum Amber"],
        ["indigo-ice", "Indigo Ice"], ["cocoa-mint", "Cocoa Mint"]
    ];
    const key = "aihub-preview-palette";
    const summary = menu.querySelector("summary");
    const label = document.getElementById("palette-label");
    const buttons = palettes.map(([id, name]) => {
        const button = document.createElement("button");
        const swatch = document.createElement("span");
        button.type = "button";
        button.className = "palette-option";
        button.dataset.theme = id;
        swatch.className = "swatch";
        swatch.setAttribute("aria-hidden", "true");
        button.append(swatch, name);
        button.addEventListener("click", () => {
            applyPalette(id);
            menu.open = false;
            summary.focus();
        });
        return button;
    });
    options.append(...buttons);

    function applyPalette(id) {
        const [chosenId, name] = palettes.find(([candidate]) => candidate === id) ?? palettes[0];
        document.documentElement.dataset.theme = chosenId;
        label.textContent = name;
        for (const button of buttons) {
            button.setAttribute("aria-pressed", String(button.dataset.theme === chosenId));
        }
        try { localStorage.setItem(key, chosenId); } catch { /* This preview works with storage disabled. */ }
    }

    let saved;
    try { saved = localStorage.getItem(key); } catch { /* Use the default palette. */ }
    applyPalette(saved);
    document.addEventListener("pointerdown", (event) => {
        if (!menu.contains(event.target)) menu.open = false;
    });
    menu.addEventListener("keydown", (event) => {
        if (event.key === "Escape" && menu.open) {
            event.preventDefault();
            menu.open = false;
            summary.focus();
        }
    });
})();
