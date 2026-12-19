const UUID_REGEX =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const NAME_REGEX = /^\p{L}+(?:[ '\-]\p{L}+)*$/u;
const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const NEPALI_PHONE_REGEX = /^9[678]\d{8}$/;
const STRONG_PASSWORD_REGEX =
    /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9\s])\S{8,}$/;

const isUuid = (value) =>
    typeof value === "string" && UUID_REGEX.test(value.trim());

const clean = (value) => {
    if (value === undefined || value === null || String(value).trim() === "") {
        return null;
    }
    return typeof value === "string" ? value.trim() : value;
};

const cleanYear = (value) => {
    const year = clean(value);
    if (year === null) return null;

    const number = Number(year);
    const maxYear = new Date().getFullYear() + 1;

    if (!Number.isInteger(number) || number < 1900 || number > maxYear) {
        return undefined;
    }

    return number;
};

const cleanCoordinate = (value, min, max) => {
    const cleaned = clean(value);
    if (cleaned === null) return null;

    const num = Number(cleaned);
    if (!Number.isFinite(num) || num < min || num > max) {
        return undefined;
    }
    return num;
};

const normalizeEquipmentRentalType = (value) => {
    if (value === undefined || value === null || String(value).trim() === "") {
        return "both";
    }

    const normalized = String(value).trim().toLowerCase();
    const map = {
        hourly: "hourly",
        "hourly only": "hourly",
        daily: "daily",
        "per day only": "daily",
        both: "both"
    };

    return map[normalized] || null;
};

const validateRentalPricing = (rentalType, rawHourPrice, rawDayPrice) => {
    const parsedHour =
        rawHourPrice === undefined || rawHourPrice === null || String(rawHourPrice).trim() === ""
            ? 0
            : Number(rawHourPrice);
    const parsedDay =
        rawDayPrice === undefined || rawDayPrice === null || String(rawDayPrice).trim() === ""
            ? 0
            : Number(rawDayPrice);

    if (!Number.isFinite(parsedHour) || parsedHour < 0) {
        return { error: "Price per hour must be a valid non-negative number" };
    }
    if (!Number.isFinite(parsedDay) || parsedDay < 0) {
        return { error: "Price per day must be a valid non-negative number" };
    }

    if ((rentalType === "hourly" || rentalType === "both") && parsedHour <= 0) {
        return { error: "Price per hour must be greater than 0" };
    }
    if ((rentalType === "daily" || rentalType === "both") && parsedDay <= 0) {
        return { error: "Price per day must be greater than 0" };
    }

    return {
        pricePerHour: rentalType === "daily" ? 0 : parsedHour,
        pricePerDay: rentalType === "hourly" ? 0 : parsedDay
    };
};

// Strips characters that break PostgREST `.or()` filter syntax.
const escapePostgrestSearch = (value) =>
    String(value || "")
        .trim()
        .replace(/[%_,()\\]/g, " ")
        .replace(/\s+/g, " ")
        .trim();

const parseBooleanFlag = (value, defaultValue = true) => {
    if (value === undefined || value === null || value === "") {
        return defaultValue;
    }
    if (typeof value === "boolean") return value;
    const normalized = String(value).trim().toLowerCase();
    if (["true", "1", "available", "yes"].includes(normalized)) return true;
    if (["false", "0", "unavailable", "no"].includes(normalized)) return false;
    return null;
};

module.exports = {
    NAME_REGEX,
    EMAIL_REGEX,
    NEPALI_PHONE_REGEX,
    STRONG_PASSWORD_REGEX,
    isUuid,
    clean,
    cleanYear,
    cleanCoordinate,
    normalizeEquipmentRentalType,
    validateRentalPricing,
    escapePostgrestSearch,
    parseBooleanFlag
};
