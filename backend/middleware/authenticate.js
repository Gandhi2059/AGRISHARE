const {
    supabasePublic,
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");

const extractBearerToken = (authorizationHeader) => {
    if (typeof authorizationHeader !== "string") {
        return null;
    }
    const match = authorizationHeader.match(/^Bearer\s+(.+)$/i);
    return match ? match[1].trim() : null;
};

const resolveAuthenticatedProfile = async (token) => {
    ensureSupabaseConfigured();

    const { data, error } = await supabasePublic.auth.getUser(token);
    if (error || !data || !data.user) {
        const authError = new Error("Invalid or expired token");
        authError.statusCode = 401;
        throw authError;
    }

    const { data: profile, error: profileError } = await supabaseAdmin
        .from("profiles")
        .select("id, name, email, phone, role, status, is_verified")
        .eq("id", data.user.id)
        .single();

    if (profileError || !profile) {
        const notFoundError = new Error("User profile not found");
        notFoundError.statusCode = 403;
        throw notFoundError;
    }

    if (profile.status !== "active") {
        const forbiddenError = new Error("Account is not active");
        forbiddenError.statusCode = 403;
        throw forbiddenError;
    }

    return profile;
};

const authenticate = async (req, res, next) => {
    try {
        const token = extractBearerToken(req.headers.authorization);
        if (!token) {
            return res.status(401).json({
                message: "Authentication required"
            });
        }

        const profile = await resolveAuthenticatedProfile(token);
        req.user = profile;
        req.accessToken = token;
        return next();
    } catch (error) {
        if (error.statusCode) {
            return res.status(error.statusCode).json({
                message: error.message
            });
        }
        return next(error);
    }
};

const optionalAuthenticate = async (req, res, next) => {
    try {
        const token = extractBearerToken(req.headers.authorization);
        if (!token) {
            return next();
        }

        const profile = await resolveAuthenticatedProfile(token);
        req.user = profile;
        req.accessToken = token;
        return next();
    } catch (_) {
        // Public routes proceed unauthenticated if optional token is invalid.
        return next();
    }
};

module.exports = {
    authenticate,
    optionalAuthenticate,
    extractBearerToken
};
