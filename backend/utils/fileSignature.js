// Validates uploaded file buffers using magic bytes rather than trusting HTTP headers.

const isJpeg = (buf) =>
    buf && buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff;

const isPng = (buf) =>
    buf &&
    buf.length >= 8 &&
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47 &&
    buf[4] === 0x0d &&
    buf[5] === 0x0a &&
    buf[6] === 0x1a &&
    buf[7] === 0x0a;

const isWebp = (buf) =>
    buf &&
    buf.length >= 12 &&
    buf.subarray(0, 4).toString("ascii") === "RIFF" &&
    buf.subarray(8, 12).toString("ascii") === "WEBP";

const isPdf = (buf) =>
    buf && buf.length >= 5 && buf.subarray(0, 5).toString("ascii") === "%PDF-";

const detectAllowedImageType = (buffer) => {
    if (isJpeg(buffer)) return { mime: "image/jpeg", ext: ".jpg" };
    if (isPng(buffer)) return { mime: "image/png", ext: ".png" };
    if (isWebp(buffer)) return { mime: "image/webp", ext: ".webp" };
    return null;
};

const detectAllowedDocumentType = (buffer) => {
    const img = detectAllowedImageType(buffer);
    if (img) return img;
    if (isPdf(buffer)) return { mime: "application/pdf", ext: ".pdf" };
    return null;
};

module.exports = {
    detectAllowedImageType,
    detectAllowedDocumentType
};
