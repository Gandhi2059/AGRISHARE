const { createClient } = require("@supabase/supabase-js");
require("dotenv").config();

const supabaseUrl = process.env.SUPABASE_URL;
const supabasePublishableKey =
    process.env.SUPABASE_PUBLISHABLE_KEY || process.env.SUPABASE_ANON_KEY;
const supabaseSecretKey =
    process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !supabasePublishableKey || !supabaseSecretKey) {
    console.warn(
        "Warning: SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, or SUPABASE_SECRET_KEY is not set in environment."
    );
}

const createSupabaseClient = (key, options = {}) => {
    if (!supabaseUrl || !key) {
        return null;
    }

    return createClient(supabaseUrl, key, options);
};

// Public client: verifies user JWTs and runs user-facing auth calls.
const supabasePublic = createSupabaseClient(supabasePublishableKey, {
    auth: {
        autoRefreshToken: false,
        persistSession: false
    }
});

// Admin client: bypasses RLS for server-side workflows, RPCs, and admin actions.
const supabaseAdmin = createSupabaseClient(supabaseSecretKey, {
    auth: {
        autoRefreshToken: false,
        persistSession: false
    }
});

const ensureSupabaseConfigured = () => {
    if (!supabasePublic || !supabaseAdmin) {
        const error = new Error(
            "Supabase environment variables are not configured. Set SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, and SUPABASE_SECRET_KEY."
        );
        error.statusCode = 500;
        throw error;
    }
};

module.exports = {
    supabasePublic,
    supabaseAdmin,
    ensureSupabaseConfigured
};
