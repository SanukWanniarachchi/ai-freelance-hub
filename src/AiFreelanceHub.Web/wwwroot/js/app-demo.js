
"use strict";

const app = document.querySelector("#hub-app");
const dialog = document.querySelector("#hub-dialog");
const error = document.querySelector("#hub-error");
const status = document.querySelector("#hub-status");
const appearance = document.querySelector("#hub-appearance");
const key = "ai-hub-workflow-demo-v1";
const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"})[c]);
const money = cents => "LKR " + (cents / 100).toLocaleString("en-LK", {maximumFractionDigits: 2});
const today = () => new Date().toISOString().slice(0, 10);
const id = () => crypto.randomUUID();
const entry = (id, name) => ({id, name, active: true});
const initial = () => ({
    skills: [entry("nlp", "NLP"), entry("python", "Python"), entry("ocr", "OCR"), entry("data", "Data Analytics")],
    services: [entry("chat", "Chatbot development"), entry("docs", "Document AI"), entry("analysis", "Data and analytics")],
    client: { name: "Harbor Retail", location: "Colombo", about: "Online retail and customer support.", active: true },
    freelancer: { name: "Nimal Silva", title: "AI automation specialist", location: "Colombo", about: "I build chatbots and document processing tools.", skills: ["nlp", "python"], services: ["chat"], active: true },
    projects: [
        { id: "chatbot", title: "Customer support chatbot", service: "chat", skills: ["nlp", "python"], budget: 4500000, brief: "Answer common customer support questions.", status: "Open" },
        { id: "invoice", title: "Invoice OCR prototype", service: "docs", skills: ["ocr"], budget: 6500000, brief: "Extract supplier names, invoice numbers, and totals from PDFs.", status: "Open" },
    ],
    proposals: [], assignments: [], payments: [], reviews: [], disputes: [],
});

function read(name, fallback) {
    try { return JSON.parse(localStorage.getItem(name)) ?? fallback; }
    catch { return fallback; }
}
function save(name, value) {
    try { localStorage.setItem(name, JSON.stringify(value)); }
    catch { /* Storage is optional for the local demo. */ }
}

let data = read(key, initial());
function setAppearance(mode) {
    const dark = mode === "dark";
    document.body.dataset.appearance = dark ? "dark" : "light";
    appearance.setAttribute("aria-pressed", String(dark));
    appearance.title = dark ? "Switch to light mode" : "Switch to dark mode";
}
setAppearance(read("ai-hub-workflow-appearance", "dark"));
appearance.addEventListener("click", () => {
    const mode = document.body.dataset.appearance === "dark" ? "light" : "dark";
    setAppearance(mode);
    save("ai-hub-workflow-appearance", mode);
});

const roles = {
    client: { label: "Client", pages: {projects:"My projects",talent:"Hire talent",proposals:"Proposals",assignments:"Assignments",payments:"Payments",reviews:"Reviews",profile:"Client profile"} },
    freelancer: { label: "Freelancer", pages: {browse:"Find work",proposals:"My proposals",assignments:"Assignments",payments:"Payments",reviews:"Reviews",profile:"My profile"} },
    admin: { label: "Admin", pages: {overview:"Overview",accounts:"Accounts",catalog:"Catalog",activity:"Projects and proposals",payments:"Payments",support:"Disputes",reports:"Manager reports"} },
};
const actions = new Map();
const emptyFilters = () => ({query:"", service:"", skill:""});
let filters = emptyFilters();

function announce(message) {
    status.textContent = message;
    status.hidden = !message;
}
function update(message) {
    save(key, data);
    render();
    announce(message);
}
function button(label, callback, primary = false) {
    const name = String(actions.size);
    actions.set(name, callback);
    return `<button type="button" data-action-id="${name}" class="${primary ? "design-primary" : ""}">${esc(label)}</button>`;
}
function row(title, detail, state = "", buttons = "") {
    return `<li><div><strong>${esc(title)}</strong><small>${esc(detail)}</small></div><div class="hub-row-actions">${state ? `<span class="design-status">${esc(state)}</span>` : ""}${buttons}</div></li>`;
}
function panel(title, rows, empty = "Nothing to show yet.") {
    return `<section class="design-panel"><h3>${esc(title)}</h3>${rows.length ? `<ul class="design-records">${rows.join("")}</ul>` : `<p class="hub-empty">${esc(empty)}</p>`}</section>`;
}
function metrics(values) {
    return `<div class="design-metrics">${values.map(([label,value]) => `<div class="design-metric"><span>${esc(label)}</span><strong>${esc(value)}</strong></div>`).join("")}</div>`;
}

