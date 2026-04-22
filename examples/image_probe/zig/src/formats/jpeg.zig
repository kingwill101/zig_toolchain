const abi = @import("../abi.zig");
const bytes = @import("../bytes.zig");

pub fn looksLikeJpeg(input: []const u8) bool {
    return input.len >= 2 and input[0] == 0xFF and input[1] == 0xD8;
}

pub fn probe(input: []const u8) abi.ProbeResult {
    if (input.len < 4) {
        return abi.pendingResult(.jpeg, input.len);
    }

    if (!looksLikeJpeg(input)) {
        return abi.unsupportedResult(input.len);
    }

    var offset: usize = 2;
    while (offset + 1 < input.len) {
        if (input[offset] != 0xFF) {
            offset += 1;
            continue;
        }

        while (offset < input.len and input[offset] == 0xFF) : (offset += 1) {}
        if (offset >= input.len) {
            break;
        }

        const marker = input[offset];
        offset += 1;

        if (marker == 0xD9) {
            return abi.malformedResult(.jpeg, offset);
        }

        if (marker == 0x00 or marker == 0x01 or
            (marker >= 0xD0 and marker <= 0xD7))
        {
            continue;
        }

        if (offset + 2 > input.len) {
            return abi.pendingResult(.jpeg, input.len);
        }

        const segment_length = bytes.readU16Be(input, offset);
        if (segment_length < 2) {
            return abi.malformedResult(.jpeg, offset + 2);
        }

        const segment_end = offset + segment_length;
        if (segment_end > input.len) {
            return abi.pendingResult(.jpeg, input.len);
        }

        if (isSofMarker(marker)) {
            if (segment_length < 8) {
                return abi.malformedResult(.jpeg, segment_end);
            }

            const precision = input[offset + 2];
            const height = bytes.readU16Be(input, offset + 3);
            const width = bytes.readU16Be(input, offset + 5);
            if (width == 0 or height == 0) {
                return abi.malformedResult(.jpeg, segment_end);
            }

            return abi.successResult(
                .jpeg,
                width,
                height,
                precision,
                false,
                false,
                1,
                segment_end,
            );
        }

        offset = segment_end;
    }

    return abi.pendingResult(.jpeg, input.len);
}

fn isSofMarker(marker: u8) bool {
    return switch (marker) {
        0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF => true,
        else => false,
    };
}
