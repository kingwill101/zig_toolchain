/// Directional classification for a sampled signal window.
pub const Trend = enum(c_int) {
    /// The window trends downward overall.
    falling = -1,
    /// The window is approximately flat.
    flat = 0,
    /// The window trends upward overall.
    rising = 1,
    /// The window changes direction repeatedly.
    volatile_signal = 2,
};

/// Borrowed view over a signal buffer.
pub const SampleWindow = extern struct {
    /// Pointer to the first sample.
    data: [*]const f32,
    /// Number of readable samples.
    len: usize,
    /// Sampling rate used to capture the window.
    sample_rate_hz: f32,
};

/// Aggregate metrics for a sampled signal window.
pub const StatsSummary = extern struct {
    /// Number of samples included in the summary.
    count: u32,
    /// Minimum sample value.
    min: f32,
    /// Maximum sample value.
    max: f32,
    /// Arithmetic mean of the samples.
    mean: f32,
    /// Root-mean-square amplitude.
    rms: f32,
    /// Overall window trend.
    trend: Trend,
    /// Whether any sample exceeded the active clip threshold.
    clipped: bool,
};