const catalog = (kind, key) => data[kind].find(x => x.id === key)?.name ?? "Unknown";
const names = (kind, ids) => ids.map(x => catalog(kind, x)).join(", ");
const project = item => data.projects.find(x => x.id === item.projectId);
const assignment = payment => data.assignments.find(x => x.id === payment.assignmentId);
const total = (a, type) => data.payments.filter(x => x.assignmentId === a.id && x.status === type).reduce((sum,x) => sum+x.amount, 0);
const confirmed = a => total(a, "Confirmed");
const remaining = a => a.amount - confirmed(a) - total(a, "Pending");
const active = role => data[role]?.active === true;

function field(label, name, value = "", opts = {}) {
    const attrs = `name="${name}" ${opts.optional ? "" : "required"}`;
    const limits = opts.max === undefined ? "" : ` min="${opts.min}" max="${opts.max}" step="${opts.step ?? 1}"`;
    return `<label>${esc(label)}${opts.multiline ? `<textarea ${attrs} maxlength="2000">${esc(value)}</textarea>` :
        `<input ${attrs} type="${opts.type ?? "text"}" value="${esc(value)}" maxlength="150"${limits} />`}</label>`;
}
function select(label, name, entries, selected = "", placeholder = "") {
    return `<label>${esc(label)}<select name="${name}" ${placeholder ? "" : "required"}>${placeholder ? `<option value="">${esc(placeholder)}</option>` : ""}${entries.map(x => `<option value="${esc(x.id)}" ${x.id === selected ? "selected" : ""}>${esc(x.name)}</option>`).join("")}</select></label>`;
}
function checks(label, kind, selected = []) {
    const list = data[kind].filter(x => x.active || selected.includes(x.id));
    return `<fieldset><legend>${esc(label)}</legend>${list.map(x => `<label><input name="${kind}" type="checkbox" value="${esc(x.id)}" ${selected.includes(x.id) ? "checked" : ""} />${esc(x.name)}</label>`).join("") || "No active entries."}</fieldset>`;
}

let submitDialog;
const value = (fd,name) => String(fd.get(name) ?? "").trim();
const cents = (fd,name) => Math.round(Number(fd.get(name))*100);
function required(fd,name) {
    const result = value(fd,name);
    if (!result) throw Error("Please complete the required fields.");
    return result;
}
function show(title, html, label, callback) {
    document.querySelector("#hub-dialog-title").textContent = title;
    document.querySelector("#hub-fields").innerHTML = html;
    document.querySelector("#hub-submit").textContent = label;
    error.hidden = true;
    submitDialog = callback;
    dialog.showModal();
}
document.querySelector("#hub-cancel").addEventListener("click", () => dialog.close());
document.querySelector("#hub-form").addEventListener("submit", event => {
    event.preventDefault();
    try {
        const message = submitDialog(new FormData(event.currentTarget));
        dialog.close();
        update(message);
    } catch (failure) {
        error.textContent = failure.message;
        error.hidden = false;
    }
});


