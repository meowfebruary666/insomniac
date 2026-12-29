//! What the computer is playing, as the heights of bars. The sound is only measured, never kept or sent anywhere.
//! The players are other websites' pages, so the app cannot look inside them and listens to the speakers instead.
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};

pub const BANDS: usize = 64;
const SIZE: usize = 2048;

/// The newest samples and when they came.
static HEARD: Mutex<Option<(Vec<f32>, f32, Instant)>> = Mutex::new(None);
static STARTED: AtomicBool = AtomicBool::new(false);
static WANTED: AtomicBool = AtomicBool::new(false);

/// Listens for as long as something on the screen shows it.
pub fn want(on: bool) {
    WANTED.store(on, Ordering::Relaxed);
    if on && !STARTED.swap(true, Ordering::Relaxed) {
        _ = std::thread::Builder::new().name("sound".into()).spawn(|| {
            // No speakers, or somebody else has them: the bars then move by themselves.
            _ = std::panic::catch_unwind(listen);
            STARTED.store(false, Ordering::Relaxed);
        });
    }
}
#[cfg_attr(not(windows), allow(dead_code))]
fn take(samples: impl Iterator<Item = f32>, rate: f32) {
    if let Ok(mut heard) = HEARD.lock() {
        let (mut all, ..) = heard.take().unwrap_or((vec![], rate, Instant::now()));
        all.extend(samples);
        let over = all.len().saturating_sub(SIZE);
        all.drain(..over);
        *heard = Some((all, rate, Instant::now()));
    }
}

#[cfg(windows)]
fn listen() {
    use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
    let open = || {
        let speakers = cpal::default_host().default_output_device()?;
        let config = speakers.default_output_config().ok()?;
        let (channels, rate) = (config.channels().max(1) as usize, config.sample_rate().0 as f32);
        // Asking the speakers for a recording gives what they play.
        let broken = |_| {};
        let mean = move |all: &[f32]| all.iter().sum::<f32>() / channels as f32;
        let stream = match config.sample_format() {
            cpal::SampleFormat::F32 => speakers.build_input_stream(&config.config(), move |d: &[f32], _: &_| take(d.chunks(channels).map(mean), rate), broken, None),
            cpal::SampleFormat::I16 => speakers.build_input_stream(&config.config(), move |d: &[i16], _: &_| take(d.chunks(channels).map(|c| c.iter().map(|s| *s as f32 / 32768.0).sum::<f32>() / channels as f32), rate), broken, None),
            _ => return None,
        };
        let stream = stream.ok()?;
        stream.play().ok()?;
        Some(stream)
    };
    // Headphones may be plugged in meanwhile, so it starts afresh now and then.
    while WANTED.load(Ordering::Relaxed) {
        let stream = open();
        for _ in 0..40 {
            std::thread::sleep(Duration::from_millis(500));
            if !WANTED.load(Ordering::Relaxed) {
                break;
            }
        }
        drop(stream);
    }
}
#[cfg(not(windows))]
fn listen() {
    std::thread::sleep(Duration::from_secs(1));
}

/// Nothing when nothing was heard lately, or only silence.
pub fn bars() -> Option<[f32; BANDS]> {
    let (samples, rate, when) = HEARD.lock().ok()?.clone()?;
    if samples.len() < SIZE || when.elapsed() > Duration::from_millis(400) || samples.iter().all(|s| s.abs() < 1e-5) {
        return None;
    }
    Some(measure(&samples, rate))
}
fn measure(samples: &[f32], rate: f32) -> [f32; BANDS] {
    let mut real: Vec<f32> = samples.iter().enumerate().map(|(n, s)| s * (0.5 - 0.5 * (std::f32::consts::TAU * n as f32 / SIZE as f32).cos())).collect();
    let mut other = vec![0.0; SIZE];
    transform(&mut real, &mut other);
    let loud = |bin: usize| (real[bin] * real[bin] + other[bin] * other[bin]).sqrt() / SIZE as f32 * 4.0;
    let bin = |hertz: f32| (hertz * SIZE as f32 / rate) as usize;
    // Every bar covers the same step in pitch, the way ears hear it.
    let edge = |n: usize| 45.0 * (13000.0_f32 / 45.0).powf(n as f32 / BANDS as f32);
    std::array::from_fn(|n| {
        let from = bin(edge(n)).max(1);
        let to = bin(edge(n + 1)).max(from + 1).min(SIZE / 2);
        let most = (from..to).map(loud).fold(0.0, f32::max);
        // High notes are quieter, but look just as important.
        let decibels = 20.0 * most.max(1e-6).log10() + n as f32 * 0.28;
        ((decibels + 62.0) / 58.0).clamp(0.0, 1.0)
    })
}
/// A fast Fourier transform, in place.
fn transform(real: &mut [f32], other: &mut [f32]) {
    let n = real.len();
    let bits = n.trailing_zeros();
    for i in 0..n {
        let j = i.reverse_bits() >> (usize::BITS - bits);
        if i < j {
            real.swap(i, j);
            other.swap(i, j);
        }
    }
    let mut size = 2;
    while size <= n {
        let step = -std::f32::consts::TAU / size as f32;
        for start in (0..n).step_by(size) {
            for k in 0..size / 2 {
                let (sin, cos) = (step * k as f32).sin_cos();
                let (a, b) = (start + k, start + k + size / 2);
                let (r, i) = (real[b] * cos - other[b] * sin, real[b] * sin + other[b] * cos);
                (real[b], other[b]) = (real[a] - r, other[a] - i);
                (real[a], other[a]) = (real[a] + r, other[a] + i);
            }
        }
        size *= 2;
    }
}

#[test]
fn a_note_lifts_its_own_bar() {
    let tone = |hertz: f32| -> Vec<f32> { (0..SIZE).map(|n| (std::f32::consts::TAU * hertz * n as f32 / 48000.0).sin() * 0.5).collect() };
    let highest = |all: [f32; BANDS]| all.iter().enumerate().max_by(|a, b| a.1.total_cmp(b.1)).unwrap().0;
    let (low, high) = (highest(measure(&tone(110.0), 48000.0)), highest(measure(&tone(5000.0), 48000.0)));
    assert!(low < 16 && high > 48, "{low} {high}");
    assert!(measure(&vec![0.0; SIZE], 48000.0).iter().all(|b| *b == 0.0));
}
