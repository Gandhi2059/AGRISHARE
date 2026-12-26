const test = require("node:test");
const assert = require("node:assert/strict");
const path = require("node:path");

const {
    validateFarmLocationPayload
} = require("../controllers/bookingLocationController");

test("validateFarmLocationPayload enforces consent, coordinates, ward, and source", () => {
    const noConsent = validateFarmLocationPayload({
        latitude: 27.7,
        longitude: 85.3,
        consent_given: false
    });
    assert.match(noConsent.error, /consent/i);

    const badLat = validateFarmLocationPayload({
        latitude: 95,
        longitude: 85.3,
        consent_given: true
    });
    assert.match(badLat.error, /coordinates/i);

    const badLng = validateFarmLocationPayload({
        latitude: 27.7,
        longitude: -190,
        consent_given: true
    });
    assert.match(badLng.error, /coordinates/i);

    const badWard = validateFarmLocationPayload({
        latitude: 27.7,
        longitude: 85.3,
        ward_number: 40,
        consent_given: true
    });
    assert.match(badWard.error, /Ward number/i);

    const badSource = validateFarmLocationPayload({
        latitude: 27.7,
        longitude: 85.3,
        location_source: "background_tracker",
        consent_given: true
    });
    assert.match(badSource.error, /location_source/i);

    const ok = validateFarmLocationPayload({
        province: "Lumbini",
        district: "Rupandehi",
        municipality: "Butwal",
        ward_number: 7,
        landmark: "Near canal",
        latitude: 27.70056789,
        longitude: 83.44831234,
        location_source: "gps",
        consent_given: true
    });
    assert.equal(ok.error, undefined);
    assert.equal(ok.data.latitude, 27.700568);
    assert.equal(ok.data.longitude, 83.448312);
    assert.equal(ok.data.ward_number, 7);
    assert.equal(ok.data.location_source, "gps");
});

