const test = require("node:test");
const assert = require("node:assert/strict");
const path = require("node:path");

const {
    isUuid,
    normalizeEquipmentRentalType,
    validateRentalPricing,
    escapePostgrestSearch
} = require("../utils/validation");
const {
    validateEquipmentPayload
} = require("../controllers/equipmentController");
const {
    parseBookingInterval,
    mapRpcBookingError
} = require("../controllers/bookingController");
const {
    validateOwnerPaymentInput,
    buildAgriShareQrPayload
} = require("../controllers/paymentController");
const {
    detectAllowedImageType,
    detectAllowedDocumentType
} = require("../utils/fileSignature");
const authorize = require("../middleware/authorize");
const { createRateLimiter } = require("../middleware/rateLimit");

// -----------------------------------------------------------------------------
// 1. VALIDATION & RENTAL LOGIC UNIT TESTS
// -----------------------------------------------------------------------------

test("normalizeEquipmentRentalType handles Flutter and API labels", () => {
    assert.equal(normalizeEquipmentRentalType("Hourly Only"), "hourly");
    assert.equal(normalizeEquipmentRentalType("Per Day Only"), "daily");
    assert.equal(normalizeEquipmentRentalType("Both"), "both");
    assert.equal(normalizeEquipmentRentalType("hourly"), "hourly");
    assert.equal(normalizeEquipmentRentalType("daily"), "daily");
    assert.equal(normalizeEquipmentRentalType("both"), "both");
    assert.equal(normalizeEquipmentRentalType(""), "both");
    assert.equal(normalizeEquipmentRentalType("weekly"), null);
});

test("validateRentalPricing supports hourly-only, daily-only, and both", () => {
    const hourlyOnly = validateRentalPricing("hourly", 500, 0);
    assert.deepEqual(hourlyOnly, { pricePerHour: 500, pricePerDay: 0 });

    const dailyOnly = validateRentalPricing("daily", 0, 2500);
    assert.deepEqual(dailyOnly, { pricePerHour: 0, pricePerDay: 2500 });

    const both = validateRentalPricing("both", 400, 2500);
    assert.deepEqual(both, { pricePerHour: 400, pricePerDay: 2500 });

    const missingDaily = validateRentalPricing("daily", 500, 0);
    assert.match(missingDaily.error, /Price per day/);

    const missingHourly = validateRentalPricing("hourly", 0, 2000);
    assert.match(missingHourly.error, /Price per hour/);
});

test("validateEquipmentPayload validates years and coordinates", () => {
    const badYears = validateEquipmentPayload({
        name: "Mahindra Tractor",
        type: "Tractor",
        rental_type: "Per Day Only",
        price_per_day: 2500,
        manufacturing_year: 2022,
        purchase_year: 2020
    });
    assert.equal(badYears.error, "Purchase year cannot be before manufacturing year");

    const validDaily = validateEquipmentPayload({
        name: "Mahindra Tractor",
        type: "Tractor",
        rental_type: "Per Day Only",
        price_per_hour: 0,
        price_per_day: 2500,
        latitude: "27.7172",
        longitude: "85.3240"
    });
    assert.equal(validDaily.error, undefined);
    assert.equal(validDaily.data.rental_type, "daily");
    assert.equal(validDaily.data.price_per_hour, 0);
    assert.equal(validDaily.data.price_per_day, 2500);
});

test("parseBookingInterval accepts both ISO timestamps and YYYY-MM-DD dates", () => {
    const dateBased = parseBookingInterval({
        start_date: "2026-12-21",
        end_date: "2026-12-23"
    });
    assert.equal(dateBased.rentalType, "daily");
    assert.equal(dateBased.startAt, "2026-12-21T00:00:00.000Z");
    assert.equal(dateBased.endAt, "2026-12-23T00:00:00.000Z");

    const hourly = parseBookingInterval({
        start_at: "2026-12-21T08:00:00Z",
        end_at: "2026-12-21T12:00:00Z",
        rental_type: "hourly"
    });
    assert.equal(hourly.rentalType, "hourly");

    const invalidOrder = parseBookingInterval({
        start_at: "2026-12-22T10:00:00Z",
        end_at: "2026-12-21T10:00:00Z"
    });
    assert.equal(invalidOrder.error, "End time must be after start time");
});

