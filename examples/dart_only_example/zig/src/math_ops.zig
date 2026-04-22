pub fn add(comptime T: type, a: T, b: T) T {
    return a + b;
}

pub fn maxI32(a: i32, b: i32) i32 {
    return if (a > b) a else b;
}
