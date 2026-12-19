// Lightweight in-memory sliding-window rate limiter for auth & sensitive routes.
const createRateLimiter = ({
    windowMs = 15 * 60 * 1000,
    maxRequests = 20,
    message = "Too many requests. Please try again later."
} = {}) => {
    const hits = new Map();

    return (req, res, next) => {
        const key = `${req.ip || "unknown"}:${req.baseUrl}${req.path}`;
        const now = Date.now();
        const cutoff = now - windowMs;

        const timestamps = (hits.get(key) || []).filter((ts) => ts > cutoff);

        if (timestamps.length >= maxRequests) {
            const retryAfterSeconds = Math.max(
                1,
                Math.ceil((timestamps[0] + windowMs - now) / 1000)
            );
            res.setHeader("Retry-After", String(retryAfterSeconds));
            return res.status(429).json({ message });
        }

        timestamps.push(now);
        hits.set(key, timestamps);

        // Opportunistic cleanup so stale keys do not accumulate unboundedly.
        if (hits.size > 5000) {
            for (const [entryKey, entryTimes] of hits.entries()) {
                if (entryTimes.every((ts) => ts <= cutoff)) {
                    hits.delete(entryKey);
                }
            }
        }

        return next();
    };
};

module.exports = { createRateLimiter };