test("mapRpcBookingError maps exclusion violation 23P01 to 409", () => {
    const mapped = mapRpcBookingError({
        code: "23P01",
        message: "conflicting key value violates exclusion constraint"
    });
    assert.equal(mapped.status, 409);
});

test("escapePostgrestSearch strips filter control characters and isUuid validates UUIDs", () => {
    assert.equal(
        escapePostgrestSearch("tractor,%()_test"),
        "tractor test"
    );
    assert.equal(isUuid("550e8400-e29b-41d4-a716-446655440000"), true);
    assert.equal(isUuid("123"), false);
});

test("validateOwnerPaymentInput and buildAgriShareQrPayload enforce 0% commission direct owner details", () => {
    const missingEsewa = validateOwnerPaymentInput({
        preferred_method: "esewa",
        account_holder_name: "Hari Gurung"
    });
    assert.match(missingEsewa.error, /eSewa ID/);

    const validBank = validateOwnerPaymentInput({
        preferred_method: "bank",
        account_holder_name: "Hari Gurung",
        bank_name: "Nabil Bank",
        bank_account_number: "01234567890123",
        bank_branch: "Pokhara"
    });
    assert.equal(validBank.error, undefined);
    assert.equal(validBank.data.preferred_method, "bank");

    const qrJson = buildAgriShareQrPayload({
        account: validBank.data,
        bookingId: "550e8400-e29b-41d4-a716-446655440000",
        amount: 2500
    });
    const parsedQr = JSON.parse(qrJson);
    assert.equal(parsedQr.app, "AgriShare");
    assert.equal(parsedQr.commission_percent, 0);
    assert.equal(parsedQr.amount_npr, 2500);
    assert.equal(parsedQr.recipient_name, "Hari Gurung");
    assert.equal(parsedQr.method, "bank");
});

test("fileSignature validates JPEG/PNG/WebP/PDF magic bytes and rejects spoofed buffers", () => {
    const fakePng = Buffer.from("not-really-a-png-file");
    assert.equal(detectAllowedImageType(fakePng), null);
    assert.equal(detectAllowedDocumentType(fakePng), null);

    const realJpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
    assert.deepEqual(detectAllowedImageType(realJpeg), { mime: "image/jpeg", ext: ".jpg" });

    const realPng = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    assert.deepEqual(detectAllowedImageType(realPng), { mime: "image/png", ext: ".png" });

    const realPdf = Buffer.from("%PDF-1.7 test content");
    assert.equal(detectAllowedImageType(realPdf), null);
    assert.deepEqual(detectAllowedDocumentType(realPdf), { mime: "application/pdf", ext: ".pdf" });
});

// -----------------------------------------------------------------------------
// 2. MIDDLEWARE UNIT TESTS
// -----------------------------------------------------------------------------

test("authorize middleware enforces roles", () => {
    const guard = authorize("admin");
    let statusCode = null;
    let payload = null;
    const res = {
        status(code) {
            statusCode = code;
            return this;
        },
        json(body) {
            payload = body;
            return this;
        }
    };

    let nextCalled = false;
    guard({ user: { id: "u1", role: "farmer" } }, res, () => {
        nextCalled = true;
    });
    assert.equal(nextCalled, false);
    assert.equal(statusCode, 403);
    assert.match(payload.message, /permission/i);

    guard({ user: { id: "a1", role: "admin" } }, res, () => {
        nextCalled = true;
    });
    assert.equal(nextCalled, true);
});

test("rate limiter blocks requests above threshold", () => {
    const limiter = createRateLimiter({ windowMs: 60000, maxRequests: 2 });
    const req = { ip: "127.0.0.1", baseUrl: "/api/auth", path: "/login" };
    let statusCode = null;
    const res = {
        setHeader() {},
        status(code) {
            statusCode = code;
            return this;
        },
        json() {
            return this;
        }
    };

    let passed = 0;
    const next = () => {
        passed += 1;
    };

    limiter(req, res, next);
    limiter(req, res, next);
    limiter(req, res, next);

    assert.equal(passed, 2);
    assert.equal(statusCode, 429);
});

// -----------------------------------------------------------------------------
// 3. EXPRESS ROUTE & RBAC INTEGRATION TESTS (WITH MOCKED SUPABASE CLIENTS)
// -----------------------------------------------------------------------------

