pub fn isAscii(data: [*]const u8, len: usize) bool {
    var index: usize = 0;

    while (index < len) : (index += 1) {
        if (data[index] > 0x7f) {
            return false;
        }
    }

    return true;
}
