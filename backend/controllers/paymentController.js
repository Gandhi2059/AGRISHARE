const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const VALID_METHODS = ["khalti", "esewa", "bank", "fonepay"];

const isBookingExpired = (booking) => {
    if (!booking) return false;
    if (booking.status === "expired") return true;
    if (booking.status === "pending" && booking.expires_at) {
        const expiresAtMs = new Date(booking.expires_at).getTime();
        if (Number.isFinite(expiresAtMs) && expiresAtMs <= Date.now()) {
            return true;
        }
    }
    return false;
};

const validateConfirmedPayableBooking = (booking, actionLabel = "paid") => {
    if (isBookingExpired(booking)) {
        return {
            status: 400,
            message: `Expired bookings cannot be ${actionLabel}`
        };
    }

    if (booking.status !== "confirmed") {
        const messages = {
            pending: `Booking must be confirmed by the owner before it can be ${actionLabel}`,
            cancelled: `Cancelled bookings cannot be ${actionLabel}`,
            rejected: `Rejected bookings cannot be ${actionLabel}`,
            completed: `Completed bookings cannot generate new payments or be ${actionLabel}`
        };
        return {
            status: 400,
            message:
                messages[booking.status] ||
                `Booking status '${booking.status}' is not eligible for payment`
        };
    }

    if (booking.payment_status === "paid") {
        return {
            status: 409,
            message: "This booking has already been confirmed as paid"
        };
    }

    return null;
};

const ownerSupportsMethod = (ownerAccount, method) => {
    if (!ownerAccount) return false;
    if (method === "owner_qr") return true;
    switch (method) {
        case "khalti":
            return Boolean(clean(ownerAccount.khalti_id));
        case "esewa":
            return Boolean(clean(ownerAccount.esewa_id));
        case "fonepay":
            return Boolean(clean(ownerAccount.fonepay_id));
        case "bank":
            return Boolean(
                clean(ownerAccount.bank_name) &&
                    clean(ownerAccount.bank_account_number)
            );
        default:
            return false;
    }
};

const resolvePrimaryAccountIdentifier = (account) => {
    if (!account) return "";
    switch (account.preferred_method) {
        case "khalti":
            return account.khalti_id || "";
        case "esewa":
            return account.esewa_id || "";
        case "fonepay":
            return account.fonepay_id || "";
        case "bank":
            return [account.bank_name, account.bank_account_number]
                .filter(Boolean)
                .join(" - ");
        default:
            return "";
    }
};

const buildAgriShareQrPayload = ({
    account,
    bookingId = null,
    amount = null
}) => {
    const payload = {
        app: "AgriShare",
        model: "direct_owner_payment",
        commission_percent: 0,
        recipient_name: account.account_holder_name,
        method: account.preferred_method,
        account_id: resolvePrimaryAccountIdentifier(account),
        ...(account.khalti_id ? { khalti_id: account.khalti_id } : {}),
        ...(account.esewa_id ? { esewa_id: account.esewa_id } : {}),
        ...(account.fonepay_id ? { fonepay_id: account.fonepay_id } : {}),
        ...(account.bank_name ? { bank_name: account.bank_name } : {}),
        ...(account.bank_account_number
            ? { bank_account_number: account.bank_account_number }
            : {}),
        ...(account.bank_branch ? { bank_branch: account.bank_branch } : {}),
        ...(bookingId ? { booking_id: bookingId } : {}),
        ...(amount !== null ? { amount_npr: Number(amount) } : {})
    };

    return JSON.stringify(payload);
};

