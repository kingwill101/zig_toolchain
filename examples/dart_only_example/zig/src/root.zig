export fn zig_add(a: i32, b: i32) i32 {
    return a + b;
}

export var zig_counter: i32 = 0;

const Address = extern struct {
    zip_code: i32,
    house_number: i32,
};

const Person = extern struct {
    name: [*:0]const u8,
    age: i32,
    address: Address,
};

const Point = extern struct {
    x: f32,
    y: f32,
};

const NumberValue = extern union {
    as_int: i32,
    as_float: f32,
};

const ByteWindow = extern struct {
    data: [*]const u8,
    len: usize,
};

const Color = enum(c_int) {
    red = 1,
    green = 2,
    blue = 3,
};

export fn create_person(
    name: [*:0]const u8,
    age: i32,
    house_number: i32,
    zip_code: i32,
) Person {
    return Person{
        .name = name,
        .age = age,
        .address = Address{
            .zip_code = zip_code,
            .house_number = house_number,
        },
    };
}

export fn make_point(x: f32, y: f32) Point {
    return Point{
        .x = x,
        .y = y,
    };
}

export fn translate_point(point: Point, dx: f32, dy: f32) Point {
    return Point{
        .x = point.x + dx,
        .y = point.y + dy,
    };
}

export fn make_int_value(value: i32) NumberValue {
    return NumberValue{ .as_int = value };
}

export fn make_float_value(value: f32) NumberValue {
    return NumberValue{ .as_float = value };
}

export fn make_byte_window(data: [*]const u8, len: usize) ByteWindow {
    return ByteWindow{
        .data = data,
        .len = len,
    };
}

export fn favorite_color() Color {
    return .green;
}

export fn next_color(color: Color) Color {
    return switch (color) {
        .red => .green,
        .green => .blue,
        .blue => .red,
    };
}

export fn reset_counter() void {
    zig_counter = 0;
}

export fn increment_counter(by: i32) i32 {
    zig_counter += by;
    return zig_counter;
}