function post() {
    const services = data.services.filter(x => x.active);
    if (!services.length) { announce("Staff must add an active service first."); return; }
    show("Post a project", field("Project title","title") + select("Service","service",services) +
        field("Budget (LKR)","budget","",{type:"number",min:1,max:9999999,step:.01}) +
        field("Project brief","brief","",{multiline:true}) + checks("Required skills","skills"),
    "Publish project", fd => {
        data.projects.unshift({id:id(), title:required(fd,"title"), service:value(fd,"service"), skills:fd.getAll("skills"),
            budget:cents(fd,"budget"), brief:required(fd,"brief"), status:"Open"});
        return "Project published. It is now visible under Find Work.";
    });
}
function propose(p) {
    show("Submit proposal", `<p>${esc(p.title)}</p>` +
        field("Bid (LKR)","bid","",{type:"number",min:1,max:9999999,step:.01}) +
        field("Delivery days","days","",{type:"number",min:1,max:365}) +
        field("Cover letter","message","",{multiline:true}), "Send proposal", fd => {
            if (p.status !== "Open" || data.proposals.some(x => x.projectId === p.id)) throw Error("A proposal cannot be added to this project.");
            data.proposals.unshift({id:id(),projectId:p.id,bid:cents(fd,"bid"),days:Number(fd.get("days")),message:required(fd,"message"),state:"Submitted"});
            return "Proposal submitted. Switch to the client portal to review it.";
        });
}
function accept(p) {
    const job = project(p);
    show("Accept proposal", `<p>${esc(job.title)} · ${esc(data.freelancer.name)} · ${money(p.bid)}</p>`, "Confirm acceptance", () => {
        if (job.status !== "Open" || p.state !== "Submitted") throw Error("This proposal is no longer eligible.");
        p.state = "Accepted";
        job.status = "In Progress";
        data.assignments.unshift({id:id(),projectId:job.id,amount:p.bid,date:today()});
        return "Proposal accepted. The assignment is active.";
    });
}
function cancelProject(p) {
    show("Cancel project", `<p>${esc(p.title)}</p>`, "Confirm cancellation", () => {
        p.status = "Cancelled";
        for (const proposal of data.proposals.filter(x => x.projectId === p.id && x.state === "Submitted")) proposal.state = "Closed";
        return "Project cancelled.";
    });
}
function editProfile(role) {
    const profile = data[role];
    const freelancer = role === "freelancer";
    const fields = field(freelancer ? "Full name" : "Organization name","name",profile.name) +
        field("Location","location",profile.location,{optional:true}) +
        field(freelancer ? "Bio" : "About","about",profile.about,{multiline:true,optional:true});
    const extra = freelancer ? field("Professional title","title",profile.title) +
        checks("AI skills","skills",profile.skills) + checks("AI services","services",profile.services) : "";
    show("Edit profile", fields + extra, "Save profile", fd => {
        const name = required(fd,"name");
        if (freelancer) Object.assign(profile, {title:required(fd,"title"),skills:fd.getAll("skills"),services:fd.getAll("services")});
        Object.assign(profile, {name,location:value(fd,"location"),about:value(fd,"about")});
        return "Profile saved.";
    });
}
function record(a) {
    show("Record demo payment", `<p>Available to record: ${money(remaining(a))}</p>` +
        field("Amount (LKR)","amount","",{type:"number",min:.01,max:remaining(a)/100,step:.01}), "Record payment", fd => {
            const amount = cents(fd,"amount");
            if (amount <= 0 || amount > remaining(a)) throw Error("The amount exceeds the available balance.");
            data.payments.unshift({id:id(),assignmentId:a.id,amount,status:"Pending",date:today()});
            return "Demo payment recorded. Staff can confirm it in Payments.";
        });
}
function decide(payment) {
    const choices = [{id:"Confirmed",name:"Confirmed"},{id:"Failed",name:"Failed"}];
    show("Update payment status", select("New status","status",choices), "Update payment", fd => {
        const result = value(fd,"status"), a = assignment(payment);
        if (result === "Confirmed" && confirmed(a) + payment.amount > a.amount) throw Error("The confirmed total would exceed the agreed amount.");
        payment.status = result;
        return "Payment status updated.";
    });
}
function complete(a) {
    const p = project(a);
    show("Complete assignment", `<p>Mark ${esc(p.title)} as completed and open it for reviews.</p>`, "Confirm completion", () => {
        p.status = "Completed";
        return "Assignment completed. Both parties can now review.";
    });
}
function review(a, role) {
    show("Leave a review", field("Rating (1–5)","rating","5",{type:"number",min:1,max:5}) +
        field("Comment","comment","",{optional:true,multiline:true}), "Submit review", fd => {
        if (project(a).status !== "Completed" || data.reviews.some(x => x.assignmentId === a.id && x.role === role)) throw Error("This assignment is no longer eligible for review.");
        data.reviews.unshift({assignmentId:a.id,role,rating:Number(fd.get("rating")),comment:value(fd,"comment")});
        return "Review submitted.";
    });
}
function dispute(a, role) {
    show("Raise a dispute", field("Describe the issue","issue","",{multiline:true}), "Submit dispute", fd => {
        data.disputes.unshift({assignmentId:a.id,role,issue:required(fd,"issue"),state:"Open"});
        return "Dispute submitted to staff.";
    });
}
function editCatalog(kind, item) {
    const noun = kind === "skills" ? "skill" : "service";
    show((item ? "Edit " : "Add ") + noun, field(noun === "skill" ? "Skill name" : "Service name","name",item?.name), "Save " + noun, fd => {
        const name = required(fd,"name");
        if (data[kind].some(x => x.id !== item?.id && x.name.toLowerCase() === name.toLowerCase())) throw Error("This name is already in the catalog.");
        if (item) item.name = name;
        else data[kind].push(entry(id(), name));
        return "Catalog updated.";
    });
}

