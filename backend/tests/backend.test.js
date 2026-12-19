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
                            farmer_id: users["farmer-token"].id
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
