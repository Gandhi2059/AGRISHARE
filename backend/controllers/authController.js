const {
    supabasePublic,
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const {
    NAME_REGEX,
    EMAIL_REGEX,
    NEPALI_PHONE_REGEX,
    STRONG_PASSWORD_REGEX
} = require("../utils/validation");

const registerUser = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        let { name, email, password, phone, role } = req.body;

        name = typeof name === "string" ? name.trim() : "";
        email = typeof email === "string" ? email.trim().toLowerCase() : "";
        password = typeof password === "string" ? password : "";
        phone = typeof phone === "string" ? phone.trim() : "";
        role = typeof role === "string" ? role.trim().toLowerCase() : "";

        if (!name || !email || !password || !phone || !role) {
            return res.status(400).json({
                message: "All fields are required"
            });
        }

        if (!NAME_REGEX.test(name)) {
            return res.status(400).json({
                message: "Name must contain letters only"
            });
        }

        if (name.length < 2 || name.length > 100) {
            return res.status(400).json({
                message: "Name must be between 2 and 100 characters"
            });
        }

        if (!EMAIL_REGEX.test(email) || email.length > 254) {
            return res.status(400).json({
                message: "Please enter a valid email address"
            });
        }

        if (!NEPALI_PHONE_REGEX.test(phone)) {
            return res.status(400).json({
                message: "Enter a valid 10-digit Nepali mobile number"
            });
        }

        if (!STRONG_PASSWORD_REGEX.test(password)) {
            return res.status(400).json({
                message:
                    "Password must be at least 8 characters and include uppercase, lowercase, number and special character"
            });
        }

        if (!["farmer", "owner"].includes(role)) {
            return res.status(400).json({
                message: "Role must be farmer or owner"
            });
        }

        // Check existing email and phone via separate parameterized eq filters
        // to avoid PostgREST .or() syntax injection via special email characters.
        const [emailCheck, phoneCheck] = await Promise.all([
            supabaseAdmin
                .from("profiles")
                .select("id")
                .eq("email", email)
                .limit(1),
            supabaseAdmin
                .from("profiles")
                .select("id")
                .eq("phone", phone)
                .limit(1)
        ]);

        if (emailCheck.error) throw emailCheck.error;
        if (phoneCheck.error) throw phoneCheck.error;

        const duplicateEmail = Boolean(emailCheck.data && emailCheck.data.length > 0);
        const duplicatePhone = Boolean(phoneCheck.data && phoneCheck.data.length > 0);

        if (duplicateEmail && duplicatePhone) {
            return res.status(409).json({
                message: "Email and phone number are already registered"
            });
        }
        if (duplicateEmail) {
            return res.status(409).json({
                message: "Email already registered"
            });
        }
        if (duplicatePhone) {
            return res.status(409).json({
                message: "Phone number already registered"
            });
        }

        const { data, error } = await supabasePublic.auth.signUp({
            email,
            password,
            options: {
                data: {
                    name,
                    full_name: name,
                    phone,
                    role
                }
            }
        });

        if (error) {
            const status =
                error.status === 422 || /already registered/i.test(error.message)
                    ? 409
                    : error.status || 400;
            return res.status(status).json({
                message: error.message || "Registration failed"
            });
        }

        return res.status(201).json({
            message: "User registered successfully",
            userId: data.user ? data.user.id : null,
            requiresEmailVerification: !data.session
        });
    } catch (error) {
        return next(error);
    }
};

const loginUser = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { email, password } = req.body;

        if (
            typeof email !== "string" ||
            typeof password !== "string" ||
            !email.trim() ||
            !password
        ) {
            return res.status(400).json({
                message: "Email and password are required"
            });
        }

        const cleanEmail = email.trim().toLowerCase();

        const { data, error } = await supabasePublic.auth.signInWithPassword({
            email: cleanEmail,
            password
        });

        if (error || !data || !data.user || !data.session) {
            return res.status(401).json({
                message: error?.message || "Invalid email or password"
            });
        }

        const { data: profile, error: profileError } = await supabaseAdmin
            .from("profiles")
            .select("id, name, email, phone, role, status, is_verified")
            .eq("id", data.user.id)
            .single();

        if (profileError || !profile) {
            return res.status(403).json({
                message: "User profile not found"
            });
        }

        if (profile.status !== "active") {
            return res.status(403).json({
                message: `Account is ${profile.status}. Please contact support.`
            });
        }

        return res.status(200).json({
            message: "Login successful",
            token: data.session.access_token,
            refresh_token: data.session.refresh_token,
            user: profile
        });
    } catch (error) {
        return next(error);
    }
};

const getCurrentUser = async (req, res) => {
    return res.json({
        user: req.user
    });
};

const updateCurrentUser = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const updates = {};
        if (req.body?.name !== undefined) {
            const name = typeof req.body.name === "string" ? req.body.name.trim() : "";
            if (!name || !NAME_REGEX.test(name) || name.length < 2 || name.length > 100) {
                return res.status(400).json({
                    message: "Name must contain letters only and be 2-100 characters"
                });
            }
            updates.name = name;
        }

        if (req.body?.phone !== undefined) {
            const phone = typeof req.body.phone === "string" ? req.body.phone.trim() : "";
            if (!NEPALI_PHONE_REGEX.test(phone)) {
                return res.status(400).json({
                    message: "Enter a valid 10-digit Nepali mobile number"
                });
            }
            if (phone !== req.user.phone) {
                const { data: existingPhone, error: phoneErr } = await supabaseAdmin
                    .from("profiles")
                    .select("id")
                    .eq("phone", phone)
                    .neq("id", req.user.id)
                    .limit(1);
                if (phoneErr) throw phoneErr;
                if (existingPhone && existingPhone.length > 0) {
                    return res.status(409).json({
                        message: "Phone number already registered"
                    });
                }
            }
            updates.phone = phone;
        }

        if (Object.keys(updates).length === 0) {
            return res.status(400).json({
                message: "No valid profile updates provided"
            });
        }

        const { data: updated, error } = await supabaseAdmin
            .from("profiles")
            .update(updates)
            .eq("id", req.user.id)
            .select("id, name, email, phone, role, status, is_verified")
            .single();

        if (error) throw error;

        return res.json({
            message: "Profile updated successfully",
            user: updated
        });
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    registerUser,
    loginUser,
    getCurrentUser,
    updateCurrentUser
};