function browse() {
    const filterForm = `<form class="hub-filters" id="hub-filter">
        <label>Search projects<input type="search" name="query" value="${esc(filters.query)}" /></label>
        ${select("Service","service",data.services.filter(x=>x.active),filters.service,"All services")}
        ${select("Skill","skill",data.skills.filter(x=>x.active),filters.skill,"All skills")}
        <button type="submit">Apply filters</button>${button("Clear filters", () => { filters = emptyFilters(); render(); })}
    </form>`;
    const matches = data.projects.filter(p => p.status === "Open" && (!filters.service || p.service === filters.service) &&
        (!filters.skill || p.skills.includes(filters.skill)) &&
        [p.title,p.brief,names("skills",p.skills)].some(x => x.toLowerCase().includes(filters.query.toLowerCase())));
    return filterForm + panel("Open projects", matches.map(p => {
        const submitted = data.proposals.some(x => x.projectId === p.id);
        return row(p.title,`${data.client.name} · ${catalog("services",p.service)} · ${money(p.budget)} · ${names("skills",p.skills) || "Any skills"} · ${p.brief}`,
            submitted ? "Proposal sent" : "Open", !submitted && active("freelancer") ? button("Submit proposal", () => propose(p)) : "");
    }), "No open projects match these filters.");
}
function payments(role) {
    const balances = data.assignments.map(a => row(project(a).title,
        `Agreed ${money(a.amount)} · Confirmed ${money(confirmed(a))} · Pending ${money(total(a,"Pending"))} · Balance ${money(a.amount-confirmed(a))}`,
        "", role === "client" && active(role) && remaining(a) > 0 ? button("Record payment", () => record(a)) : ""));
    const transactions = data.payments.map(p => row(project(assignment(p)).title, `${money(p.amount)} · ${p.date}`, p.status,
        role === "admin" && p.status === "Pending" ? button("Update status", () => decide(p)) : ""));
    return panel("Assignment balances",balances) + panel("Payment records",transactions);
}
function reviews(role) {
    const eligible = data.assignments.filter(a => project(a).status === "Completed");
    return panel("Completed assignments",eligible.map(a => {
        const done = data.reviews.some(x => x.assignmentId === a.id && x.role === role);
        return row(project(a).title, role === "client" ? data.freelancer.name : data.client.name,
            done ? "Reviewed" : "Completed", !done && active(role) ? button("Leave review", () => review(a,role)) : "");
    }),"Complete an assignment to leave feedback.") + panel("Submitted reviews",data.reviews.map(r =>
        row(project(assignment(r)).title, `${data[r.role].name} · ${r.comment || "No comment"}`,r.rating+"/5")));
}
function reports() {
    const paid = data.payments.filter(x => x.status === "Confirmed");
    const monthTotals = new Map();
    for (const p of paid) {
        const month = p.date.slice(0,7);
        monthTotals.set(month,(monthTotals.get(month) ?? 0)+p.amount);
    }
    const ratings = data.reviews.filter(r => r.role === "client");
    return metrics([["Projects",data.projects.length],["Completed",data.projects.filter(x=>x.status==="Completed").length],
        ["Confirmed revenue",money(paid.reduce((sum,x)=>sum+x.amount,0))]]) +
        panel("Monthly confirmed payments",[...monthTotals].sort().reverse().map(([month,total])=>row(month,money(total)))) +
        panel("Projects by service",data.services.map(x=>row(x.name,data.projects.filter(p=>p.service===x.id).length+" projects"))) +
        panel("Account activity",[row(data.client.name,data.projects.length+" projects posted"),
            row(data.freelancer.name,data.proposals.length+" proposals · "+names("skills",data.freelancer.skills),
                ratings.length ? (ratings.reduce((sum,x)=>sum+x.rating,0)/ratings.length).toFixed(1)+"/5" : "No ratings")]);
}


