(() => {
  const STORAGE_KEY = "krishi_sathi_admin_token";
  const PAGE_SIZE = 10;

  const state = {
    token: sessionStorage.getItem(STORAGE_KEY) || null,
    user: null,
    tab: "overview",
    search: "",
    filter: "",
    page: 1,
    data: {
      dashboard: {},
      users: [],
      equipment: [],
      bookings: [],
      payments: [],
      reviews: [],
      complaints: [],
      verifications: [],
      auditLogs: []
    }
  };

  const $ = (id) => document.getElementById(id);

  function showToast(msg) {
    const el = $("toast");
    el.textContent = msg;
    el.classList.remove("hidden");
    clearTimeout(showToast._timer);
    showToast._timer = setTimeout(() => el.classList.add("hidden"), 3200);
  }

  function esc(val) {
    return String(val ?? "")
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
      .replaceAll("'", "&#39;");
  }

  function badge(status) {
    const s = String(status || "").toLowerCase();
    let cls = "blue";
    if (["approved", "active", "completed", "confirmed", "paid", "resolved"].includes(s)) cls = "green";
    else if (["pending", "open", "in_review", "submitted", "awaiting_payment"].includes(s)) cls = "orange";
    else if (["rejected", "suspended", "cancelled", "failed"].includes(s)) cls = "red";
    return `<span class="pill ${cls}">${esc(status || "unknown")}</span>`;
  }

  function formatDate(iso) {
    if (!iso) return "—";
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return String(iso);
    return d.toISOString().slice(0, 10);
  }

  async function api(path, options = {}) {
    const headers = {
      "Content-Type": "application/json",
      ...(state.token ? { Authorization: `Bearer ${state.token}` } : {}),
      ...(options.headers || {})
    };
    const res = await fetch(path, { ...options, headers });
    const body = await res.json().catch(() => ({}));

    if (res.status === 401 && path !== "/api/auth/login") {
      logout();
      throw new Error("Session expired. Please sign in again.");
    }
    if (!res.ok) {
      throw new Error(body.message || `Request failed (${res.status})`);
    }
    return body;
  }

  function promptModal(title, desc, placeholder = "Enter reason or notes...") {
    return new Promise((resolve) => {
      $("modal-title").textContent = title;
      $("modal-desc").textContent = desc;
      $("modal-input").value = "";
      $("modal-input").placeholder = placeholder;
      $("modal-backdrop").classList.remove("hidden");
      $("modal-input").focus();

      const onKeyDown = (e) => {
        if (e.key === "Escape") cleanup(null);
      };
      const onBackdropClick = (e) => {
        if (e.target === $("modal-backdrop")) cleanup(null);
      };

      const cleanup = (val) => {
        $("modal-backdrop").classList.add("hidden");
        $("modal-confirm").onclick = null;
        $("modal-cancel").onclick = null;
        $("modal-backdrop").removeEventListener("click", onBackdropClick);
        document.removeEventListener("keydown", onKeyDown);
        resolve(val);
      };

      $("modal-confirm").onclick = () => cleanup($("modal-input").value.trim());
      $("modal-cancel").onclick = () => cleanup(null);
      $("modal-backdrop").addEventListener("click", onBackdropClick);
      document.addEventListener("keydown", onKeyDown);
    });
  }

  function logout() {
    state.token = null;
    state.user = null;
    sessionStorage.removeItem(STORAGE_KEY);
    $("app-view").classList.add("hidden");
    $("login-view").classList.remove("hidden");
  }

  async function loadAllData() {
    $("content-area").innerHTML = `<div class="loading">Loading Krishi Sathi data...</div>`;
    try {
      const [dashboard, users, equipment, bookings, payments, reviews, reports, auditLogs] =
        await Promise.all([
          api("/api/admin/dashboard"),
          api("/api/admin/users"),
          api("/api/admin/equipment"),
          api("/api/admin/bookings"),
          api("/api/admin/payments"),
          api("/api/admin/reviews"),
          api("/api/admin/reports"),
          api("/api/admin/audit-logs?limit=100")
        ]);

      state.data = {
        dashboard: dashboard || {},
        users: Array.isArray(users) ? users : [],
        equipment: Array.isArray(equipment) ? equipment : [],
        bookings: Array.isArray(bookings) ? bookings : [],
        payments: Array.isArray(payments) ? payments : [],
        reviews: Array.isArray(reviews) ? reviews : [],
        complaints: Array.isArray(reports?.complaints) ? reports.complaints : [],
        verifications: Array.isArray(reports?.verifications) ? reports.verifications : [],
        auditLogs: Array.isArray(auditLogs) ? auditLogs : []
      };
      render();
    } catch (err) {
      $("content-area").innerHTML = `<div class="alert error">${esc(err.message)}</div>`;
    }
  }

  function paginate(rows) {
    const total = rows.length;
    const totalPages = Math.max(1, Math.ceil(total / PAGE_SIZE));
    if (state.page > totalPages) state.page = totalPages;
    const start = (state.page - 1) * PAGE_SIZE;
    return {
      slice: rows.slice(start, start + PAGE_SIZE),
      total,
      totalPages
    };
  }

  function renderPagination(total, totalPages) {
    if (total <= PAGE_SIZE) return "";
    return `
      <div class="pagination">
        <span>${total} records • Page ${state.page} of ${totalPages}</span>
        <button class="btn outline sm" data-page="${state.page - 1}" ${state.page <= 1 ? "disabled" : ""}>Prev</button>
        <button class="btn outline sm" data-page="${state.page + 1}" ${state.page >= totalPages ? "disabled" : ""}>Next</button>
      </div>
    `;
  }

  function renderToolbar(placeholder, options = []) {
    return `
      <div class="toolbar">
        <input id="search-input" type="search" value="${esc(state.search)}" placeholder="${esc(placeholder)}" />
        ${
          options.length
            ? `<select id="filter-select">
                <option value="">All Statuses / Roles</option>
                ${options
                  .map(
                    (o) => `<option value="${esc(o)}" ${state.filter === o ? "selected" : ""}>${esc(o.toUpperCase())}</option>`
                  )
                  .join("")}
              </select>`
            : ""
        }
      </div>
    `;
  }

  function render() {
    const titleMap = {
      overview: "Dashboard Overview",
      users: "User Management",
      equipment: "Equipment Approval",
      verifications: "Owner Verifications",
      bookings: "Bookings",
      payments: "Direct Payments (0% Commission)",
      complaints: "Complaints & Disputes",
      reviews: "Review Moderation",
      audit: "Audit Logs"
    };
    $("page-title").textContent = titleMap[state.tab] || "Admin";
    document.querySelectorAll(".nav-item").forEach((b) => {
      b.classList.toggle("active", b.dataset.tab === state.tab);
    });

    const area = $("content-area");
    const q = state.search.trim().toLowerCase();
    const f = state.filter.trim().toLowerCase();

    const userMap = new Map(state.data.users.map((u) => [u.id, u]));
    const eqMap = new Map(state.data.equipment.map((e) => [e.id, e]));
    const userLabel = (id) => userMap.get(id)?.name || (id ? `${String(id).slice(0, 8)}...` : "—");
    const eqLabel = (id) => eqMap.get(id)?.name || (id ? `${String(id).slice(0, 8)}...` : "—");

    if (state.tab === "overview") {
      const d = state.data.dashboard;
      area.innerHTML = `
        <div class="stats-grid">
          <div class="stat-card"><div class="stat-label">Farmers</div><div class="stat-value">${esc(d.totalFarmers ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Equipment Owners</div><div class="stat-value">${esc(d.totalOwners ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Pending Listings</div><div class="stat-value">${esc(d.pendingEquipment ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Approved Listings</div><div class="stat-value">${esc(d.approvedEquipment ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Total Bookings</div><div class="stat-value">${esc(d.totalBookings ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Open Complaints</div><div class="stat-value">${esc(d.openComplaints ?? 0)}</div></div>
          <div class="stat-card"><div class="stat-label">Verified Direct Owner Payments</div><div class="stat-value">Rs. ${esc(d.totalVerifiedRevenue ?? 0)}</div></div>
        </div>
        <div class="panel">
          <strong>Payment Model Note:</strong> Krishi Sathi (कृषि साथी) charges <strong>0% commission</strong>. Equipment owners configure their own payment details and confirm receipt directly from farmers.
        </div>
      `;
      return;
    }

    if (state.tab === "users") {
      const rows = state.data.users.filter((u) => {
        const matchQ = !q || `${u.name} ${u.email} ${u.phone || ""}`.toLowerCase().includes(q);
        const matchF = !f || u.role === f || u.status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search name, email or phone...", ["farmer", "owner", "admin", "active", "suspended"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Name</th><th>Email</th><th>Phone</th><th>Role</th><th>Status</th><th>Verified</th><th>Actions</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (u) => `
                        <tr>
                          <td>${esc(u.name)}</td>
                          <td>${esc(u.email)}</td>
                          <td>${esc(u.phone || "—")}</td>
                          <td>${badge(u.role)}</td>
                          <td>${badge(u.status)}</td>
                          <td>${u.is_verified ? badge("verified") : "No"}</td>
                          <td class="actions-cell">
                            ${
                              u.role === "admin"
                                ? "Protected"
                                : `
                                  ${!u.is_verified ? `<button class="btn primary sm" data-action="verify-user" data-id="${esc(u.id)}">Verify</button>` : ""}
                                  <button class="btn ${u.status === "active" ? "danger" : "primary"} sm" data-action="toggle-user" data-id="${esc(u.id)}" data-next="${u.status === "active" ? "suspended" : "active"}">
                                    ${u.status === "active" ? "Suspend" : "Activate"}
                                  </button>
                                `
                            }
                          </td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="7" class="empty">No matching users.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "equipment") {
      const rows = state.data.equipment.filter((e) => {
        const matchQ = !q || `${e.name} ${e.type} ${e.location || ""} ${e.district || ""}`.toLowerCase().includes(q);
        const matchF = !f || e.listing_status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search name, type, location...", ["pending", "approved", "rejected"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Name</th><th>Type</th><th>Location</th><th>Rates (NPR)</th><th>Listing</th><th>Actions</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (e) => `
                        <tr>
                          <td>${esc(e.name)}</td>
                          <td>${esc(e.type)}</td>
                          <td>${esc(e.location || e.district || "—")}</td>
                          <td>Hr: ${esc(e.price_per_hour)}<br/>Day: ${esc(e.price_per_day)}</td>
                          <td>${badge(e.listing_status)}</td>
                          <td class="actions-cell">
                            ${e.listing_status !== "approved" ? `<button class="btn primary sm" data-action="approve-eq" data-id="${esc(e.id)}">Approve</button>` : ""}
                            ${e.listing_status !== "rejected" ? `<button class="btn danger sm" data-action="reject-eq" data-id="${esc(e.id)}">Reject</button>` : ""}
                          </td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="6" class="empty">No matching equipment.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "verifications") {
      const rows = state.data.verifications.filter((v) => {
        const ownerName = userLabel(v.user_id);
        const matchQ = !q || `${ownerName} ${v.document_type} ${v.document_path}`.toLowerCase().includes(q);
        const matchF = !f || v.status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search owner or document type...", ["pending", "approved", "rejected"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>User</th><th>Document Type</th><th>Storage Path</th><th>Status</th><th>Submitted</th><th>Actions</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (v) => `
                        <tr>
                          <td>${esc(userLabel(v.user_id))}</td>
                          <td>${esc(v.document_type)}</td>
                          <td><code>${esc(v.document_path)}</code></td>
                          <td>${badge(v.status)}</td>
                          <td>${formatDate(v.created_at)}</td>
                          <td class="actions-cell">
                            <button class="btn outline sm" data-action="view-ver" data-id="${esc(v.id)}">View</button>
                            ${
                              v.status === "pending"
                                ? `<button class="btn primary sm" data-action="approve-ver" data-id="${esc(v.id)}">Approve</button>
                                   <button class="btn danger sm" data-action="reject-ver" data-id="${esc(v.id)}">Reject</button>`
                                : esc(v.reviewer_notes || "Reviewed")
                            }
                          </td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="6" class="empty">No verification records.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "bookings") {
      const rows = state.data.bookings.filter((b) => {
        const matchQ = !q || `${b.id} ${eqLabel(b.equipment_id)} ${userLabel(b.farmer_id)} ${b.rental_type} ${b.status}`.toLowerCase().includes(q);
        const matchF = !f || b.status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search booking ID, equipment, farmer...", ["pending", "confirmed", "completed", "cancelled"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Booking</th><th>Equipment</th><th>Farmer</th><th>Dates</th><th>Total (NPR)</th><th>Status</th><th>Payment</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (b) => `
                        <tr>
                          <td><code>${esc(String(b.id).slice(0, 8))}...</code></td>
                          <td>${esc(eqLabel(b.equipment_id))}</td>
                          <td>${esc(userLabel(b.farmer_id))}</td>
                          <td>${formatDate(b.start_at)} → ${formatDate(b.end_at)} (${esc(b.rental_type)})</td>
                          <td>Rs. ${esc(b.total_price)}</td>
                          <td>${badge(b.status)}</td>
                          <td>${badge(b.payment_status)}</td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="7" class="empty">No bookings found.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "payments") {
      const rows = state.data.payments.filter((p) => {
        const matchQ = !q || `${userLabel(p.user_id)} ${userLabel(p.owner_id)} ${p.provider} ${p.farmer_reference || ""} ${p.status}`.toLowerCase().includes(q);
        const matchF = !f || p.status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search payer, owner, method or reference...", ["awaiting_payment", "submitted", "completed", "rejected"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Farmer</th><th>Owner</th><th>Method</th><th>Amount</th><th>Fee</th><th>Reference</th><th>Status</th><th>Date</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (p) => `
                        <tr>
                          <td>${esc(userLabel(p.user_id))}</td>
                          <td>${esc(userLabel(p.owner_id))}</td>
                          <td>${esc(String(p.provider || "").toUpperCase())}</td>
                          <td>Rs. ${esc(p.amount)}</td>
                          <td>Rs. ${esc(p.commission_amount ?? 0)}</td>
                          <td>${esc(p.farmer_reference || "—")}</td>
                          <td>${badge(p.status)}</td>
                          <td>${formatDate(p.created_at)}</td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="8" class="empty">No payment records.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "complaints") {
      const rows = state.data.complaints.filter((c) => {
        const matchQ = !q || `${c.subject} ${c.description}`.toLowerCase().includes(q);
        const matchF = !f || c.status === f;
        return matchQ && matchF;
      });
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search complaints...", ["open", "in_review", "resolved", "dismissed"])}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Subject</th><th>Description</th><th>Status</th><th>Date</th><th>Actions</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (c) => `
                        <tr>
                          <td>${esc(c.subject)}</td>
                          <td>${esc(c.description)}</td>
                          <td>${badge(c.status)}</td>
                          <td>${formatDate(c.created_at)}</td>
                          <td class="actions-cell">
                            ${
                              ["open", "in_review"].includes(c.status)
                                ? `<button class="btn primary sm" data-action="resolve-complaint" data-id="${esc(c.id)}">Resolve</button>
                                   <button class="btn outline sm" data-action="dismiss-complaint" data-id="${esc(c.id)}">Dismiss</button>`
                                : esc(c.resolution_notes || "Closed")
                            }
                          </td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="5" class="empty">No complaints found.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "reviews") {
      const rows = state.data.reviews.filter((r) => !q || `${r.comment || ""} ${eqLabel(r.equipment_id)} ${userLabel(r.farmer_id)}`.toLowerCase().includes(q));
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search comment, equipment, or farmer...")}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Equipment</th><th>Farmer</th><th>Rating</th><th>Comment</th><th>Date</th><th>Action</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (r) => `
                        <tr>
                          <td>${esc(eqLabel(r.equipment_id))}</td>
                          <td>${esc(userLabel(r.farmer_id))}</td>
                          <td><strong>${esc(r.rating)} / 5</strong></td>
                          <td>${esc(r.comment || "No comment")}</td>
                          <td>${formatDate(r.created_at)}</td>
                          <td><button class="btn danger sm" data-action="delete-review" data-id="${esc(r.id)}">Delete</button></td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="6" class="empty">No reviews found.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    } else if (state.tab === "audit") {
      const rows = state.data.auditLogs.filter((l) => !q || `${l.action} ${l.entity_type}`.toLowerCase().includes(q));
      const { slice, total, totalPages } = paginate(rows);
      area.innerHTML = `
        <div class="panel">
          ${renderToolbar("Search action or entity...")}
          <div class="table-wrap">
            <table>
              <thead><tr><th>Action</th><th>Entity</th><th>Metadata</th><th>Date</th></tr></thead>
              <tbody>
                ${
                  slice.length
                    ? slice
                        .map(
                          (l) => `
                        <tr>
                          <td><code>${esc(l.action)}</code></td>
                          <td>${esc(l.entity_type)}</td>
                          <td><code>${esc(JSON.stringify(l.metadata || {}))}</code></td>
                          <td>${formatDate(l.created_at)}</td>
                        </tr>`
                        )
                        .join("")
                    : `<tr><td colspan="4" class="empty">No audit logs recorded yet.</td></tr>`
                }
              </tbody>
            </table>
          </div>
          ${renderPagination(total, totalPages)}
        </div>
      `;
    }

    bindDynamicEvents();
  }

  function bindDynamicEvents() {
    const searchEl = $("search-input");
    if (searchEl) {
      searchEl.oninput = (e) => {
        state.search = e.target.value;
        state.page = 1;
        render();
        const next = $("search-input");
        if (next) {
          next.focus();
          next.setSelectionRange(next.value.length, next.value.length);
        }
      };
    }

    const filterEl = $("filter-select");
    if (filterEl) {
      filterEl.onchange = (e) => {
        state.filter = e.target.value;
        state.page = 1;
        render();
      };
    }

    document.querySelectorAll("[data-page]").forEach((btn) => {
      btn.onclick = () => {
        state.page = Number(btn.dataset.page);
        render();
      };
    });

    document.querySelectorAll("[data-action]").forEach((btn) => {
      btn.onclick = async () => {
        const action = btn.dataset.action;
        const id = btn.dataset.id;
        try {
          if (action === "verify-user") {
            await api(`/api/admin/users/${id}/status`, { method: "PUT", body: JSON.stringify({ is_verified: true }) });
            showToast("User verified");
          } else if (action === "toggle-user") {
            const nextStatus = btn.dataset.next;
            await api(`/api/admin/users/${id}/status`, { method: "PUT", body: JSON.stringify({ status: nextStatus }) });
            showToast(`User status updated to ${nextStatus}`);
          } else if (action === "approve-eq") {
            await api(`/api/admin/equipment/${id}/approve`, { method: "PUT" });
            showToast("Equipment approved");
          } else if (action === "reject-eq") {
            const reason = await promptModal("Reject Equipment", "Enter reason for rejecting this listing.");
            if (!reason) return;
            await api(`/api/admin/equipment/${id}/reject`, { method: "PUT", body: JSON.stringify({ reason }) });
            showToast("Equipment rejected");
          } else if (action === "view-ver") {
            const doc = await api(`/api/admin/verifications/${id}/document-url`);
            if (doc?.url) {
              window.open(doc.url, "_blank", "noopener,noreferrer");
            } else {
              showToast("Document URL unavailable");
            }
            return;
          } else if (action === "approve-ver") {
            await api(`/api/admin/verifications/${id}`, { method: "PUT", body: JSON.stringify({ status: "approved" }) });
            showToast("Verification approved");
          } else if (action === "reject-ver") {
            const notes = await promptModal("Reject Verification", "Enter reason for rejection.");
            if (notes === null) return;
            await api(`/api/admin/verifications/${id}`, { method: "PUT", body: JSON.stringify({ status: "rejected", reviewer_notes: notes }) });
            showToast("Verification rejected");
          } else if (action === "resolve-complaint" || action === "dismiss-complaint") {
            const status = action === "resolve-complaint" ? "resolved" : "dismissed";
            const notes = await promptModal(`${status === "resolved" ? "Resolve" : "Dismiss"} Complaint`, "Add resolution notes.");
            if (notes === null) return;
            await api(`/api/admin/reports/${id}/status`, { method: "PUT", body: JSON.stringify({ status, resolution_notes: notes }) });
            showToast(`Complaint ${status}`);
          } else if (action === "delete-review") {
            if (!window.confirm("Delete this review permanently?")) return;
            await api(`/api/admin/reviews/${id}`, { method: "DELETE" });
            showToast("Review deleted");
          }
          await loadAllData();
        } catch (err) {
          showToast(`Error: ${err.message}`);
        }
      };
    });
  }

  function enterApp() {
    $("login-view").classList.add("hidden");
    $("app-view").classList.remove("hidden");
    $("admin-profile").textContent = state.user ? `${state.user.name} (${state.user.email})` : "Admin";
    loadAllData();
  }

  $("login-form").addEventListener("submit", async (e) => {
    e.preventDefault();
    const errEl = $("login-error");
    errEl.classList.add("hidden");
    $("login-btn").disabled = true;

    try {
      const res = await api("/api/auth/login", {
        method: "POST",
        body: JSON.stringify({
          email: $("email").value.trim(),
          password: $("password").value
        })
      });

      if (res.user?.role !== "admin") {
        throw new Error("Access denied. This portal is restricted to administrators.");
      }

      state.token = res.token;
      state.user = res.user;
      sessionStorage.setItem(STORAGE_KEY, res.token);
      enterApp();
    } catch (err) {
      errEl.textContent = err.message;
      errEl.classList.remove("hidden");
    } finally {
      $("login-btn").disabled = false;
    }
  });

  $("logout-btn").addEventListener("click", logout);
  $("refresh-btn").addEventListener("click", loadAllData);
  $("open-sidebar").addEventListener("click", () => $("sidebar").classList.add("open"));
  $("close-sidebar").addEventListener("click", () => $("sidebar").classList.remove("open"));

  document.querySelectorAll(".nav-item").forEach((btn) => {
    btn.addEventListener("click", () => {
      state.tab = btn.dataset.tab;
      state.search = "";
      state.filter = "";
      state.page = 1;
      $("sidebar").classList.remove("open");
      render();
    });
  });

  // Restore active admin session if present
  if (state.token) {
    api("/api/auth/me")
      .then((res) => {
        if (res.user?.role !== "admin") {
          logout();
          return;
        }
        state.user = res.user;
        enterApp();
      })
      .catch(() => logout());
  }
})();
