// --- LOGIN / LOGOUT LOGIC ---
const loginBtn = document.getElementById("login-btn");
const logoutBtn = document.getElementById("logout-btn");
const loginScreen = document.getElementById("login-screen");
const dashboardScreen = document.getElementById("dashboard-screen");
const errorText = document.getElementById("error-text");

loginBtn.addEventListener("click", () => {
  const user = document.getElementById("username-input").value.trim();
  const pass = document.getElementById("password-input").value.trim();

  if (user === "admin" && pass === "1234") {
    errorText.textContent = "";
    loginScreen.classList.add("hidden");
    dashboardScreen.classList.remove("hidden");
    renderProjects(projectsData);
  } else {
    errorText.textContent = "Invalid username or password. Try admin / 1234.";
  }
});

logoutBtn.addEventListener("click", () => {
  dashboardScreen.classList.add("hidden");
  loginScreen.classList.remove("hidden");
  document.getElementById("username-input").value = "";
  document.getElementById("password-input").value = "";
});

// --- PROJECT DATA (FROM SCREENSHOT 1) ---
const projectsData = [
  {
    id: 0,
    title: "Customer support chatbot",
    client: "Harbor Retail",
    budget: 80000,
    budgetText: "LKR 80,000",
    shortDesc: "Build an AI chatbot to handle common customer support questions for our online store.",
    overview:
      "Build an AI-powered chatbot for our online retail store to handle common customer support questions, such as order status, returns, and product information. The chatbot should understand natural language and provide clear, helpful responses.",
    skills: ["Python", "NLP"],
    requirements: [
      "Develop a conversational chatbot (e.g., using Python).",
      "Support common support intents (order status, returns, products, etc.).",
      "Use an NLP approach for intent detection and response generation.",
      "Provide a simple demo or web interface to test the chatbot.",
      "Include clear setup and usage instructions (README)."
    ]
  },
  {
    id: 1,
    title: "Invoice data extraction",
    client: "Pinecrest Logistics",
    budget: 60000,
    budgetText: "LKR 60,000",
    shortDesc: "Develop a model to extract key information from invoices (vendor, date, amount, etc.) and output structured data.",
    overview:
      "Create an automated OCR and document extraction pipeline to read PDF and scanned invoices from logistics vendors and export clean JSON/CSV records.",
    skills: ["Python", "OCR"],
    requirements: [
      "Extract vendor name, invoice date, line items, and total amount.",
      "Support both PDF and image (JPG/PNG) invoice formats.",
      "Provide structured JSON and CSV export.",
      "Include accuracy benchmarks and README setup instructions."
    ]
  },
  {
    id: 2,
    title: "Product image classifier",
    client: "MarketLane",
    budget: 70000,
    budgetText: "LKR 70,000",
    shortDesc: "Create an image classification model to automatically categorize product photos into predefined categories (e.g., clothing, electronics, home).",
    overview:
      "Train and package a computer vision classifier that tags incoming merchant product uploads into 12 retail categories with confidence scores.",
    skills: ["Python", "Computer Vision"],
    requirements: [
      "Train a multi-class image classifier using PyTorch or TensorFlow.",
      "Expose a lightweight REST API or inference script.",
      "Achieve at least 90% validation accuracy on the sample catalog.",
      "Provide evaluation metrics and clear usage documentation."
    ]
  }
];

let selectedProjectId = 0;

function renderProjects(list) {
  const listEl = document.getElementById("project-list");
  listEl.innerHTML = "";

  list.forEach((proj) => {
    const card = document.createElement("div");
    card.className = `project-card ${proj.id === selectedProjectId ? "active" : ""}`;
    card.onclick = () => {
      selectedProjectId = proj.id;
      renderProjects(list);
      renderProjectDetail(proj);
    };

    card.innerHTML = `
      <div class="card-top">
        <h3>${proj.title}</h3>
        <span class="price-tag">${proj.budgetText}</span>
      </div>
      <div class="client-name">${proj.client}</div>
      <p class="card-desc">${proj.shortDesc}</p>
      <div class="tag-row">
        ${proj.skills.map((s) => `<span class="tag">${s}</span>`).join("")}
      </div>
    `;
    listEl.appendChild(card);
  });

  const activeProj = list.find((p) => p.id === selectedProjectId) || list[0];
  if (activeProj) {
    renderProjectDetail(activeProj);
  }
}