function content(role, view) {
    switch (view) {
        case "projects":
            return panel("Project briefs", data.projects.map(p => row(p.title,
                `${catalog("services",p.service)} · ${money(p.budget)} · ${names("skills",p.skills) || "Any skills"} · ${p.brief}`,
                p.status, p.status === "Open" && active(role) ? button("Cancel project", () => cancelProject(p)) : "")));
        case "talent": {
            const f = data.freelancer;
            return panel("Freelancers", f.active ? [row(f.name,
                [f.title,f.location,names("skills",f.skills),names("services",f.services),f.about].filter(Boolean).join(" · "), "Available")] : []);
        }
        case "browse":
            return browse();
        case "proposals":
            return panel("Proposals",data.proposals.map(p => row(project(p).title,
                `${data.freelancer.name} · ${money(p.bid)} · ${p.days} days · ${p.message}`,p.state,
                role==="client" && active(role) && p.state==="Submitted" ? button("Accept proposal",()=>accept(p)) : "")));
        case "assignments":
            return panel("Assignments",data.assignments.map(a => {
                const p = project(a);
                const finish = role === "client" && active(role) && p.status === "In Progress" ? button("Mark complete",()=>complete(a)) : "";
                const report = active(role) ? button("Raise dispute",()=>dispute(a,role)) : "";
                return row(p.title,`${data.client.name} and ${data.freelancer.name} · Agreed ${money(a.amount)} · Balance ${money(a.amount-confirmed(a))}`,
                    p.status,finish+report);
            }),"Accept a proposal to create an assignment.");
        case "payments":
            return payments(role);
        case "reviews":
            return reviews(role);
        case "profile": {
            const p = data[role];
            return panel("Profile details",[row(p.name,[p.title,p.location,p.about].filter(Boolean).join(" · "),p.active?"Active":"Suspended")]) +
                (role === "freelancer" ? panel("Skills and services",[
                    row("Skills",names("skills",p.skills) || "None selected"),
                    row("Services",names("services",p.services) || "None selected"),
                ]) : "");
        }
        case "overview":
            return metrics([["Active accounts",["client","freelancer"].filter(active).length],
                ["Open projects",data.projects.filter(x=>x.status==="Open").length],
                ["Confirmed payments",money(data.payments.filter(x=>x.status==="Confirmed").reduce((sum,x)=>sum+x.amount,0))]]) +
                panel("Recent projects",data.projects.slice(0,5).map(p=>row(p.title,money(p.budget),p.status)));
        case "accounts":
            return panel("Demo accounts",["client","freelancer"].map(key => {
                const p=data[key];
                return row(p.name,roles[key].label,p.active?"Active":"Suspended",
                    button(p.active?"Suspend "+p.name:"Reactivate "+p.name,()=>{p.active=!p.active;update("Account updated.");}));
            }));
        case "catalog":
            return ["skills","services"].map(kind => panel(kind==="skills"?"AI skills":"AI services",
                data[kind].map(x => row(x.name,"",x.active?"Active":"Archived",
                    button("Edit "+x.name,()=>editCatalog(kind,x))+
                    button((x.active?"Archive ":"Restore ")+x.name,()=>{x.active=!x.active;update("Catalog updated.");})))
                    .concat([`<li>${button(kind==="skills"?"Add skill":"Add service",()=>editCatalog(kind),true)}</li>`]))).join("");
        case "activity":
            return panel("Projects",data.projects.map(p=>row(p.title,money(p.budget),p.status))) +
                panel("Proposals",data.proposals.map(p=>row(project(p).title,money(p.bid),p.state)));
        case "support":
            return panel("Reported disputes",data.disputes.map(x=>row(project(assignment(x)).title,
                `${roles[x.role].label} · ${x.issue}`,x.state,x.state==="Open" ?
                button("Resolve",()=>{x.state="Resolved";update("Dispute resolved.");}) : "")));
        case "reports":
            return reports();
    }
}


