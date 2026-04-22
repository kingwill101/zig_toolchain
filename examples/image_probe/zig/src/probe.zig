const abi = @import("abi.zig");
const bytes = @import("bytes.zig");
const gif = @import("formats/gif.zig");
const jpeg = @import("formats/jpeg.zig");
const png = @import("formats/png.zig");
const webp = @import("formats/webp.zig");

pub fn probeImage(data: [*]const u8, len: usize) abi.ProbeResult {
    if (len == 0) {
        return abi.pendingResult(.unknown, 0);
    }

    const input = data[0..len];

    if (bytes.hasPrefix(input, png.signature[0..])) {
        return png.probe(input);
    }

    if (gif.looksLikeGif(input)) {
        return gif.probe(input);
    }

    if (jpeg.looksLikeJpeg(input)) {
        return jpeg.probe(input);
    }

    if (webp.looksLikeWebp(input)) {
        return webp.probe(input);
    }

    if (input.len < 12) {
        return abi.pendingResult(.unknown, input.len);
    }

    return abi.unsupportedResult(input.len);
}
