(() => {
  // 1. Appearance toggle (System -> Light -> Dark)
  const root = document.documentElement;
  const themeBtn = document.getElementById("theme-toggle");
  const themeIcon = document.getElementById("theme-icon");
  const modes = ["system", "light", "dark"];
  let mode = localStorage.getItem("odt.theme") || "system";
  if (!modes.includes(mode)) mode = "system";

  function applyTheme(next) {
    mode = next;
    if (next === "system") {
      root.removeAttribute("data-theme");
      localStorage.removeItem("odt.theme");
      if (themeBtn) themeBtn.title = "Appearance: System";
      if (themeIcon) {
        themeIcon.innerHTML =
          '<circle cx="8" cy="8" r="6"/><path d="M8 2a6 6 0 010 12V2z" fill="currentColor" stroke="none"/>';
      }
    } else if (next === "light") {
      root.setAttribute("data-theme", "light");
      localStorage.setItem("odt.theme", "light");
      if (themeBtn) themeBtn.title = "Appearance: Light";
      if (themeIcon) {
        themeIcon.innerHTML =
          '<circle cx="8" cy="8" r="3.2"/><path d="M8 1.5v1.6M8 12.9v1.6M1.5 8h1.6M12.9 8h1.6M3.4 3.4l1.1 1.1M11.5 11.5l1.1 1.1M12.6 3.4l-1.1 1.1M4.5 11.5l-1.1 1.1"/>';
      }
    } else {
      root.setAttribute("data-theme", "dark");
      localStorage.setItem("odt.theme", "dark");
      if (themeBtn) themeBtn.title = "Appearance: Dark";
      if (themeIcon) {
        themeIcon.innerHTML =
          '<path d="M13.2 10.3A5.8 5.8 0 015.7 2.8a6 6 0 107.5 7.5z"/>';
      }
    }
  }
  applyTheme(mode);

  if (themeBtn) {
    themeBtn.addEventListener("click", () => {
      const next = modes[(modes.indexOf(mode) + 1) % modes.length];
      applyTheme(next);
    });
  }

  // 2. Hero video play/pause
  const heroVideo = document.getElementById("hero-video");
  const videoToggle = document.getElementById("video-toggle");
  const videoToggleLabel = document.getElementById("video-toggle-label");

  if (heroVideo && videoToggle && videoToggleLabel) {
    videoToggle.addEventListener("click", () => {
      if (heroVideo.paused) {
        heroVideo.play().catch(() => {});
        videoToggleLabel.textContent = "Pause";
        videoToggle.setAttribute("aria-label", "Pause video");
      } else {
        heroVideo.pause();
        videoToggleLabel.textContent = "Play";
        videoToggle.setAttribute("aria-label", "Play video");
      }
    });
  }

  // 3. Copy buttons
  async function copyText(text, labelEl) {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      const ta = document.createElement("textarea");
      ta.value = text;
      ta.style.position = "fixed";
      ta.style.opacity = "0";
      document.body.appendChild(ta);
      ta.select();
      document.execCommand("copy");
      document.body.removeChild(ta);
    }
    const prev = labelEl.textContent;
    labelEl.textContent = "Copied";
    clearTimeout(labelEl._t);
    labelEl._t = setTimeout(() => {
      labelEl.textContent = prev;
    }, 1500);
  }

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const label = btn.querySelector(".copy-label") || btn;
      copyText(btn.dataset.copy, label);
    });
  });

  // 4. Install tabs
  const tabBtns = document.querySelectorAll(".tab-btn");
  const installPanes = document.querySelectorAll(".install-pane");
  tabBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.install;
      tabBtns.forEach((b) => {
        const active = b === btn;
        b.classList.toggle("active", active);
        b.setAttribute("aria-selected", String(active));
      });
      installPanes.forEach((p) => p.classList.toggle("active", p.dataset.installPane === target));
    });
  });

  // 5. Scroll reveal
  const revealEls = document.querySelectorAll("[data-reveal]");
  if (revealEls.length > 0 && "IntersectionObserver" in window) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.12 }
    );
    revealEls.forEach((el) => io.observe(el));
  } else {
    revealEls.forEach((el) => el.classList.add("is-visible"));
  }

  // 6. Interactive mini Connection String playground (two-way raw <-> encoded)
  const rawEl = document.getElementById("pg-raw");
  const hostEl = document.getElementById("pg-host");
  const portEl = document.getElementById("pg-port");
  const dbEl = document.getElementById("pg-db");
  const passEl = document.getElementById("pg-pass");
  const outEl = document.getElementById("pg-output");
  const diagDot = document.getElementById("pg-dot");
  const diagText = document.getElementById("pg-diag-text");
  const outBadge = document.getElementById("pg-out-badge");
  const pgCopy = document.getElementById("pg-copy");

  if (!rawEl || !hostEl || !portEl || !dbEl || !passEl || !outEl) return;

  const presets = {
    pg: "postgresql://app_user:p@ss#99@db.internal:5432/app_db?sslmode=require",
    mongo: "mongodb+srv://app_svc:m@ngo/key?v=1@cluster0.xyz99.mongodb.net/orders?retryWrites=true",
    redis: "rediss://default:s3cr@t%tok@redis-prod.cache.internal:6379/0",
  };

  let state = {
    scheme: "postgresql",
    user: "app_user",
    pass: "p@ss#99",
    host: "db.internal",
    port: "5432",
    db: "app_db",
    query: "sslmode=require",
  };

  function encodeRFC3986(str) {
    return encodeURIComponent(str).replace(/[!'()*]/g, (c) => "%" + c.charCodeAt(0).toString(16).toUpperCase());
  }

  function safeDecode(str) {
    try {
      return decodeURIComponent(str);
    } catch {
      return str;
    }
  }

  function parseConnStr(input) {
    const trimmed = input.trim();
    const sep = trimmed.indexOf("://");
    const scheme = sep > 0 ? trimmed.slice(0, sep).toLowerCase() : "postgresql";
    let rest = sep > 0 ? trimmed.slice(sep + 3) : trimmed;

    let qIdx = -1;
    for (let i = 0; i < rest.length; i++) {
      if (rest[i] === "?") {
        const after = rest.slice(i + 1);
        if (!/@[^/?#]+(\/|:\d+)/.test(after)) {
          qIdx = i;
          break;
        }
      }
    }
    const query = qIdx >= 0 ? rest.slice(qIdx + 1) : "";
    const beforeQ = qIdx >= 0 ? rest.slice(0, qIdx) : rest;

    const atIdx = beforeQ.lastIndexOf("@");
    let user = "";
    let pass = "";
    let hostPath = beforeQ;
    if (atIdx >= 0) {
      const ui = beforeQ.slice(0, atIdx);
      hostPath = beforeQ.slice(atIdx + 1);
      const cIdx = ui.indexOf(":");
      if (cIdx >= 0) {
        user = safeDecode(ui.slice(0, cIdx));
        pass = safeDecode(ui.slice(cIdx + 1));
      } else {
        user = safeDecode(ui);
      }
    }

    const slashIdx = hostPath.indexOf("/");
    const hostPort = slashIdx >= 0 ? hostPath.slice(0, slashIdx) : hostPath;
    const db = slashIdx >= 0 ? safeDecode(hostPath.slice(slashIdx + 1)) : "";

    const colonIdx = hostPort.lastIndexOf(":");
    let host = hostPort;
    let port = "";
    if (colonIdx >= 0 && /^\d+$/.test(hostPort.slice(colonIdx + 1))) {
      host = hostPort.slice(0, colonIdx);
      port = hostPort.slice(colonIdx + 1);
    }
    return { scheme, user, pass, host, port, db, query };
  }

  function buildURI(s, encodePass) {
    let out = `${s.scheme}://`;
    if (s.user || s.pass) {
      out += encodePass ? encodeRFC3986(s.user) : s.user;
      if (s.pass) out += ":" + (encodePass ? encodeRFC3986(s.pass) : s.pass);
      out += "@";
    }
    out += s.host;
    if (s.port && s.scheme !== "mongodb+srv") out += `:${s.port}`;
    if (s.db) out += `/${s.db}`;
    if (s.query) out += `?${s.query}`;
    return out;
  }

  function findIssues(pass) {
    const issues = [];
    if (pass.includes("@")) issues.push('Unencoded "@" in password → %40');
    if (pass.includes("#")) issues.push('Unencoded "#" in password → %23');
    if (pass.includes("?")) issues.push('Unencoded "?" in password → %3F');
    if (pass.includes("/")) issues.push('Unencoded "/" in password → %2F');
    if (/%([^0-9A-Fa-f]{2}|.?$)/.test(pass)) issues.push('Invalid "%" escape → %25');
    if (/\s/.test(pass)) issues.push("Space in password → %20");
    return issues;
  }

  function renderPlayground(fromFields) {
    const rawStr = buildURI(state, false);
    const encStr = buildURI(state, true);
    if (fromFields) {
      rawEl.value = rawStr;
    } else {
      hostEl.value = state.host;
      portEl.value = state.port;
      dbEl.value = state.db;
      passEl.value = state.pass;
    }
    const defaultPorts = { postgresql: "5432", postgres: "5432", "mongodb+srv": "27017", mongodb: "27017", rediss: "6379", redis: "6379", mysql: "3306" };
    portEl.placeholder = defaultPorts[state.scheme] || "5432";

    const issues = findIssues(state.pass);
    outEl.textContent = encStr;
    if (issues.length > 0) {
      diagDot.className = "diag-dot err";
      diagText.textContent = `${issues.length} issue${issues.length === 1 ? "" : "s"}: ${issues.slice(0, 2).join(" · ")}`;
      outBadge.textContent = "Auto-fixed";
    } else {
      diagDot.className = "diag-dot ok";
      diagText.textContent = "Valid RFC 3986 connection URI";
      outBadge.textContent = "Valid";
    }
  }

  rawEl.addEventListener("input", () => {
    state = parseConnStr(rawEl.value);
    renderPlayground(false);
  });

  [hostEl, portEl, dbEl, passEl].forEach((input) => {
    input.addEventListener("input", () => {
      state.host = hostEl.value.trim();
      state.port = portEl.value.trim();
      state.db = dbEl.value.trim();
      state.pass = passEl.value;
      renderPlayground(true);
    });
  });

  document.querySelectorAll("[data-preset]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const val = presets[btn.dataset.preset];
      if (!val) return;
      rawEl.value = val;
      state = parseConnStr(val);
      renderPlayground(false);
    });
  });

  if (pgCopy) pgCopy.addEventListener("click", () => copyText(outEl.textContent, pgCopy));
  renderPlayground(false);
})();
