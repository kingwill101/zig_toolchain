pub fn nextColor(value: c_int) c_int {
    return switch (value) {
        1 => 2,
        2 => 3,
        3 => 1,
        else => 1,
    };
}