const validateOwnerPaymentInput = (body) => {
    const preferredMethod = clean(body.preferred_method)
        ? String(body.preferred_method).trim().toLowerCase()
        : "esewa";

    if (!VALID_METHODS.includes(preferredMethod)) {
        return {
            error: "Preferred payment method must be khalti, esewa, bank, or fonepay"
        };
    }

    const accountHolderName = clean(body.account_holder_name);
    if (!accountHolderName || accountHolderName.length < 2) {
        return { error: "Account holder name is required" };
    }

    const khaltiId = clean(body.khalti_id);
    const esewaId = clean(body.esewa_id);
    const fonepayId = clean(body.fonepay_id);
    const bankName = clean(body.bank_name);
    const bankAccountNumber = clean(body.bank_account_number);
    const bankBranch = clean(body.bank_branch);
    const paymentInstructions = clean(body.payment_instructions);

    if (preferredMethod === "khalti" && !khaltiId) {
        return { error: "Khalti ID / mobile number is required for Khalti" };
    }
    if (preferredMethod === "esewa" && !esewaId) {
        return { error: "eSewa ID / mobile number is required for eSewa" };
    }
    if (preferredMethod === "fonepay" && !fonepayId) {
        return { error: "Fonepay ID is required for Fonepay" };
    }
    if (preferredMethod === "bank" && (!bankName || !bankAccountNumber)) {
        return {
            error: "Bank name and account number are required for Bank Transfer"
        };
    }

    return {
        data: {
            preferred_method: preferredMethod,
            account_holder_name: accountHolderName,
            khalti_id: khaltiId,
            esewa_id: esewaId,
            fonepay_id: fonepayId,
            bank_name: bankName,
            bank_account_number: bankAccountNumber,
            bank_branch: bankBranch,
            payment_instructions: paymentInstructions,
            is_active: true
        }
    };
};

