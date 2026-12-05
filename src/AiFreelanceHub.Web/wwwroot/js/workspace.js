(() => {
    const freelancerForm = document.getElementById("freelancer-form");
    const clientForm = document.getElementById("client-form");
    const skillsList = document.getElementById("selected-skills");
    const skillSelect = document.getElementById("skill-select");
    const skillForm = document.getElementById("skill-form");
    const serviceGrid = document.getElementById("service-grid");
    const status = document.getElementById("workspace-status");
    const allSkills = ["Python", "NLP", "Machine learning", "Computer vision", "Data analysis", "Prompt engineering"];
    const catalog = [
        { name: "Chatbot development", description: "Conversational tools for support and common customer questions." },
        { name: "Document data extraction", description: "Turn information in PDFs or invoices into structured records." },
        { name: "Image classification", description: "Build a model to sort images into defined categories." },
        { name: "Data analytics", description: "Clean data, identify trends, and present results clearly." }
    ];

    function read(key, fallback) {
        try { return JSON.parse(localStorage.getItem("aihub-preview-" + key)) ?? fallback; }
        catch { return fallback; }
    }

    function save(key, value) {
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

    function getFormValues(form) {
        return Object.fromEntries([...new FormData(form)].map(([key, value]) => [key, value.trim()]));
    }

    function restoreForm(form, key) {
        const values = read(key, {});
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

    let skills = read("skills", ["Python", "NLP", "Machine learning"]);
    let services = read("services", ["Chatbot development", "Document data extraction"]);
    skills = Array.isArray(skills) ? [...new Set(skills.filter((skill) => allSkills.includes(skill)))] : [];
    services = Array.isArray(services) ? [...new Set(services.filter((name) => catalog.some((item) => item.name === name)))] : [];

    restoreForm(freelancerForm, "freelancer");
    restoreForm(clientForm, "client");

    function renderPreview() {
        const profile = getFormValues(freelancerForm);
        const name = profile.name || "Your name";
        const initials = name.split(/\s+/).slice(0, 2).map((part) => Array.from(part)[0]).join("").toUpperCase();
        document.getElementById("preview-avatar").textContent = initials;
        document.querySelector(".nav-avatar").textContent = initials;
        document.getElementById("preview-name").textContent = name;
        document.getElementById("preview-title").textContent = profile.title;
        document.getElementById("preview-location").textContent = profile.location;
        document.getElementById("preview-bio").textContent = profile.bio;
        document.getElementById("preview-skills").replaceChildren(...(skills.length ? skills : ["No skills selected"]).map((skill) => element("li", skill)));
        document.getElementById("preview-services").replaceChildren(...(services.length ? services : ["No services selected"]).map((service) => element("li", service)));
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
            announce(message, save(key, values));
            if (form === freelancerForm) renderPreview();
        });
    }

    function renderSkills() {
        const chips = skills.map((skill) => {
            const item = element("li", skill);
            const button = element("button", "×", "remove-chip");
            button.type = "button";
            button.setAttribute("aria-label", "Remove " + skill);
            button.addEventListener("click", () => {
                skills = skills.filter((selected) => selected !== skill);
                announce("Removed " + skill + ".", save("skills", skills));
                renderSkills();
                renderPreview();
                skillSelect.focus();
            });
            item.append(button);
            return item;
        });
        skillsList.replaceChildren(...chips);
        const available = allSkills.filter((skill) => !skills.includes(skill));
        skillSelect.replaceChildren(new Option(available.length ? "Select a skill" : "All skills added", ""),
            ...available.map((skill) => new Option(skill, skill)));
        skillSelect.disabled = !available.length;
        skillForm.querySelector("button").disabled = !available.length;
    }

    skillForm.addEventListener("submit", (event) => {
        event.preventDefault();
        const skill = skillSelect.value;
        if (!allSkills.includes(skill) || skills.includes(skill)) return;
        skills.push(skill);
        announce("Added " + skill + ".", save("skills", skills));
        renderSkills();
        renderPreview();
    });

    function renderServices(focusName) {
        const items = catalog.map(({ name, description }) => {
            const card = element("article", null, "service-card");
            const selected = services.includes(name);
            const badge = element("span", selected ? "On your profile" : "Available", "service-state");
            const heading = element("h3", name);
            const detail = element("p", description);
            const button = element("button", selected ? "Remove" : "Add to profile", selected ? "secondary-action" : "action");
            button.type = "button";
            button.setAttribute("aria-label", (selected ? "Remove " : "Add ") + name);
            button.dataset.service = name;
            button.addEventListener("click", () => {
                services = selected ? services.filter((item) => item !== name) : [...services, name];
                announce((selected ? "Removed " : "Added ") + name + ".", save("services", services));
                renderServices(name);
                renderPreview();
            });
            card.append(badge, heading, detail, button);
            return card;
        });
        serviceGrid.replaceChildren(...items);
        if (focusName) [...serviceGrid.querySelectorAll("button")].find((button) => button.dataset.service === focusName)?.focus();
    }

    const tabs = [...document.querySelectorAll("[data-tab]")];
    function activate(tab, moveFocus = false) {
        for (const candidate of tabs) {
            const selected = candidate === tab;
            candidate.setAttribute("aria-selected", String(selected));
            candidate.tabIndex = selected ? 0 : -1;
            document.getElementById(candidate.getAttribute("aria-controls")).hidden = !selected;
        }
        status.textContent = "";
        if (moveFocus) tab.focus();
    }

    tabs.forEach((tab, index) => {
        tab.addEventListener("click", () => activate(tab));
        tab.addEventListener("keydown", (event) => {
            const target = {
                ArrowRight: tabs[(index + 1) % tabs.length],
                ArrowLeft: tabs[(index + tabs.length - 1) % tabs.length],
                Home: tabs[0],
                End: tabs.at(-1)
            }[event.key];
            if (!target) return;
            event.preventDefault();
            activate(target, true);
        });
    });

    renderPreview();
    renderSkills();
    renderServices();
})();
