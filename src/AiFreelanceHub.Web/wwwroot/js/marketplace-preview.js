(() => {
    const storageKey = "aihub-marketplace-preview-draft";
    const dialog = document.getElementById("project-draft");
    const form = document.getElementById("project-draft-form");
    const error = document.getElementById("project-draft-error");
    const status = document.getElementById("marketplace-status");

    document.getElementById("open-project-draft").addEventListener("click", () => {
        error.textContent = "";
        try {
            const draft = JSON.parse(localStorage.getItem(storageKey));
            for (const key of ["title", "budget", "description"]) {
                if (typeof draft?.[key] === "string") form.elements.namedItem(key).value = draft[key];
            }
        } catch {
            // The draft form can still be used if there is no readable saved draft.
        }
        dialog.showModal();
    });

    document.getElementById("close-project-draft").addEventListener("click", () => dialog.close());

    form.addEventListener("submit", (event) => {
        event.preventDefault();
        const draft = Object.fromEntries([...new FormData(form)].map(([name, value]) => [name, value.trim()]));
        if (!draft.title || !draft.description) {
            error.textContent = "Enter a project title and description.";
            return;
        }
        try {
            localStorage.setItem(storageKey, JSON.stringify(draft));
        } catch {
            error.textContent = "This browser could not save the draft.";
            return;
        }
        status.textContent = "Project draft saved in this browser.";
        dialog.close();
    });
})();
