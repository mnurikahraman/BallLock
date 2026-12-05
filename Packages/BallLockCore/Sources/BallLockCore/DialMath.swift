import Foundation

/// Dial geometry. Angle 0 points straight up; positive angles run clockwise
/// (screen coordinates, y grows downward).
public enum DialMath {
    public static let tau = 2 * Double.pi

    /// Wraps any angle into `[-π, π)`.
    public static func wrap(_ angle: Double) -> Double {
        var x = (angle + .pi).truncatingRemainder(dividingBy: tau)
        if x < 0 { x += tau }
        return x - .pi
    }

    /// Point on the unit dial for `angle`, in screen orientation.
    public static func dialPoint(_ angle: Double) -> (x: Double, y: Double) {
        (sin(angle), -cos(angle))
    }
}