test("Express app routes enforce auth, RBAC, and RPC booking error mapping", async () => {
    const users = {
        "farmer-token": {
            id: "11111111-1111-4111-8111-111111111111",
            name: "Ram",
            email: "ram@gmail.com",
            phone: "9800000000",
            role: "farmer",
            status: "active",
            is_verified: false
        },
        "owner-token": {
            id: "22222222-2222-4222-8222-222222222222",
            name: "Owner",
            email: "owner@gmail.com",
            phone: "9811111111",
            role: "owner",
            status: "active",
            is_verified: true
        },
        "admin-token": {
            id: "33333333-3333-4333-8333-333333333333",
            name: "Admin",
            email: "admin@gmail.com",
            phone: "9822222222",
            role: "admin",
            status: "active",
            is_verified: true
        }
    };

    const supabaseConfigPath = path.resolve(__dirname, "../config/supabase.js");

    const buildQueryBuilder = (handler) => {
        const state = { filters: [], method: "select", payload: null };
        const builder = {
            select() {
                return builder;
            },
            insert(data) {
                state.method = "insert";
                state.payload = data;
                return builder;
            },
            upsert(data) {
                state.method = "upsert";
                state.payload = data;
                return builder;
            },
            update(data) {
                state.method = "update";
                state.payload = data;
                return builder;
            },
            delete() {
                state.method = "delete";
                return builder;
            },
            eq(col, val) {
                state.filters.push({ op: "eq", col, val });
                return builder;
            },
            in(col, val) {
                state.filters.push({ op: "in", col, val });
                return builder;
            },
            or() {
                return builder;
            },
            order() {
                return builder;
            },
            limit() {
                return builder;
            },
            maybeSingle() {
                return Promise.resolve(handler({ ...state, single: true }));
            },
            single() {
                return Promise.resolve(handler({ ...state, single: true }));
            },
            then(resolve, reject) {
                return Promise.resolve(handler({ ...state, single: false })).then(
                    resolve,
                    reject
                );
            }
        };
        return builder;
    };

    const mockSupabasePublic = {
        auth: {
            async getUser(token) {
                const profile = users[token];
                if (!profile) {
                    return { data: { user: null }, error: { message: "Invalid token" } };
                }
                return { data: { user: { id: profile.id } }, error: null };
            }
        }
    };

    const mockSupabaseAdmin = {
        from(table) {
            return buildQueryBuilder(({ filters, single, method, payload }) => {
                if (table === "profiles") {
                    if (!single) {
                        return { data: Object.values(users), error: null };
                    }
                    const idFilter = filters.find((f) => f.col === "id");
                    const found = Object.values(users).find((u) => u.id === idFilter?.val);
                    return { data: found || null, error: found ? null : { message: "Not found" } };
                }
                if (table === "owner_payment_accounts") {
                    if (method === "upsert") {
                        return { data: payload, error: null };
                    }
                    return {
                        data: {
                            owner_id: users["owner-token"].id,
                            preferred_method: "esewa",
                            account_holder_name: "Owner",
                            esewa_id: "9811111111",
                            is_active: true
                        },
                        error: null
                    };
                }
                if (table === "payments") {
                    const samplePayment = {
                        id: "55555555-5555-4555-8555-555555555555",
                        booking_id: "66666666-6666-4666-8666-666666666666",
                        user_id: users["farmer-token"].id,
                        owner_id: users["owner-token"].id,
                        amount: 2500,
                        commission_amount: 0,
                        recipient_amount: 2500,
                        status: method === "update" ? payload.status : "submitted"
                    };
                    return {
                        data: single ? samplePayment : [samplePayment],
                        error: null
                    };
                }
                if (table === "bookings") {
                    return {
                        data: {
                            id: "66666666-6666-4666-8666-666666666666",
                            equipment_id: "44444444-4444-4444-8444-444444444444",
                            farmer_id: users["farmer-token"].id,
                            status: "confirmed"
                        },
                        error: null
                    };
                }
                if (table === "equipment") {
                    if (single) {
                        return {
                            data: {
                                id: "44444444-4444-4444-8444-444444444444",
                                name: "Tractor",
                                owner_id: users["owner-token"].id
                            },
                            error: null
                        };
                    }
                    return { data: [], error: null };
                }
                return { data: [], count: 0, error: null };
            });
        },
        async rpc(fnName) {
            if (fnName === "create_booking") {
                return {
                    data: null,
                    error: {
                        code: "23P01",
                        message: "conflicting key value violates exclusion constraint"
                    }
                };
            }
            return { data: null, error: null };
        },
        storage: {
            from() {
                return {
                    getPublicUrl: (p) => ({ data: { publicUrl: `https://example.com/${p}` } })
                };
            }
        }
    };

    require.cache[supabaseConfigPath] = {
        id: supabaseConfigPath,
        filename: supabaseConfigPath,
        loaded: true,
        exports: {
            supabasePublic: mockSupabasePublic,
            supabaseAdmin: mockSupabaseAdmin,
            ensureSupabaseConfigured: () => {}
        }
    };

    for (const cachedKey of Object.keys(require.cache)) {
        if (
            cachedKey !== supabaseConfigPath &&
            cachedKey.startsWith(path.resolve(__dirname, "..")) &&
            !cachedKey.includes("node_modules") &&
            !cachedKey.endsWith("backend.test.js")
        ) {
            delete require.cache[cachedKey];
        }
    }

    const app = require("../server");
    const server = await new Promise((resolve) => {
        const s = app.listen(0, () => resolve(s));
    });

    try {
        const baseUrl = `http://127.0.0.1:${server.address().port}`;

        // Health & DB check
        const health = await fetch(`${baseUrl}/`);
        assert.equal(health.status, 200);

        const dbCheck = await fetch(`${baseUrl}/test-db`);
        assert.equal(dbCheck.status, 200);

        // Public equipment list works unauthenticated
        const publicEquipment = await fetch(`${baseUrl}/api/equipment`);
        assert.equal(publicEquipment.status, 200);
        assert.deepEqual(await publicEquipment.json(), []);

        // Unauthenticated admin access fails with 401
        const unauthAdmin = await fetch(`${baseUrl}/api/admin/dashboard`);
        assert.equal(unauthAdmin.status, 401);

        // Farmer cannot access admin or owner routes (403)
        const farmerAdmin = await fetch(`${baseUrl}/api/admin/dashboard`, {
            headers: { Authorization: "Bearer farmer-token" }
        });
        assert.equal(farmerAdmin.status, 403);

        const farmerOwnerEq = await fetch(`${baseUrl}/api/equipment/owner/mine`, {
            headers: { Authorization: "Bearer farmer-token" }
        });
        assert.equal(farmerOwnerEq.status, 403);

        // Admin can access admin dashboard (200)
        const adminDash = await fetch(`${baseUrl}/api/admin/dashboard`, {
            headers: { Authorization: "Bearer admin-token" }
        });
        assert.equal(adminDash.status, 200);

        // Owner cannot create farmer booking (403)
        const ownerBook = await fetch(`${baseUrl}/api/bookings`, {
            method: "POST",
            headers: {
                Authorization: "Bearer owner-token",
                "Content-Type": "application/json"
            },
            body: JSON.stringify({
                equipment_id: "44444444-4444-4444-8444-444444444444",
                start_date: "2026-12-21",
                end_date: "2026-12-22"
            })
        });
        assert.equal(ownerBook.status, 403);

        // Overlapping booking RPC error 23P01 maps to 409
        const overlapBook = await fetch(`${baseUrl}/api/bookings`, {
            method: "POST",
            headers: {
                Authorization: "Bearer farmer-token",
                "Content-Type": "application/json"
            },
            body: JSON.stringify({
                equipment_id: "44444444-4444-4444-8444-444444444444",
                start_date: "2026-12-21",
                end_date: "2026-12-22"
            })
        });
        assert.equal(overlapBook.status, 409);

        // Unknown route returns 404 JSON
        const missing = await fetch(`${baseUrl}/api/does-not-exist`);
        assert.equal(missing.status, 404);

        // Responsive Web Admin Dashboard is served at /admin/
        const webAdmin = await fetch(`${baseUrl}/admin/`);
        assert.equal(webAdmin.status, 200);
        const webAdminHtml = await webAdmin.text();
        assert.match(webAdminHtml, /Krishi Sathi Admin/);

        // Payment RBAC & 0% commission QR flow
        const farmerOwnerPay = await fetch(`${baseUrl}/api/payments/owner-details`, {
            headers: { Authorization: "Bearer farmer-token" }
        });
        assert.equal(farmerOwnerPay.status, 403);

        const ownerSavePay = await fetch(`${baseUrl}/api/payments/owner-details`, {
            method: "PUT",
            headers: {
                Authorization: "Bearer owner-token",
                "Content-Type": "application/json"
            },
            body: JSON.stringify({
                preferred_method: "esewa",
                account_holder_name: "Owner",
                esewa_id: "9811111111"
            })
        });
        assert.equal(ownerSavePay.status, 200);
        const ownerSaveJson = await ownerSavePay.json();
        assert.ok(ownerSaveJson.previewQrPayload);

        const farmerConfirmPay = await fetch(
            `${baseUrl}/api/payments/55555555-5555-4555-8555-555555555555/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer farmer-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "confirm" })
            }
        );
        assert.equal(farmerConfirmPay.status, 403);

        const ownerConfirmPay = await fetch(
            `${baseUrl}/api/payments/55555555-5555-4555-8555-555555555555/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "confirm" })
            }
        );
        assert.equal(ownerConfirmPay.status, 200);
        const confirmJson = await ownerConfirmPay.json();
        assert.equal(confirmJson.payment.status, "completed");
        assert.equal(confirmJson.payment.commission_amount, 0);
    } finally {
        await new Promise((resolve) => server.close(resolve));
    }
});

