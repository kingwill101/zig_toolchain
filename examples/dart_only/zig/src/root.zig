const geometry = @import("geometry.zig");
const math_ops = @import("math_ops.zig");
const palette = @import("palette.zig");
const text_utils = @import("text_utils.zig");

// The binding generator currently discovers exported ABI declarations from the
// root source file. Keep the C-facing surface here and push richer Zig
// implementation details into helper modules.

export var zig_counter: i32 = 0;
export var current_color: Color = .green;

var high_water_mark: i32 = 0;
var current_band: TemperatureBand = .warm;

const Address = extern struct {
    zip_code: i32,
    house_number: i32,
};

const Point = extern struct {
    x: f32,
    y: f32,
};

const Rectangle = extern struct {
    origin: Point,
    width: f32,
    height: f32,
    highlighted: bool,
};

const NumberValue = extern union {
    as_int: i32,
    as_float: f32,
    as_u64: u64,
};

const ByteWindow = extern struct {
    data: [*]const u8,
    len: usize,
    is_ascii: bool,
};

const Color = enum(c_int) {
    red = 1,
    green = 2,
    blue = 3,
    amber = 4,
};

const TemperatureBand = enum(i16) {
    freezing = -20,
    cold = -5,
    warm = 15,
    hot = 35,
};

const PaletteEntry = extern struct {
    primary: Color,
    accent: Color,
    band: TemperatureBand,
    visible: bool,
};

const Person = extern struct {
    name: [*:0]const u8,
    age: i32,
    address: Address,
    favorite_color: Color,
    name_len: usize,
};

const StatsSnapshot = extern struct {
    current_count: i32,
    high_water_mark: i32,
    active_color: Color,
    last_band: TemperatureBand,
    has_bytes: bool,
    last_window_len: usize,
};

fn colorFromInt(value: c_int) Color {
    return @enumFromInt(value);
}

fn bandFromInt(value: i16) TemperatureBand {
    return @enumFromInt(value);
}

export fn zig_add(a: i32, b: i32) i32 {
    return math_ops.add(i32, a, b);
}

export fn create_person(
    name: [*:0]const u8,
    age: i32,
    house_number: i32,
    zip_code: i32,
    favorite: Color,
) Person {
    return Person{
        .name = name,
        .age = age,
        .address = Address{
            .zip_code = zip_code,
            .house_number = house_number,
        },
        .favorite_color = favorite,
        .name_len = text_utils.zStringLength(name),
    };
}

export fn celebrate_birthday(person: Person) Person {
    var updated = person;
    updated.age = math_ops.add(i32, updated.age, 1);
    return updated;
}

export fn is_ascii_person_name(person: Person) bool {
    return text_utils.isAsciiZ(person.name);
}

export fn make_point(x: f32, y: f32) Point {
    return Point{
        .x = x,
        .y = y,
    };
}

export fn translate_point(point: Point, dx: f32, dy: f32) Point {
    const moved = geometry.translate(point.x, point.y, dx, dy);
    return Point{
        .x = moved.x,
        .y = moved.y,
    };
}

export fn make_rectangle(
    origin: Point,
    width: f32,
    height: f32,
    highlighted: bool,
) Rectangle {
    return Rectangle{
        .origin = origin,
        .width = width,
        .height = height,
        .highlighted = highlighted,
    };
}

export fn rectangle_area(rect: Rectangle) f32 {
    return geometry.area(rect.width, rect.height);
}

export fn rectangle_contains(rect: Rectangle, point: Point) bool {
    return geometry.contains(
        rect.origin.x,
        rect.origin.y,
        rect.width,
        rect.height,
        point.x,
        point.y,
    );
}

export fn make_int_value(value: i32) NumberValue {
    return NumberValue{ .as_int = value };
}

export fn make_float_value(value: f32) NumberValue {
    return NumberValue{ .as_float = value };
}

export fn make_large_value(value: u64) NumberValue {
    return NumberValue{ .as_u64 = value };
}

export fn make_byte_window(data: [*]const u8, len: usize) ByteWindow {
    return ByteWindow{
        .data = data,
        .len = len,
        .is_ascii = text_utils.isAsciiRange(data, len),
    };
}

export fn favorite_color() Color {
    return current_color;
}

export fn next_color(color: Color) Color {
    return colorFromInt(palette.nextColor(@intFromEnum(color)));
}

export fn cycle_current_color() Color {
    current_color = next_color(current_color);
    return current_color;
}

export fn classify_temperature(celsius: i16) TemperatureBand {
    current_band = bandFromInt(palette.bandForTemperature(celsius));
    return current_band;
}

export fn build_palette(
    primary: Color,
    visible: bool,
    celsius: i16,
) PaletteEntry {
    return PaletteEntry{
        .primary = primary,
        .accent = colorFromInt(palette.accentFor(@intFromEnum(primary))),
        .band = bandFromInt(palette.bandForTemperature(celsius)),
        .visible = visible,
    };
}

export fn repaint_palette(
    entry: PaletteEntry,
    primary: Color,
) PaletteEntry {
    return PaletteEntry{
        .primary = primary,
        .accent = colorFromInt(palette.accentFor(@intFromEnum(primary))),
        .band = entry.band,
        .visible = entry.visible,
    };
}

export fn reset_counter() void {
    zig_counter = 0;
    high_water_mark = 0;
}

export fn increment_counter(by: i32) i32 {
    zig_counter = math_ops.add(i32, zig_counter, by);
    high_water_mark = math_ops.maxI32(high_water_mark, zig_counter);
    return zig_counter;
}

export fn snapshot_stats(window: ByteWindow) StatsSnapshot {
    return StatsSnapshot{
        .current_count = zig_counter,
        .high_water_mark = high_water_mark,
        .active_color = current_color,
        .last_band = current_band,
        .has_bytes = window.len != 0,
        .last_window_len = window.len,
    };
}
