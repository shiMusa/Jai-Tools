

Vec2d :: Vec2T(float64);
vec2d :: #bake_arguments vec2t(T=float64);

Vec2T :: struct(T: Type) {
	x: T;
	y: T;
	#overlay (x) width: T;
	#overlay (y) height: T;
}
vec2t :: (x: $X, y: $Y, $T: Type) -> Vec2T(T) {
	return .{cast(T)x, cast(T)y};
}


operator - :: (a: Vec2T($T)) -> Vec2T(T) {
	return .{-a.x, -a.y};
}

operator + :: (a: Vec2T($T), b: Vec2T(T)) -> Vec2T(T) {
	return .{a.x + b.x, a.y + b.y};
}
operator - :: (a: Vec2T($T), b: Vec2T(T)) -> Vec2T(T) {
	return .{a.x - b.x, a.y - b.y};
} 
operator * :: (a: Vec2T($T), b: Vec2T(T)) -> Vec2T(T) {
	return .{a.x * b.x, a.y * b.y};
}
operator / :: (a: Vec2T($T), b: Vec2T(T)) -> Vec2T(T) {
	return .{a.x / b.x, a.y / b.y};
}

operator * :: (a: Vec2T($T), b: $B) -> Vec2T(T) #symmetric {
	return .{a.x * cast(T)b, a.y * cast(T)b};
}
operator / :: (a: Vec2T($T), b: $B) -> Vec2T(T) #symmetric {
	return .{a.x / cast(T)b, a.y / cast(T)b};
}



norm_1 :: inline (v: Vec2T($T)) -> T {
    return abs(v.x) + abs(v.y);
}
norm_2 :: inline (v: Vec2T($T)) -> T {
    return sqrt(v.x*v.x + v.y*v.y);
}
norm_l :: (v: Vec2T($T), $$l: T) -> T {
    #if is_constant(l) {
        powl :: #bake_arguments pow(power=l);
        sqrtl :: #bake_arguments pow(power=1.0/l);
        return sqrtl(powl(abs(v.x)) + powl(abs(v.y)));
    } else {
        return pow(pow(abs(v.x), l) + pow(abs(v.y), l), 1.0/l);
    }
}