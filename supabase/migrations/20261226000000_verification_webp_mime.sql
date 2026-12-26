-- =============================================================================
-- AGRISHARE - ALLOW WEBP IN VERIFICATION DOCUMENTS STORAGE BUCKET
-- Matches backend validation (fileSignature.js / verificationRoutes.js) and
-- Flutter client upload logic (api_service.dart).
-- Status: Created on disk; NOT applied remotely without explicit permission.
-- =============================================================================

BEGIN;

UPDATE storage.buckets
SET allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
WHERE id = 'verification-documents';

COMMIT;
