const {
    supabaseAdmin,
    ensureSupabaseConfigured
} = require("../config/supabase");
const { isUuid, clean } = require("../utils/validation");

const VALID_METHODS = ["khalti", "esewa", "bank", "fonepay"];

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

        if (booking.status === "cancelled") {
            return res.status(400).json({
                message: "Cancelled bookings cannot be paid"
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

        const amountNpr = Number(booking.total_price);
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

            if (createPayError) throw createPayError;
            payment = createdPayment;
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

        if (booking.status === "cancelled") {
            return res.status(400).json({
                message: "Cancelled bookings cannot be paid"
            });
        }

        if (booking.payment_status === "paid") {
            return res.status(409).json({
                message: "This booking has already been confirmed as paid"
            });
        }

        const { data: equipment, error: eqError } = await supabaseAdmin
            .from("equipment")
            .select("id, name, owner_id")
            .eq("id", booking.equipment_id)
            .single();

        if (eqError || !equipment) {
            return res.status(404).json({ message: "Equipment not found" });
        }

        const { data: ownerAccount } = await supabaseAdmin
            .from("owner_payment_accounts")
            .select("*")
            .eq("owner_id", equipment.owner_id)
            .eq("is_active", true)
            .maybeSingle();

        const chosenMethod = clean(req.body?.payment_method)
            ? String(req.body.payment_method).trim().toLowerCase()
            : ownerAccount?.preferred_method || "owner_qr";

        if (![...VALID_METHODS, "owner_qr", "cash"].includes(chosenMethod)) {
            return res.status(400).json({ message: "Invalid payment method" });
        }

        const farmerReference = clean(req.body?.farmer_reference || req.body?.reference);
        const amountNpr = Number(booking.total_price);
        const qrPayload = ownerAccount
            ? buildAgriShareQrPayload({
                  account: ownerAccount,
                  bookingId: booking.id,
                  amount: amountNpr
              })
            : null;

        const { data: existingPayment } = await supabaseAdmin
            .from("payments")
            .select("*")
            .eq("booking_id", booking.id)
            .order("created_at", { ascending: false })
            .limit(1)
            .maybeSingle();

        let payment;
        if (existingPayment && existingPayment.status !== "completed") {
            const { data: updated, error: updateError } = await supabaseAdmin
                .from("payments")
                .update({
                    provider: chosenMethod,
                    farmer_reference: farmerReference,
                    qr_payload: qrPayload || existingPayment.qr_payload,
                    status: "submitted",
                    rejection_reason: null
                })
                .eq("id", existingPayment.id)
                .select("*")
                .single();

            if (updateError) throw updateError;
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

            if (insertError) throw insertError;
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
            return res.json({
                message: "Payment already confirmed",
                payment
            });
        }

        const { data: booking } = await supabaseAdmin
            .from("bookings")
            .select("id, equipment_id, farmer_id")
            .eq("id", payment.booking_id)
            .single();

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
                .select("*")
                .single();

            if (rejectError) throw rejectError;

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
            .select("*")
            .single();

        if (confirmError) throw confirmError;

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

        const { data, error } = await supabaseAdmin
            .from("payments")
            .select("*")
            .or(`user_id.eq.${req.user.id},owner_id.eq.${req.user.id}`)
            .order("created_at", { ascending: false });

        if (error) throw error;
        return res.json(data || []);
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
