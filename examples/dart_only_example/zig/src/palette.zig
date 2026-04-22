pub fn nextColor(value: c_int) c_int {
    return switch (value) {
        1 => 2,
        2 => 3,
        3 => 4,
        4 => 1,
        else => 1,
    };
}

pub fn accentFor(value: c_int) c_int {
    return switch (value) {
        1 => 3,
        2 => 4,
        3 => 2,
        4 => 1,
        else => 2,
    };
}

pub fn bandForTemperature(celsius: i16) i16 {
    if (celsius <= -10) {
        return -20;
    }

    if (celsius < 10) {
        return -5;
    }

    if (celsius < 30) {
        return 15;
    }

    return 35;
}
