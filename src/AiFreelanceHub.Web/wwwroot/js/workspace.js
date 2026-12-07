import { createWorkspaceData } from "./workspace-data.js";

(() => {
    const workspace = document.getElementById("profile-workspace");
    const freelancerForm = document.getElementById("freelancer-form");
    const clientForm = document.getElementById("client-form");
    const skillsList = document.getElementById("selected-skills");
    const skillSelect = document.getElementById("skill-select");
    const skillForm = document.getElementById("skill-form");
    const serviceGrid = document.getElementById("service-grid");
    const status = document.getElementById("workspace-status");
    const retry = document.getElementById("workspace-retry");
    const endpoint = workspace.dataset.endpoint?.trim();
    let data;
    let saving = false;
    let allSkills = ["Python", "NLP", "Machine learning", "Computer vision", "Data analysis", "Prompt engineering"]
        .map((name) => ({ id: name, name }));
    let catalog = [
        { name: "Chatbot development", description: "Conversational tools for support and common customer questions." },
        { name: "Document data extraction", description: "Turn information in PDFs or invoices into structured records." },
        { name: "Image classification", description: "Build a model to sort images into defined categories." },
        { name: "Data analytics", description: "Clean data, identify trends, and present results clearly." }
    ].map((service) => ({ ...service, id: service.name }));

    function read(key, fallback) {
        try { return JSON.parse(localStorage.getItem("aihub-preview-" + key)) ?? fallback; }
        catch { return fallback; }
    }

    function savePreview(key, value) {
        try {
            localStorage.setItem("aihub-preview-" + key, JSON.stringify(value));
            return true;
        } catch {
            return false;
        }
    }

    function announce(message, persisted) {
        status.textContent = persisted ? message : message + " Changes will reset when you reload.";
    }

    async function persist(section, previewKey, value, message, onSaved) {
        if (saving) return;
        if (!endpoint) {
            announce(message, savePreview(previewKey, value));
            onSaved();
            return;
        }
        if (!data) return;

        saving = true;
        status.textContent = "Saving changes…";
        try {
            await data.save(section, value);
            announce(message, true);
            onSaved();
        } catch (error) {
            status.textContent = "Save failed. " + error.message + " Try again.";
        } finally {
            saving = false;
        }
    }

    function getFormValues(form) {
        return Object.fromEntries([...new FormData(form)].map(([key, value]) => [key, value.trim()]));
    }

    function applyFormValues(form, values) {
        for (const field of form.querySelectorAll("[name]")) {
            if (typeof values?.[field.name] === "string") field.value = values[field.name];
        }
    }

    function element(tag, text, className) {
        const item = document.createElement(tag);
        if (text) item.textContent = text;
        if (className) item.className = className;
        return item;
    }

    let skills = [];
    let services = [];

    function selectedIds(values, items) {
        return Array.isArray(values)
            ? [...new Set(values.filter((id) => items.some((item) => item.id === id)))]
            : [];
    }

    function renderPreview(profile = getFormValues(freelancerForm)) {
        const name = profile.name || "Your name";
        const initials = name.split(/\s+/).slice(0, 2).map((part) => Array.from(part)[0]).join("").toUpperCase();
        document.getElementById("preview-avatar").textContent = initials;
        document.querySelector(".nav-avatar").textContent = initials;
        document.getElementById("preview-name").textContent = name;
        document.getElementById("preview-title").textContent = profile.title;
        document.getElementById("preview-location").textContent = profile.location;
        document.getElementById("preview-bio").textContent = profile.bio;
        const selectedSkillNames = skills.map((id) => allSkills.find((skill) => skill.id === id).name);
        const selectedServiceNames = services.map((id) => catalog.find((service) => service.id === id).name);
        document.getElementById("preview-skills").replaceChildren(...(selectedSkillNames.length ? selectedSkillNames : ["No skills selected"]).map((name) => element("li", name)));
        document.getElementById("preview-services").replaceChildren(...(selectedServiceNames.length ? selectedServiceNames : ["No services selected"]).map((name) => element("li", name)));
    }

    for (const [form, key, message] of [[freelancerForm, "freelancer", "Profile updated."], [clientForm, "client", "Client profile updated."]]) {
        form.addEventListener("submit", (event) => {
            event.preventDefault();
            const values = getFormValues(form);
            const blank = [...form.querySelectorAll("[required]")].find((field) => !values[field.name]);
            if (blank) {
                status.textContent = "Fill in all required fields.";
                blank.focus();
                return;
            }
            persist(key, key, values, message, () => {
                if (form === freelancerForm) renderPreview(values);
            });
        });
    }

    function renderSkills() {
        const chips = skills.map((id) => {
            const { name } = allSkills.find((skill) => skill.id === id);
            const item = element("li", name);
            const button = element("button", "×", "remove-chip");
            button.type = "button";
            button.setAttribute("aria-label", "Remove " + name);
            button.addEventListener("click", () => {
                const next = skills.filter((selected) => selected !== id);
                persist("skillIds", "skills", next, "Removed " + name + ".", () => {
                    skills = next;
                    const moveFocus = document.activeElement === button;
                    renderSkills();
                    renderPreview();
                    if (moveFocus) skillSelect.focus();
                });
            });
            item.append(button);
            return item;
        });
        skillsList.replaceChildren(...chips);
        const available = allSkills.filter(({ id }) => !skills.includes(id));
        const placeholder = available.length ? "Select a skill" : (allSkills.length ? "All skills added" : "No skills available");
        skillSelect.replaceChildren(new Option(placeholder, ""),
            ...available.map(({ id, name }) => new Option(name, String(id))));
        skillSelect.disabled = !available.length;
        skillForm.querySelector("button").disabled = !available.length;
    }

    skillForm.addEventListener("submit", (event) => {
        event.preventDefault();
        const skill = allSkills.find(({ id }) => String(id) === skillSelect.value);
        if (!skill || skills.includes(skill.id)) return;
        const next = [...skills, skill.id];
        persist("skillIds", "skills", next, "Added " + skill.name + ".", () => {
            skills = next;
            renderSkills();
            renderPreview();
        });
    });

    function renderServices(focusId) {
        const items = catalog.map(({ id, name, description }) => {
            const card = element("article", null, "service-card");
            const selected = services.includes(id);
            const badge = element("span", selected ? "On your profile" : "Available", "service-state");
            const heading = element("h3", name);
            const detail = element("p", description);
            const button = element("button", selected ? "Remove" : "Add to profile", selected ? "secondary-action" : "action");
            button.type = "button";
            button.setAttribute("aria-label", (selected ? "Remove " : "Add ") + name);
            button.dataset.service = String(id);
            button.addEventListener("click", () => {
                const next = selected ? services.filter((item) => item !== id) : [...services, id];
                persist("serviceIds", "services", next, (selected ? "Removed " : "Added ") + name + ".", () => {
                    services = next;
                    renderServices(document.activeElement === button ? id : undefined);
                    renderPreview();
                });
            });
            card.append(badge, heading, detail, button);
            return card;
        });
        serviceGrid.replaceChildren(...(items.length ? items : [element("p", "No services available.")]));
        if (focusId !== undefined) [...serviceGrid.querySelectorAll("button")].find((button) => button.dataset.service === String(focusId))?.focus();
    }

    const tabs = [...document.querySelectorAll("[data-tab]")];
    const tabList = workspace.querySelector("[role='tablist']");
    if (document.body.classList.contains("sidebar-preview")) {
        const desktop = window.matchMedia("(min-width: 621px)");
        const setOrientation = () => tabList.setAttribute("aria-orientation", desktop.matches ? "vertical" : "horizontal");
        setOrientation();
        desktop.addEventListener("change", setOrientation);
    }

    function activate(tab, moveFocus = false) {
        for (const candidate of tabs) {
            const selected = candidate === tab;
            candidate.setAttribute("aria-selected", String(selected));
            candidate.tabIndex = selected ? 0 : -1;
            document.getElementById(candidate.getAttribute("aria-controls")).hidden = !selected;
        }
        if (!data) status.textContent = "";
        if (moveFocus) tab.focus();
    }

    tabs.forEach((tab) => {
        tab.addEventListener("click", () => activate(tab));
        tab.addEventListener("keydown", (event) => {
            const visibleTabs = tabs.filter((candidate) => !candidate.hidden);
            const index = visibleTabs.indexOf(tab);
            const vertical = tabList.getAttribute("aria-orientation") === "vertical";
            const target = {
                [vertical ? "ArrowDown" : "ArrowRight"]: visibleTabs[(index + 1) % visibleTabs.length],
                [vertical ? "ArrowUp" : "ArrowLeft"]: visibleTabs[(index + visibleTabs.length - 1) % visibleTabs.length],
                Home: visibleTabs[0],
                End: visibleTabs.at(-1)
            }[event.key];
            if (!target) return;
            event.preventDefault();
            activate(target, true);
        });
    });

    async function loadWorkspace() {
        retry.hidden = true;
        status.textContent = "Loading profile workspace…";
        try {
            data ??= createWorkspaceData({
                endpoint,
                origin: window.location.origin,
                token: workspace.querySelector("[name='__RequestVerificationToken']")?.value
            });
            const snapshot = await data.load();
            allSkills = snapshot.skillCatalog;
            catalog = snapshot.serviceCatalog;
            skills = selectedIds(snapshot.skillIds, allSkills);
            services = selectedIds(snapshot.serviceIds, catalog);

            for (const tab of tabs) {
                tab.hidden = tab.dataset.tab === "client" ? snapshot.client === null : snapshot.freelancer === null;
            }
            const first = tabs.find((tab) => !tab.hidden);
            if (!first) {
                status.textContent = "No profile is linked to your account.";
                return;
            }

            if (snapshot.freelancer) {
                applyFormValues(freelancerForm, snapshot.freelancer);
                renderPreview(snapshot.freelancer);
                renderSkills();
                renderServices();
            }
            if (snapshot.client) applyFormValues(clientForm, snapshot.client);

            tabs[0].parentElement.hidden = false;
            activate(first);
            status.textContent = "";
        } catch (error) {
            status.textContent = "Could not load the profile workspace. " + error.message;
            retry.hidden = false;
        }
    }

    if (endpoint) {
        retry.addEventListener("click", loadWorkspace);
        loadWorkspace();
    } else {
        skills = selectedIds(read("skills", ["Python", "NLP", "Machine learning"]), allSkills);
        services = selectedIds(read("services", ["Chatbot development", "Document data extraction"]), catalog);
        applyFormValues(freelancerForm, read("freelancer", {}));
        applyFormValues(clientForm, read("client", {}));
        renderPreview();
        renderSkills();
        renderServices();
    }
})();