// =============================================================================
// GET OWNER'S EDITABLE PAYMENT DETAILS
// =============================================================================
const getOwnerPaymentDetails = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data, error } = await supabaseAdmin
            .from("owner_payment_accounts")
            .select("*")
            .eq("owner_id", req.user.id)
            .maybeSingle();

        if (error) throw error;

        return res.json({
            paymentDetails: data || null,
            previewQrPayload: data ? buildAgriShareQrPayload({ account: data }) : null
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// SAVE / UPDATE OWNER'S PAYMENT DETAILS
// =============================================================================
const upsertOwnerPaymentDetails = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const validation = validateOwnerPaymentInput(req.body);
        if (validation.error) {
            return res.status(400).json({ message: validation.error });
        }

        const payload = {
            owner_id: req.user.id,
            ...validation.data
        };

        const { data, error } = await supabaseAdmin
            .from("owner_payment_accounts")
            .upsert(payload, { onConflict: "owner_id" })
            .select("*")
            .single();

        if (error) throw error;

        return res.json({
            message: "Payment details saved successfully",
            paymentDetails: data,
            previewQrPayload: buildAgriShareQrPayload({ account: data })
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GENERATE DIRECT OWNER QR FOR A BOOKING (0% COMMISSION)
// =============================================================================
const getBookingPaymentQr = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { bookingId } = req.params;
        if (!isUuid(bookingId)) {
            return res.status(400).json({ message: "Valid booking ID is required" });
        }

        const { data: booking, error: bookingError } = await supabaseAdmin
            .from("bookings")
            .select("*")
            .eq("id", bookingId)
            .single();

        if (bookingError || !booking) {
            return res.status(404).json({ message: "Booking not found" });
        }

        const { data: equipment, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, name, owner_id")
            .eq("id", booking.equipment_id)
            .single();

        if (eqError || !equipment) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const isAuthorized =
            req.user.role === "admin" ||
            booking.farmer_id === req.user.id ||
            equipment.owner_id === req.user.id;

        if (!isAuthorized) {
            return res.status(403).json({
                message: "You are not authorized to view payment details for this booking"
            });
        }

        const bookingErrorResponse = validateConfirmedPayableBooking(
            booking,
            "paid via QR"
        );
        if (bookingErrorResponse) {
            return res.status(bookingErrorResponse.status).json({
                message: bookingErrorResponse.message
            });
        }

        const { data: ownerAccount, error: accError } = await supabaseAdmin
            .from("owner_payment_accounts")
            .select("*")
            .eq("owner_id", equipment.owner_id)
            .eq("is_active", true)
            .maybeSingle();

        if (accError) throw accError;

        if (!ownerAccount) {
            return res.status(404).json({
                message:
                    "Equipment owner has not added payment details yet. Please contact the owner."
            });
        }

        if (!ownerSupportsMethod(ownerAccount, ownerAccount.preferred_method)) {
            return res.status(400).json({
                message:
                    "Equipment owner's configured payment account is incomplete."
            });
        }

        const amountNpr = Number(booking.total_price);
        if (!Number.isFinite(amountNpr) || amountNpr <= 0) {
            return res.status(400).json({
                message: "Booking amount is invalid"
            });
        }

        const qrPayload = buildAgriShareQrPayload({
            account: ownerAccount,
            bookingId: booking.id,
            amount: amountNpr
        });

        const { data: existingPayment } = await supabaseAdmin
            .from("payments")
            .select("*")
            .eq("booking_id", booking.id)
            .order("created_at", { ascending: false })
            .limit(1)
            .maybeSingle();

        let payment = existingPayment;
        if (!payment) {
            const { data: createdPayment, error: createPayError } = await supabaseAdmin
                .from("payments")
                .insert({
                    booking_id: booking.id,
                    user_id: booking.farmer_id,
                    owner_id: equipment.owner_id,
                    provider: ownerAccount.preferred_method,
                    qr_payload: qrPayload,
                    amount: amountNpr,
                    commission_amount: 0,
                    recipient_amount: amountNpr,
                    status: "awaiting_payment"
                })
                .select("*")
                .single();

            if (createPayError) {
                if (createPayError.code === "23505") {
                    const { data: concurrentPayment } = await supabaseAdmin
                        .from("payments")
                        .select("*")
                        .eq("booking_id", booking.id)
                        .order("created_at", { ascending: false })
                        .limit(1)
                        .maybeSingle();
                    payment = concurrentPayment;
                } else {
                    throw createPayError;
                }
            } else {
                payment = createdPayment;
            }
        }

        return res.json({
            booking_id: booking.id,
            equipment_name: equipment.name,
            amount: amountNpr,
            commission_amount: 0,
            recipient_amount: amountNpr,
            qr_payload: qrPayload,
            recipient: {
                owner_id: equipment.owner_id,
                preferred_method: ownerAccount.preferred_method,
                account_holder_name: ownerAccount.account_holder_name,
                primary_account_id: resolvePrimaryAccountIdentifier(ownerAccount),
                khalti_id: ownerAccount.khalti_id,
                esewa_id: ownerAccount.esewa_id,
                fonepay_id: ownerAccount.fonepay_id,
                bank_name: ownerAccount.bank_name,
                bank_account_number: ownerAccount.bank_account_number,
                bank_branch: ownerAccount.bank_branch,
                payment_instructions: ownerAccount.payment_instructions
            },
            payment
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// FARMER SUBMITS DIRECT PAYMENT CONFIRMATION ("I HAVE PAID")
// =============================================================================
const submitBookingPayment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { bookingId } = req.params;
        if (!isUuid(bookingId)) {
            return res.status(400).json({ message: "Valid booking ID is required" });
        }

        const { data: booking, error: bookingError } = await supabaseAdmin
            .from("bookings")
            .select("*")
            .eq("id", bookingId)
            .single();

        if (bookingError || !booking) {
            return res.status(404).json({ message: "Booking not found" });
        }

        if (booking.farmer_id !== req.user.id) {
            return res.status(403).json({
                message: "You can only submit payment for your own bookings"
            });
        }

        const bookingErrorResponse = validateConfirmedPayableBooking(
            booking,
            "paid"
        );
        if (bookingErrorResponse) {
            return res.status(bookingErrorResponse.status).json({
                message: bookingErrorResponse.message
            });
        }

        const amountNpr = Number(booking.total_price);
        if (!Number.isFinite(amountNpr) || amountNpr <= 0) {
            return res.status(400).json({
                message: "Booking amount is invalid"
            });
        }

        // If client provides an amount, enforce exact match against authoritative booking total.
        if (
            req.body?.amount !== undefined &&
            req.body?.amount !== null &&
            String(req.body.amount).trim() !== ""
        ) {
            const suppliedAmount = Number(req.body.amount);
            if (
                !Number.isFinite(suppliedAmount) ||
                Math.round(suppliedAmount * 100) !== Math.round(amountNpr * 100)
            ) {
                return res.status(400).json({
                    message: `Payment amount must match the booking total (Rs. ${amountNpr})`
                });
            }
        }

        const { data: equipment, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, name, owner_id")
            .eq("id", booking.equipment_id)
            .single();

        if (eqError || !equipment) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const { data: ownerAccount, error: accError } = await supabaseAdmin
            .from("owner_payment_accounts")
            .select("*")
            .eq("owner_id", equipment.owner_id)
            .eq("is_active", true)
            .maybeSingle();

        if (accError) throw accError;

        const chosenMethod = clean(req.body?.payment_method)
            ? String(req.body.payment_method).trim().toLowerCase()
            : ownerAccount?.preferred_method || "owner_qr";

        if (![...VALID_METHODS, "owner_qr", "cash"].includes(chosenMethod)) {
            return res.status(400).json({ message: "Invalid payment method" });
        }

        if (chosenMethod !== "cash") {
            if (!ownerAccount) {
                return res.status(400).json({
                    message:
                        "Equipment owner has not configured an active payment account yet"
                });
            }
            if (!ownerSupportsMethod(ownerAccount, chosenMethod)) {
                return res.status(400).json({
                    message: `Equipment owner has not configured ${chosenMethod.toUpperCase()} payment details`
                });
            }
        }

        const farmerReference = clean(req.body?.farmer_reference || req.body?.reference);
        const qrPayload = ownerAccount
            ? buildAgriShareQrPayload({
                  account: ownerAccount,
                  bookingId: booking.id,
                  amount: amountNpr
              })
            : null;

        const { data: existingPayment, error: existingPayError } = await supabaseAdmin
            .from("payments")
            .select("*")
            .eq("booking_id", booking.id)
            .order("created_at", { ascending: false })
            .limit(1)
            .maybeSingle();

        if (existingPayError) throw existingPayError;

        if (existingPayment?.status === "completed") {
            return res.status(409).json({
                message: "This booking has already been confirmed as paid"
            });
        }

        if (existingPayment?.status === "submitted") {
            return res.status(409).json({
                message:
                    "Payment has already been submitted for this booking and is awaiting owner confirmation."
            });
        }

        let payment;
        if (
            existingPayment &&
            ["awaiting_payment", "rejected", "failed"].includes(existingPayment.status)
        ) {
            // Conditional status update prevents concurrent duplicate submissions & notifications.
            const { data: updated, error: updateError } = await supabaseAdmin
                .from("payments")
                .update({
                    provider: chosenMethod,
                    farmer_reference: farmerReference,
                    qr_payload: qrPayload || existingPayment.qr_payload,
                    amount: amountNpr,
                    commission_amount: 0,
                    recipient_amount: amountNpr,
                    status: "submitted",
                    rejection_reason: null
                })
                .eq("id", existingPayment.id)
                .in("status", ["awaiting_payment", "rejected", "failed"])
                .select("*")
                .maybeSingle();

            if (updateError) {
                if (updateError.code === "23505") {
                    return res.status(409).json({
                        message:
                            "Payment has already been submitted for this booking and is awaiting owner confirmation."
                    });
                }
                throw updateError;
            }

            if (!updated) {
                return res.status(409).json({
                    message:
                        "Payment has already been submitted for this booking and is awaiting owner confirmation."
                });
            }

            payment = updated;
        } else {
            const { data: created, error: insertError } = await supabaseAdmin
                .from("payments")
                .insert({
                    booking_id: booking.id,
                    user_id: req.user.id,
                    owner_id: equipment.owner_id,
                    provider: chosenMethod,
                    farmer_reference: farmerReference,
                    qr_payload: qrPayload,
                    amount: amountNpr,
                    commission_amount: 0,
                    recipient_amount: amountNpr,
                    status: "submitted"
                })
                .select("*")
                .single();

            if (insertError) {
                if (insertError.code === "23505") {
                    return res.status(409).json({
                        message:
                            "Payment has already been submitted for this booking and is awaiting owner confirmation."
                    });
                }
                throw insertError;
            }
            payment = created;
        }

        await supabaseAdmin
            .from("bookings")
            .update({ payment_status: "pending" })
            .eq("id", booking.id);

        await supabaseAdmin.from("notifications").insert({
            user_id: equipment.owner_id,
            title: "Payment Confirmation Needed",
            message: `${req.user.name} marked Rs. ${amountNpr} as paid via ${chosenMethod.toUpperCase()} for ${equipment.name}${farmerReference ? ` (Ref: ${farmerReference})` : ""}. Please verify and confirm receipt.`,
            type: "payment",
            related_booking_id: booking.id
        });

        return res.status(200).json({
            message: "Payment submitted. Waiting for owner confirmation.",
            payment
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// OWNER CONFIRMS OR REJECTS RECEIVED DIRECT PAYMENT
// =============================================================================
const confirmOwnerPayment = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { paymentId } = req.params;
        if (!isUuid(paymentId)) {
            return res.status(400).json({ message: "Valid payment ID is required" });
        }

        const action = clean(req.body?.action)
            ? String(req.body.action).trim().toLowerCase()
            : "confirm";

        if (!["confirm", "reject"].includes(action)) {
            return res.status(400).json({
                message: "Action must be confirm or reject"
            });
        }

        const { data: payment, error: paymentError } = await supabaseAdmin
            .from("payments")
            .select("*")
            .eq("id", paymentId)
            .single();

        if (paymentError || !payment) {
            return res.status(404).json({ message: "Payment record not found" });
        }

        if (req.user.role !== "admin" && payment.owner_id !== req.user.id) {
            return res.status(403).json({
                message: "Only the equipment owner can confirm this payment"
            });
        }

        if (payment.status === "completed") {
            if (action === "reject") {
                return res.status(409).json({
                    message: "Completed payments cannot be rejected"
                });
            }
            return res.json({
                message: "Payment already confirmed",
                payment
            });
        }

        if (payment.status !== "submitted") {
            return res.status(400).json({
                message: `Only submitted payments awaiting confirmation can be ${action}ed (current status: ${payment.status})`
            });
        }

        const { data: booking } = await supabaseAdmin
            .from("bookings")
            .select("id, equipment_id, farmer_id, status, expires_at")
            .eq("id", payment.booking_id)
            .single();

        if (action === "confirm" && booking) {
            if (isBookingExpired(booking) || booking.status !== "confirmed") {
                return res.status(400).json({
                    message: `Cannot confirm payment for booking with status '${booking.status}'`
                });
            }
        }

        const { data: eq } = booking
            ? await supabaseAdmin
                  .from("equipment")
                  .select("name")
                  .eq("id", booking.equipment_id)
                  .single()
            : { data: null };

        if (action === "reject") {
            const reason = clean(req.body?.reason) || "Payment not received by owner";
            const { data: rejectedPayment, error: rejectError } = await supabaseAdmin
                .from("payments")
                .update({
                    status: "rejected",
                    rejection_reason: reason,
                    confirmed_by: req.user.id
                })
                .eq("id", payment.id)
                .eq("status", "submitted")
                .select("*")
                .maybeSingle();

            if (rejectError) throw rejectError;
            if (!rejectedPayment) {
                return res.status(409).json({
                    message: "Payment status was already updated"
                });
            }

            await supabaseAdmin
                .from("bookings")
                .update({ payment_status: "failed" })
                .eq("id", payment.booking_id);

            await supabaseAdmin.from("notifications").insert({
                user_id: payment.user_id,
                title: "Payment Not Confirmed",
                message: `Owner could not confirm your Rs. ${payment.amount} payment for ${eq?.name || "equipment"}: ${reason}.`,
                type: "payment",
                related_booking_id: payment.booking_id
            });

            return res.json({
                message: "Payment marked as rejected",
                payment: rejectedPayment
            });
        }

        const { data: confirmedPayment, error: confirmError } = await supabaseAdmin
            .from("payments")
            .update({
                status: "completed",
                confirmed_by: req.user.id,
                verified_at: new Date().toISOString(),
                rejection_reason: null
            })
            .eq("id", payment.id)
            .eq("status", "submitted")
            .select("*")
            .maybeSingle();

        if (confirmError) throw confirmError;
        if (!confirmedPayment) {
            return res.status(409).json({
                message: "Payment status was already updated"
            });
        }

        await supabaseAdmin
            .from("bookings")
            .update({ payment_status: "paid" })
            .eq("id", payment.booking_id);

        await supabaseAdmin.from("notifications").insert({
            user_id: payment.user_id,
            title: "Payment Confirmed",
            message: `${req.user.name} confirmed receipt of Rs. ${payment.amount} for ${eq?.name || "equipment"}.`,
            type: "payment",
            related_booking_id: payment.booking_id
        });

        return res.json({
            message: "Payment confirmed successfully",
            payment: confirmedPayment
        });
    } catch (error) {
        return next(error);
    }
};

// =============================================================================
// GET MY PAYMENTS (FARMER OR OWNER)
// =============================================================================
const getMyPayments = async (req, res, next) => {
    try {
        ensureSupabaseConfigured();

        const { data: rows, error } = await supabaseAdmin
            .from("payments")
            .select("*")
            .or(`user_id.eq.${req.user.id},owner_id.eq.${req.user.id}`)
            .order("created_at", { ascending: false });

        if (error) throw error;
        const payments = rows || [];
        if (payments.length === 0) {
            return res.json([]);
        }

        const bookingIds = [...new Set(payments.map((p) => p.booking_id).filter(Boolean))];
        const profileIds = [
            ...new Set(
                payments
                    .flatMap((p) => [p.user_id, p.owner_id])
                    .filter(Boolean)
            )
        ];

        const [bookingsRes, profilesRes] = await Promise.all([
            bookingIds.length
                ? supabaseAdmin
                      .from("bookings")
                      .select("id, equipment_id, status, rental_type, start_at, end_at")
                      .in("id", bookingIds)
                : { data: [], error: null },
            profileIds.length
                ? supabaseAdmin
                      .from("profiles")
                      .select("id, name")
                      .in("id", profileIds)
                : { data: [], error: null }
        ]);

        if (bookingsRes.error) throw bookingsRes.error;
        if (profilesRes.error) throw profilesRes.error;

        const eqIds = [
            ...new Set((bookingsRes.data || []).map((b) => b.equipment_id).filter(Boolean))
        ];
        const eqRes = eqIds.length
            ? await supabaseAdmin
                  .from("equipment")
                  .select("id, name, type")
                  .in("id", eqIds)
            : { data: [], error: null };

        if (eqRes.error) throw eqRes.error;

        const bookingMap = new Map((bookingsRes.data || []).map((b) => [b.id, b]));
        const eqMap = new Map((eqRes.data || []).map((e) => [e.id, e]));
        const profileMap = new Map((profilesRes.data || []).map((u) => [u.id, u.name]));

        const enriched = payments.map((p) => {
            const booking = bookingMap.get(p.booking_id);
            const eq = booking ? eqMap.get(booking.equipment_id) : null;
            const isFarmer = p.user_id === req.user.id;
            const counterpartyId = isFarmer ? p.owner_id : p.user_id;

            return {
                ...p,
                equipment_name: eq?.name || "Equipment",
                equipment_type: eq?.type || "",
                booking_status: booking?.status || null,
                rental_type: booking?.rental_type || null,
                start_at: booking?.start_at || null,
                end_at: booking?.end_at || null,
                counterparty_name: profileMap.get(counterpartyId) || (isFarmer ? "Owner" : "Farmer"),
                direction: isFarmer ? "outgoing" : "incoming"
            };
        });

        return res.json(enriched);
    } catch (error) {
        return next(error);
    }
};

module.exports = {
    getOwnerPaymentDetails,
    upsertOwnerPaymentDetails,
    getBookingPaymentQr,
    submitBookingPayment,
    confirmOwnerPayment,
    getMyPayments,
    validateOwnerPaymentInput,
    buildAgriShareQrPayload
};