// -----------------------------------------------------------------------------
// 4. PAYMENT & BOOKING SECURITY TESTS
// -----------------------------------------------------------------------------

test("Payment security: confirmed-only QR, duplicate prevention, ownership & amount checks", async () => {
    const farmerA = {
        id: "11111111-1111-4111-8111-111111111111",
        name: "Ram",
        email: "ram@gmail.com",
        phone: "9800000000",
        role: "farmer",
        status: "active",
        is_verified: false
    };
    const farmerB = {
        id: "77777777-7777-4777-8777-777777777777",
        name: "Sita",
        email: "sita@gmail.com",
        phone: "9800000001",
        role: "farmer",
        status: "active",
        is_verified: false
    };
    const owner = {
        id: "22222222-2222-4222-8222-222222222222",
        name: "Hari",
        email: "owner@gmail.com",
        phone: "9811111111",
        role: "owner",
        status: "active",
        is_verified: true
    };
    const users = {
        "farmer-a": farmerA,
        "farmer-b": farmerB,
        "owner-token": owner
    };

    const eqId = "44444444-4444-4444-8444-444444444444";
    const pendingBookingId = "aaaaaaa1-1111-4111-8111-111111111111";
    const confirmedBookingId = "bbbbbbb2-2222-4222-8222-222222222222";
    const cancelledBookingId = "ccccccc3-3333-4333-8333-333333333333";
    const completedBookingId = "ddddddd4-4444-4444-8444-444444444444";
    const expiredBookingId = "eeeeeee5-5555-4555-8555-555555555555";

    const bookings = new Map([
        [
            pendingBookingId,
            {
                id: pendingBookingId,
                equipment_id: eqId,
                farmer_id: farmerA.id,
                total_price: 2500,
                status: "pending",
                payment_status: "unpaid",
                expires_at: new Date(Date.now() + 86400000).toISOString()
            }
        ],
        [
            confirmedBookingId,
            {
                id: confirmedBookingId,
                equipment_id: eqId,
                farmer_id: farmerA.id,
                total_price: 2500,
                status: "confirmed",
                payment_status: "unpaid",
                expires_at: null
            }
        ],
        [
            cancelledBookingId,
            {
                id: cancelledBookingId,
                equipment_id: eqId,
                farmer_id: farmerA.id,
                total_price: 2500,
                status: "cancelled",
                payment_status: "unpaid",
                expires_at: null
            }
        ],
        [
            completedBookingId,
            {
                id: completedBookingId,
                equipment_id: eqId,
                farmer_id: farmerA.id,
                total_price: 2500,
                status: "completed",
                payment_status: "paid",
                expires_at: null
            }
        ],
        [
            expiredBookingId,
            {
                id: expiredBookingId,
                equipment_id: eqId,
                farmer_id: farmerA.id,
                total_price: 2500,
                status: "pending",
                payment_status: "unpaid",
                expires_at: new Date(Date.now() - 60000).toISOString()
            }
        ]
    ]);

    const payments = [];
    const notifications = [];
    let paySeq = 1;

    const buildStatefulQuery = (table) => {
        const state = { filters: [], method: "select", payload: null };
        const matchRow = (row) =>
            state.filters.every((f) => {
                if (f.op === "eq") return row[f.col] === f.val;
                if (f.op === "in") return f.val.includes(row[f.col]);
                return true;
            });

        const execute = (single = false) => {
            if (table === "profiles") {
                const rows = Object.values(users).filter(matchRow);
                return single
                    ? { data: rows[0] || null, error: rows[0] ? null : { message: "Not found" } }
                    : { data: rows, error: null };
            }
            if (table === "bookings") {
                const all = [...bookings.values()];
                const rows = all.filter(matchRow);
                if (state.method === "update") {
                    rows.forEach((r) => Object.assign(r, state.payload));
                }
                return single
                    ? { data: rows[0] || null, error: rows[0] ? null : { message: "Not found" } }
                    : { data: rows, error: null };
            }
            if (table === "equipment") {
                const eq = { id: eqId, name: "Mahindra Tractor", owner_id: owner.id };
                const matched = matchRow(eq) ? [eq] : [];
                return single
                    ? { data: matched[0] || null, error: matched[0] ? null : { message: "Not found" } }
                    : { data: matched, error: null };
            }
            if (table === "owner_payment_accounts") {
                const acc = {
                    owner_id: owner.id,
                    preferred_method: "esewa",
                    account_holder_name: "Hari Gurung",
                    esewa_id: "9811111111",
                    khalti_id: null,
                    fonepay_id: null,
                    bank_name: null,
                    bank_account_number: null,
                    is_active: true
                };
                const matched = matchRow(acc) ? [acc] : [];
                return single
                    ? { data: matched[0] || null, error: null }
                    : { data: matched, error: null };
            }
            if (table === "payments") {
                if (state.method === "insert") {
                    const row = {
                        id: `88888888-8888-4888-8888-88888888880${paySeq++}`,
                        created_at: new Date().toISOString(),
                        ...state.payload
                    };
                    // Enforce partial unique index for active (submitted/completed) payments
                    const hasActive = payments.some(
                        (p) =>
                            p.booking_id === row.booking_id &&
                            ["submitted", "completed"].includes(p.status)
                    );
                    if (hasActive && ["submitted", "completed"].includes(row.status)) {
                        return { data: null, error: { code: "23505", message: "duplicate key" } };
                    }
                    payments.push(row);
                    return { data: row, error: null };
                }
                if (state.method === "update") {
                    const matched = payments.filter(matchRow);
                    if (matched.length === 0) {
                        return single ? { data: null, error: null } : { data: [], error: null };
                    }
                    matched.forEach((p) => Object.assign(p, state.payload));
                    return single ? { data: matched[0], error: null } : { data: matched, error: null };
                }
                const rows = [...payments].filter(matchRow).reverse();
                return single ? { data: rows[0] || null, error: null } : { data: rows, error: null };
            }
            if (table === "notifications") {
                if (state.method === "insert") {
                    const items = Array.isArray(state.payload) ? state.payload : [state.payload];
                    notifications.push(...items);
                    return { data: items, error: null };
                }
                return { data: notifications, error: null };
            }
            return { data: [], error: null };
        };

        const builder = {
            select: () => builder,
            insert: (data) => {
                state.method = "insert";
                state.payload = data;
                return builder;
            },
            update: (data) => {
                state.method = "update";
                state.payload = data;
                return builder;
            },
            eq: (col, val) => {
                state.filters.push({ op: "eq", col, val });
                return builder;
            },
            in: (col, val) => {
                state.filters.push({ op: "in", col, val });
                return builder;
            },
            or: (expr) => {
                state.orExpr = expr;
                return builder;
            },
            order: () => builder,
            limit: () => builder,
            maybeSingle: () => Promise.resolve(execute(true)),
            single: () => Promise.resolve(execute(true)),
            then: (resolve, reject) => Promise.resolve(execute(false)).then(resolve, reject)
        };
        return builder;
    };

    const supabaseConfigPath = path.resolve(__dirname, "../config/supabase.js");
    require.cache[supabaseConfigPath] = {
        id: supabaseConfigPath,
        filename: supabaseConfigPath,
        loaded: true,
        exports: {
            supabasePublic: {
                auth: {
                    async getUser(token) {
                        const user = users[token];
                        if (!user) return { data: { user: null }, error: { message: "Invalid token" } };
                        return { data: { user: { id: user.id } }, error: null };
                    }
                }
            },
            supabaseAdmin: {
                from: (table) => buildStatefulQuery(table)
            },
            ensureSupabaseConfigured: () => {}
        }
    };

    for (const cachedKey of Object.keys(require.cache)) {
        if (
            cachedKey !== supabaseConfigPath &&
            cachedKey.startsWith(path.resolve(__dirname, "..")) &&
            !cachedKey.includes("node_modules") &&
            !cachedKey.endsWith("backend.test.js")
        ) {
            delete require.cache[cachedKey];
        }
    }

    const app = require("../server");
    const server = await new Promise((resolve) => {
        const s = app.listen(0, () => resolve(s));
    });

    try {
        const baseUrl = `http://127.0.0.1:${server.address().port}`;

        // 1. QR request for pending booking -> 400
        const pendingQr = await fetch(`${baseUrl}/api/payments/booking/${pendingBookingId}/qr`, {
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(pendingQr.status, 400);

        // 2. QR request for expired booking -> 400
        const expiredQr = await fetch(`${baseUrl}/api/payments/booking/${expiredBookingId}/qr`, {
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(expiredQr.status, 400);

        // 3. QR request for completed booking -> 400
        const completedQr = await fetch(`${baseUrl}/api/payments/booking/${completedBookingId}/qr`, {
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(completedQr.status, 400);

        // 4. QR request for confirmed booking -> 200 with 0% commission
        const confirmedQr = await fetch(`${baseUrl}/api/payments/booking/${confirmedBookingId}/qr`, {
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(confirmedQr.status, 200);
        const qrBody = await confirmedQr.json();
        assert.equal(qrBody.commission_amount, 0);
        assert.equal(qrBody.amount, 2500);
        assert.equal(qrBody.payment.status, "awaiting_payment");

        // 5. Payment submission for cancelled booking -> 400
        const cancelledSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${cancelledBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-a",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ payment_method: "esewa" })
            }
        );
        assert.equal(cancelledSubmit.status, 400);

        // 6. Payment submission by unauthorized farmer -> 403
        const unauthorizedSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${confirmedBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-b",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ payment_method: "esewa" })
            }
        );
        assert.equal(unauthorizedSubmit.status, 403);

        // 7. Payment submission with mismatched amount -> 400
        const badAmountSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${confirmedBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-a",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ payment_method: "esewa", amount: 100 })
            }
        );
        assert.equal(badAmountSubmit.status, 400);

        // 8. Payment submission with unconfigured owner method -> 400
        const badMethodSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${confirmedBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-a",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ payment_method: "khalti" })
            }
        );
        assert.equal(badMethodSubmit.status, 400);

        // 9. Valid payment submission -> 200 & sends exactly 1 notification
        const validSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${confirmedBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-a",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({
                    payment_method: "esewa",
                    amount: 2500,
                    farmer_reference: "ESW-12345"
                })
            }
        );
        assert.equal(validSubmit.status, 200);
        const validJson = await validSubmit.json();
        assert.equal(validJson.payment.status, "submitted");
        assert.equal(validJson.payment.commission_amount, 0);
        assert.equal(notifications.length, 1);

        // 10. Duplicate payment submission while status='submitted' -> 409 & NO duplicate notification
        const duplicateSubmit = await fetch(
            `${baseUrl}/api/payments/booking/${confirmedBookingId}/submit`,
            {
                method: "POST",
                headers: {
                    Authorization: "Bearer farmer-a",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({
                    payment_method: "esewa",
                    amount: 2500,
                    farmer_reference: "ESW-99999"
                })
            }
        );
        assert.equal(duplicateSubmit.status, 409);
        assert.equal(notifications.length, 1);

        // 11. Owner confirms payment -> 200 & sends 1 confirmation notification
        const submittedPayId = validJson.payment.id;
        const ownerConfirm = await fetch(
            `${baseUrl}/api/payments/${submittedPayId}/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "confirm" })
            }
        );
        assert.equal(ownerConfirm.status, 200);
        assert.equal((await ownerConfirm.json()).payment.status, "completed");
        assert.equal(notifications.length, 2);

        // 12. Rejecting an already completed payment -> 409
        const rejectCompleted = await fetch(
            `${baseUrl}/api/payments/${submittedPayId}/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "reject", reason: "test" })
            }
        );
        assert.equal(rejectCompleted.status, 409);

        // 13. Confirming an awaiting_payment row (never submitted) -> 400
        payments.push({
            id: "99999999-9999-4999-8999-999999999999",
            booking_id: confirmedBookingId,
            user_id: farmerA.id,
            owner_id: owner.id,
            amount: 2500,
            commission_amount: 0,
            recipient_amount: 2500,
            status: "awaiting_payment"
        });
        const confirmAwaiting = await fetch(
            `${baseUrl}/api/payments/99999999-9999-4999-8999-999999999999/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "confirm" })
            }
        );
        assert.equal(confirmAwaiting.status, 400);

        // 14. Owner cannot confirm an expired pending booking -> 400
        const confirmExpired = await fetch(
            `${baseUrl}/api/bookings/${expiredBookingId}/status`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ status: "confirmed" })
            }
        );
        assert.equal(confirmExpired.status, 400);

        // 15. Owner cannot confirm a payment if booking was cancelled -> 400
        payments.push({
            id: "99999999-9999-4999-8999-999999999998",
            booking_id: cancelledBookingId,
            user_id: farmerA.id,
            owner_id: owner.id,
            amount: 2500,
            commission_amount: 0,
            recipient_amount: 2500,
            status: "submitted"
        });
        const confirmOnCancelled = await fetch(
            `${baseUrl}/api/payments/99999999-9999-4999-8999-999999999998/confirm`,
            {
                method: "PUT",
                headers: {
                    Authorization: "Bearer owner-token",
                    "Content-Type": "application/json"
                },
                body: JSON.stringify({ action: "confirm" })
            }
        );
        assert.equal(confirmOnCancelled.status, 400);

        // 16. Public registration cannot assign admin role -> 400
        const adminSignup = await fetch(`${baseUrl}/api/auth/register`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                name: "Fake Admin",
                email: "fakeadmin@example.com",
                password: "Strong@Password1",
                phone: "9801234567",
                role: "admin"
            })
        });
        assert.equal(adminSignup.status, 400);

        // 17. Complaint referencing another user's booking -> 403
        const foreignComplaint = await fetch(`${baseUrl}/api/complaints`, {
            method: "POST",
            headers: {
                Authorization: "Bearer farmer-b",
                "Content-Type": "application/json"
            },
            body: JSON.stringify({
                subject: "Unauthorized test",
                description: "Attempting to complain about another user booking",
                booking_id: confirmedBookingId
            })
        });
        assert.equal(foreignComplaint.status, 403);

        // 18. Equipment locations endpoint & enriched payment history isolation
        const locsRes = await fetch(`${baseUrl}/api/equipment/locations`);
        assert.equal(locsRes.status, 200);
        const locsJson = await locsRes.json();
        assert.ok(Array.isArray(locsJson.provinces));
        assert.ok(Array.isArray(locsJson.districts));
        assert.ok(Array.isArray(locsJson.municipalities));

        const farmerPaymentsRes = await fetch(`${baseUrl}/api/payments/my`, {
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(farmerPaymentsRes.status, 200);
        const farmerPayments = await farmerPaymentsRes.json();
        assert.ok(farmerPayments.length >= 1);
        assert.equal(farmerPayments[0].equipment_name, "Mahindra Tractor");
        assert.equal(farmerPayments[0].commission_amount, 0);
        assert.equal(farmerPayments[0].direction, "outgoing");

        // 19. Gallery endpoint rejects unauthenticated & farmer uploads
        const unauthImg = await fetch(`${baseUrl}/api/equipment/${eqId}/images`, { method: "POST" });
        assert.equal(unauthImg.status, 401);
        const farmerImg = await fetch(`${baseUrl}/api/equipment/${eqId}/images`, {
            method: "POST",
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(farmerImg.status, 403);
    } finally {
        await new Promise((resolve) => server.close(resolve));
    }
});
