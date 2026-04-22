pub const PointMath = struct {
    x: f32,
    y: f32,
};

pub fn translate(x: f32, y: f32, dx: f32, dy: f32) PointMath {
    return .{
        .x = x + dx,
        .y = y + dy,
    };
}

pub fn area(width: f32, height: f32) f32 {
    return @abs(width * height);
}

pub fn contains(
    origin_x: f32,
    origin_y: f32,
    width: f32,
    height: f32,
    point_x: f32,
    point_y: f32,
) bool {
    const min_x = @min(origin_x, origin_x + width);
    const max_x = @max(origin_x, origin_x + width);
    const min_y = @min(origin_y, origin_y + height);
    const max_y = @max(origin_y, origin_y + height);

    return point_x >= min_x and
        point_x <= max_x and
        point_y >= min_y and
        point_y <= max_y;
}