test("Booking farm location API enforces RBAC, privacy, pending-only edit, and deletion", async () => {
    const farmerA = { id: "11111111-1111-4111-8111-111111111111", name: "Farmer A", role: "farmer", status: "active" };
    const farmerB = { id: "22222222-2222-4222-8222-222222222222", name: "Farmer B", role: "farmer", status: "active" };
    const ownerA  = { id: "33333333-3333-4333-8333-333333333333", name: "Owner A",  role: "owner",  status: "active" };
    const ownerB  = { id: "44444444-4444-4444-8444-444444444444", name: "Owner B",  role: "owner",  status: "active" };

    const users = {
        "farmer-a": farmerA,
        "farmer-b": farmerB,
        "owner-a": ownerA,
        "owner-b": ownerB
    };

    const eqId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    const bookingId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";

    const booking = {
        id: bookingId,
        equipment_id: eqId,
        farmer_id: farmerA.id,
        status: "pending",
        end_at: new Date(Date.now() + 2 * 86400000).toISOString()
    };
    const equipment = {
        id: eqId,
        owner_id: ownerA.id,
        name: "Test Tractor",
        listing_status: "approved",
        is_available: true
    };
    const locations = new Map();

    const makeQuery = (table) => {
        const state = { filters: [], method: "select", payload: null };
        const run = (single) => {
            if (table === "profiles") {
                const idF = state.filters.find((f) => f.col === "id")?.val;
                const found = Object.values(users).find((u) => u.id === idF);
                return { data: single ? found || null : (found ? [found] : []), error: null };
            }
            if (table === "bookings") {
                const idF = state.filters.find((f) => f.col === "id")?.val;
                const found = idF === booking.id ? booking : null;
                return { data: single ? found : (found ? [found] : []), error: null };
            }
            if (table === "equipment") {
                const idF = state.filters.find((f) => f.col === "id")?.val;
                if (single) return { data: idF === equipment.id ? equipment : null, error: null };
                return { data: [equipment], error: null };
            }
            if (table === "booking_locations") {
                const bId = state.filters.find((f) => f.col === "booking_id")?.val;
                if (state.method === "upsert") {
                    const row = {
                        id: "cccccccc-cccc-4ccc-8ccc-cccccccccccc",
                        created_at: new Date().toISOString(),
                        updated_at: new Date().toISOString(),
                        ...state.payload
                    };
                    locations.set(row.booking_id, row);
                    return { data: row, error: null };
                }
                if (state.method === "delete") {
                    locations.delete(bId);
                    return { data: [], error: null };
                }
                const found = locations.get(bId) || null;
                return { data: single ? found : (found ? [found] : []), error: null };
            }
            return { data: single ? null : [], error: null };
        };

        const b = {
            select: () => b,
            upsert: (p) => { state.method = "upsert"; state.payload = p; return b; },
            delete: () => { state.method = "delete"; return b; },
            eq: (col, val) => { state.filters.push({ col, val }); return b; },
            in: () => b,
            order: () => b,
            limit: () => b,
            maybeSingle: () => Promise.resolve(run(true)),
            single: () => Promise.resolve(run(true)),
            then: (res, rej) => Promise.resolve(run(false)).then(res, rej)
        };
        return b;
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
                        const u = users[token];
                        return u
                            ? { data: { user: { id: u.id } }, error: null }
                            : { data: { user: null }, error: { message: "Invalid" } };
                    }
                }
            },
            supabaseAdmin: {
                from: (table) => makeQuery(table),
                storage: { from: () => ({ getPublicUrl: (p) => ({ data: { publicUrl: p } }) }) }
            },
            ensureSupabaseConfigured: () => {}
        }
    };

    for (const key of Object.keys(require.cache)) {
        if (
            key !== supabaseConfigPath &&
            key.startsWith(path.resolve(__dirname, "..")) &&
            !key.includes("node_modules") &&
            !key.endsWith(".test.js")
        ) {
            delete require.cache[key];
        }
    }

    const app = require("../server");
    const server = await new Promise((resolve) => {
        const s = app.listen(0, "127.0.0.1", () => resolve(s));
    });

    try {
        const base = `http://127.0.0.1:${server.address().port}`;
        const url = `${base}/api/bookings/${bookingId}/location`;

        // 1. Unauthenticated blocked (401)
        assert.equal((await fetch(url)).status, 401);

        // 2. Farmer saves valid manual map location (200)
        const saveRes = await fetch(url, {
            method: "PUT",
            headers: { Authorization: "Bearer farmer-a", "Content-Type": "application/json" },
            body: JSON.stringify({
                province: "Gandaki",
                district: "Kaski",
                municipality: "Pokhara",
                ward_number: 12,
                landmark: "East paddy field",
                latitude: 28.2096,
                longitude: 83.9856,
                location_source: "manual_map",
                consent_given: true
            })
        });
        assert.equal(saveRes.status, 200);
        const saved = await saveRes.json();
        assert.equal(saved.location.province, "Gandaki");
        assert.equal(saved.location.ward_number, 12);
        assert.ok(saved.location.retention_until);

        // 3. Farmer B & Owner B cannot read (403)
        assert.equal((await fetch(url, { headers: { Authorization: "Bearer farmer-b" } })).status, 403);
        assert.equal((await fetch(url, { headers: { Authorization: "Bearer owner-b" } })).status, 403);

        // 4. Booked equipment's owner (Owner A) CAN read (200)
        const ownerView = await fetch(url, { headers: { Authorization: "Bearer owner-a" } });
        assert.equal(ownerView.status, 200);
        const ownerJson = await ownerView.json();
        assert.equal(ownerJson.location.latitude, 28.2096);
        assert.equal(ownerJson.location.longitude, 83.9856);

        // 5. Public equipment listing never leaks farmer farm coordinates
        const pubEq = await (await fetch(`${base}/api/equipment`)).json();
        assert.equal(pubEq[0].latitude, undefined);
        assert.equal(pubEq[0].longitude, undefined);

        // 6. Owner A cannot overwrite farmer's location (403) or delete it (403)
        assert.equal(
            (await fetch(url, {
                method: "PUT",
                headers: { Authorization: "Bearer owner-a", "Content-Type": "application/json" },
                body: JSON.stringify({ latitude: 28.2, longitude: 83.9, consent_given: true })
            })).status,
            403
        );
        assert.equal(
            (await fetch(url, { method: "DELETE", headers: { Authorization: "Bearer owner-a" } })).status,
            403
        );

        // 7. Farmer updates location while pending (200)
        const updRes = await fetch(url, {
            method: "PUT",
            headers: { Authorization: "Bearer farmer-a", "Content-Type": "application/json" },
            body: JSON.stringify({
                province: "Gandaki",
                district: "Kaski",
                municipality: "Pokhara",
                ward_number: 13,
                latitude: 28.21,
                longitude: 83.99,
                location_source: "gps",
                consent_given: true
            })
        });
        assert.equal(updRes.status, 200);
        assert.equal((await updRes.json()).location.ward_number, 13);

        // 8. After booking is confirmed, farmer update is blocked (400)
        booking.status = "confirmed";
        const blockedUpd = await fetch(url, {
            method: "PUT",
            headers: { Authorization: "Bearer farmer-a", "Content-Type": "application/json" },
            body: JSON.stringify({ latitude: 28.22, longitude: 84.0, consent_given: true })
        });
        assert.equal(blockedUpd.status, 400);

        // 9. Farmer can revoke / delete their shared location (200)
        const delRes = await fetch(url, {
            method: "DELETE",
            headers: { Authorization: "Bearer farmer-a" }
        });
        assert.equal(delRes.status, 200);
        const afterDel = await (await fetch(url, { headers: { Authorization: "Bearer owner-a" } })).json();
        assert.equal(afterDel.location, null);
    } finally {
        await new Promise((resolve) => server.close(resolve));
    }
});