function renderProjectDetail(proj) {
  const panel = document.getElementById("project-detail-panel");
  panel.innerHTML = `
    <div class="detail-header">
      <div>
        <h2>${proj.title}</h2>
        <div class="client-name">Client: <strong>${proj.client}</strong></div>
        <div class="tag-row">
          ${proj.skills.map((s) => `<span class="tag">${s}</span>`).join("")}
        </div>
      </div>
      <div class="detail-price">${proj.budgetText}</div>
    </div>

    <h3 class="detail-section-title">Project overview</h3>
    <p class="detail-text">${proj.overview}</p>

    <h3 class="detail-section-title">Requirements</h3>
    <ul class="req-list">
      ${proj.requirements.map((r) => `<li>${r}</li>`).join("")}
    </ul>

    <button class="primary-btn" onclick="alert('Proposal submitted for ${proj.title}!')">Submit proposal</button>
  `;
}

function filterProjects() {
  const q = document.getElementById("project-search").value.toLowerCase();
  const service = document.getElementById("service-filter").value;
  const skill = document.getElementById("skill-filter").value;
  const minBudget = document.getElementById("budget-filter").value;

  const filtered = projectsData.filter((p) => {
    const matchesText =
      p.title.toLowerCase().includes(q) ||
      p.client.toLowerCase().includes(q) ||
      p.shortDesc.toLowerCase().includes(q);
    const matchesService = service === "all" || p.skills.includes(service);
    const matchesSkill = skill === "all" || p.skills.includes(skill);
    const matchesBudget = minBudget === "all" || p.budget >= Number(minBudget);
    return matchesText && matchesService && matchesSkill && matchesBudget;
  });

  renderProjects(filtered);
}

// --- NAVIGATION BETWEEN THE 3 DASHBOARD VIEWS ---
function switchView(viewName, btnEl) {
  document.querySelectorAll(".nav-btn").forEach((b) => b.classList.remove("active"));
  if (btnEl) btnEl.classList.add("active");

  document.getElementById("view-browse").classList.add("hidden");
  document.getElementById("view-projects").classList.add("hidden");
  document.getElementById("view-reports").classList.add("hidden");

  const breadcrumb = document.getElementById("breadcrumb");
  const topbarRole = document.getElementById("topbar-role");

  if (viewName === "browse") {
    document.getElementById("view-browse").classList.remove("hidden");
    breadcrumb.innerHTML = `<span class="crumb-link">Home</span><span class="crumb-sep">&rsaquo;</span><span class="crumb-current">Browse projects</span>`;
    topbarRole.innerHTML = `Role: <strong>Freelancer</strong>`;
  } else if (viewName === "projects") {
    document.getElementById("view-projects").classList.remove("hidden");
    breadcrumb.innerHTML = `<span class="crumb-link">My projects</span><span class="crumb-sep">&rsaquo;</span><span class="crumb-current">Customer support chatbot</span>`;
    topbarRole.innerHTML = `Role: <strong>Client</strong>`;
  } else if (viewName === "reports") {
    document.getElementById("view-reports").classList.remove("hidden");
    breadcrumb.innerHTML = `<span class="crumb-link">Home</span><span class="crumb-sep">&rsaquo;</span><span class="crumb-current">Reports</span>`;
    topbarRole.innerHTML = `Role: <strong>Manager</strong>`;
  }
}

// --- PROPOSALS INTERACTION (SCREENSHOT 2) ---
const proposals = [
  {
    name: "Nimal Silva",
    bid: "LKR 75,000",
    days: "14 days",
    text: "I will build a customer support chatbot using Python and NLP to handle common customer queries, provide order and product information, and escalate complex issues to your support team when needed."
  },
  {
    name: "Kavya Perera",
    bid: "LKR 72,000",
    days: "18 days",
    text: "I can develop an intent-based customer support chatbot with FastAPI, Python NLP models, and a clean web chat widget ready to embed into your online store."
  }
];

let selectedProposalIndex = 0;

function selectProposal(index, rowEl) {
  selectedProposalIndex = index;
  document.querySelectorAll(".selectable-row").forEach((r) => {
    r.classList.remove("selected");
    r.querySelector(".radio-dot").classList.remove("active");
  });
  rowEl.classList.add("selected");
  rowEl.querySelector(".radio-dot").classList.add("active");

  const p = proposals[index];
  document.getElementById("prop-name").textContent = p.name;
  document.getElementById("prop-bid").textContent = p.bid;
  document.getElementById("prop-days").textContent = p.days;
  document.getElementById("prop-text").textContent = p.text;
}

function acceptCurrentProposal() {
  const badge = document.getElementById(`prop-status-${selectedProposalIndex}`);
  badge.textContent = "Accepted";
  badge.style.backgroundColor = "#dcfce7";
  badge.style.color = "#08875d";
}