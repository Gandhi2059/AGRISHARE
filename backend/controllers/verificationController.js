const crypto = require("crypto");
const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { clean } = require("../utils/validation");
const { detectAllowedDocumentType } = require("../utils/fileSignature");

const VERIFICATION_BUCKET = "verification-documents";

const submitVerification = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const documentType = clean(req.body?.document_type);
        if (!documentType || documentType.length < 2 || documentType.length > 100) {
            return res.status(400).json({
                message: "Document type is required (e.g. Citizenship, License, Registration)"
            });
        }

        let documentPath = clean(req.body?.document_path);
        let uploadedPath = null;

        if (req.file) {
            const detected = detectAllowedDocumentType(req.file.buffer);
            if (!detected) {
                return res.status(400).json({
                    message: "Invalid document file signature. Upload a valid JPEG, PNG, WebP, or PDF."
                });
            }

            const storagePath = `${req.user.id}/verify-${Date.now()}-${crypto.randomUUID().slice(0, 8)}${detected.ext}`;
            const { error: uploadError } = await supabaseAdmin.storage
                .from(VERIFICATION_BUCKET)
                .upload(storagePath, req.file.buffer, {
                    contentType: detected.mime,
                    upsert: false
                });

            if (uploadError) throw uploadError;
            documentPath = storagePath;
            uploadedPath = storagePath;
        } else if (
            documentPath &&
            (documentPath.includes("..") || !documentPath.startsWith(`${req.user.id}/`))
        ) {
            return res.status(403).json({
                message: "Document path must belong to your own verification folder"
            });
        }

        if (!documentPath) {
            return res.status(400).json({
                message: "A verification document file or path is required"
            });
        }

        const { data: verification, error } = await supabaseAdmin
            .from("user_verifications")
            .insert({
                user_id: req.user.id,
                document_type: documentType,
                document_path: documentPath,
                status: "pending"
            })
            .select("*")
            .single();

        if (error) {
            if (uploadedPath) {
                await supabaseAdmin.storage
                    .from(VERIFICATION_BUCKET)
                    .remove([uploadedPath]);
            }
            throw error;
        }

        return res.status(201).json({
            message: "Verification document submitted for admin review",
            verification
        });
    } catch (error) {
        return next(error);
    }
};

const getMyVerifications = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("user_verifications")
            .select("*")
            .eq("user_id", req.user.id)
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    submitVerification,
    getMyVerifications
};
