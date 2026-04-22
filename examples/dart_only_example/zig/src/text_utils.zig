pub fn zStringLength(text: [*:0]const u8) usize {
    var index: usize = 0;

    while (text[index] != 0) : (index += 1) {}

    return index;
}

pub fn isAsciiZ(text: [*:0]const u8) bool {
    var index: usize = 0;

    while (text[index] != 0) : (index += 1) {
        if (text[index] > 0x7f) {
            return false;
        }
    }

    return true;
}

pub fn isAsciiRange(data: [*]const u8, len: usize) bool {
    var index: usize = 0;

    while (index < len) : (index += 1) {
        if (data[index] > 0x7f) {
            return false;
        }
    }

    return true;
}