function landing() {
    return `<div class="hub-landing">
        <section class="hub-hero" aria-labelledby="hub-hero-title">
            <div class="hub-hero-copy">
                <h1 id="hub-hero-title">Find the right fit<br /> <span class="hub-hero-gradient">for AI work.</span></h1>
                <p>Hire a specialist for your next project, or find work that matches what you do best.</p>
            </div>
            <div class="hub-hero-art" aria-hidden="true">
                <div class="hub-hero-pattern">
                    <span>+</span><span>·</span><span>◇</span><span>✦</span><span>×</span><span>◦</span>
                    <span>◇</span><span>+</span><span>◦</span><span>·</span><span>✦</span><span>+</span>
                    <span>·</span><span>×</span><span>✦</span><span>◦</span><span>+</span><span>◇</span>
                    <span>◦</span><span>◇</span><span>+</span><span>✦</span><span>·</span><span>×</span>
                    <span>✦</span><span>◦</span><span>·</span><span>×</span><span>◇</span><span>+</span>
                </div>
                <div class="hub-circuit">
                    <i></i><i></i><i></i>
                    <b></b><b></b><b></b>
                </div>
            </div>
        </section>
        <nav class="hub-choices" aria-label="Choose a marketplace portal">
            <a class="hub-choice hub-choice-hire" href="#client/projects">
                <div><h2>Hire Talent</h2><p>Post a brief and find an AI specialist to build it.</p></div>
                <div class="hub-card-art hub-card-people" aria-hidden="true"><b></b><b></b></div>
                <span>Open client portal <i aria-hidden="true">↗</i></span>
            </a>
            <a class="hub-choice hub-choice-work" href="#freelancer/browse">
                <div><h2>Find Work</h2><p>Explore AI projects and send a proposal for work you can deliver.</p></div>
                <div class="hub-card-art hub-card-brief" aria-hidden="true"><b></b><b></b></div>
                <span>Open freelancer portal <i aria-hidden="true">→</i></span>
            </a>
        </nav>
        <div class="hub-staff">
            <div><strong>Staff access</strong><p>Manage accounts, the catalog, and reports.</p></div>
            <a href="#admin/overview">Open staff portal <span aria-hidden="true">→</span></a>
        </div>
        <div class="hub-foot"><span>Sample data is saved in this browser.</span>${button("Reset demo data", () =>
            show("Reset demo data", "<p>Restore the original demo records in this browser.</p>", "Reset demo", () => {
                data=initial();filters=emptyFilters();return "Demo data reset.";
            }))}</div>
    </div>`;
}

function render() {
    actions.clear();
    const [role, requested] = location.hash.slice(1).split("/");
    if (!Object.hasOwn(roles, role)) { app.innerHTML=landing();return; }
    const portal=roles[role];
    const view=Object.hasOwn(portal.pages,requested)?requested:Object.keys(portal.pages)[0];
    const roleLabel = role==="admin" && view==="reports" ? "Manager report preview" : portal.label;
    const primary = active(role) && view==="projects" ? button("Post a project",post,true) :
        active(role) && view==="profile" ? button("Edit profile",()=>editProfile(role),true) : "";
    app.innerHTML = `<section class="design-portal" aria-label="${esc(roleLabel)} portal">
        <div class="design-portal-header"><strong>${esc(roleLabel)} workspace</strong><a class="design-back" href="#">← Choose a portal</a></div>
        <div class="design-shell">
            <nav class="design-portal-nav" aria-label="Workspace navigation">${Object.entries(portal.pages).map(([key,title]) =>
                `<a href="#${role}/${key}"${key===view?' aria-current="page"':""}>${esc(title)}</a>`).join("")}</nav>
            <div class="design-content">
                <div class="design-title"><h2>${esc(portal.pages[view])}</h2>${primary}</div>
                ${role!=="admin" && !active(role)?'<p class="hub-empty">This demo account is suspended. Staff can reactivate it.</p>':""}
                ${content(role,view)}
            </div>
        </div>
    </section>`;
}
app.addEventListener("click",event=>{
    const target=event.target.closest("[data-action-id]");
    if(target) actions.get(target.dataset.actionId)?.();
});
app.addEventListener("submit",event=>{
    if(event.target.id!=="hub-filter") return;
    event.preventDefault();
    const fd = new FormData(event.target);
    filters={query:value(fd,"query"),service:value(fd,"service"),skill:value(fd,"skill")};
    render();
});
window.addEventListener("hashchange",()=>{ announce("");render(); });
render();
