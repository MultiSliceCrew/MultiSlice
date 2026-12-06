mod atlas;
mod image;
mod pack;

use image::EncodeSettings;
use rayon::prelude::*;
use serde::Serialize;
use std::collections::BTreeMap;
use std::fs;
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, Instant};

const USAGE: &str = "ms-optimizer <command>

commands:
  pack                 read a pack request as JSON from stdin and print the best layout
  encode               read raw pixels from stdin and print an optimized PNG
                       --width N --height N --channels 1-4
  png PATHS...         losslessly shrink every PNG in PATHS in place
                       --dry-run --report FILE --jobs N --timeout SECONDS
  scan PATHS...        print a JSON report of sizes, duplicate files and heavy textures
                       --texture-limit PIXELS
  atlas PNG            trim, repack and encode one image and its Sparrow XML, print JSON
                       --xml PATH --trim --repack --atlas-limit N --max-size N
                       --area-ratio F --size-growth F --dry-run

encoder options for encode and png:
  --level 0-6 --compression 1-12 --zopfli-limit BYTES --zopfli-iterations N";

struct Args {
    values: BTreeMap<String, String>,
    flags: Vec<String>,
    paths: Vec<String>,
}

fn parse_args(raw: &[String]) -> Args {
    let mut values = BTreeMap::new();
    let mut flags = Vec::new();
    let mut paths = Vec::new();
    let mut index = 0;
    while index < raw.len() {
        let arg = &raw[index];
        if let Some(name) = arg.strip_prefix("--") {
            if let Some((key, value)) = name.split_once('=') {
                values.insert(key.to_string(), value.to_string());
            } else if index + 1 < raw.len() && !raw[index + 1].starts_with("--") && takes_value(name) {
                values.insert(name.to_string(), raw[index + 1].clone());
                index += 1;
            } else {
                flags.push(name.to_string());
            }
        } else {
            paths.push(arg.clone());
        }
        index += 1;
    }
    Args { values, flags, paths }
}

fn takes_value(name: &str) -> bool {
    matches!(
        name,
        "width" | "height" | "channels" | "level" | "compression" | "zopfli-limit" | "zopfli-iterations" | "report" | "jobs" | "timeout" | "texture-limit" | "xml" | "atlas-limit" | "max-size" | "area-ratio" | "size-growth"
    )
}

impl Args {
    fn number<T: std::str::FromStr>(&self, name: &str, fallback: T) -> T {
        self.values.get(name).and_then(|v| v.parse().ok()).unwrap_or(fallback)
    }

    fn flag(&self, name: &str) -> bool {
        self.flags.iter().any(|f| f == name)
    }

    fn settings(&self) -> EncodeSettings {
        let timeout: f64 = self.number("timeout", 0.0);
        EncodeSettings {
            level: self.number("level", 4),
            compression: self.number("compression", 12),
            zopfli_limit: self.number("zopfli-limit", 0),
            zopfli_iterations: self.number("zopfli-iterations", 15),
            timeout: if timeout > 0.0 { Some(Duration::from_secs_f64(timeout)) } else { None },
        }
    }
}

fn collect(paths: &[String], extensions: &[&str]) -> Vec<PathBuf> {
    let mut result = Vec::new();
    let mut stack: Vec<PathBuf> = paths.iter().map(PathBuf::from).collect();
    while let Some(path) = stack.pop() {
        if path.is_dir() {
            if path.file_name().map_or(false, |n| n == ".git") {
                continue;
            }
            if let Ok(entries) = fs::read_dir(&path) {
                for entry in entries.flatten() {
                    stack.push(entry.path());
                }
            }
        } else if extensions.is_empty() || matches_extension(&path, extensions) {
            result.push(path);
        }
    }
    result.sort();
    result
}

fn matches_extension(path: &Path, extensions: &[&str]) -> bool {
    path.extension().and_then(|e| e.to_str()).map_or(false, |e| extensions.iter().any(|x| e.eq_ignore_ascii_case(x)))
}

fn run_pack() -> Result<(), String> {
    let mut input = String::new();
    io::stdin().read_to_string(&mut input).map_err(|e| e.to_string())?;
    let request: pack::PackRequest = serde_json::from_str(&input).map_err(|e| e.to_string())?;
    let result = pack::pack(&request);
    let output = serde_json::to_string(&result).map_err(|e| e.to_string())?;
    println!("{output}");
    Ok(())
}

fn run_encode(args: &Args) -> Result<(), String> {
    let width: u32 = args.number("width", 0);
    let height: u32 = args.number("height", 0);
    let channels: u8 = args.number("channels", 4);
    if width == 0 || height == 0 {
        return Err("--width and --height are required".into());
    }
    let mut data = Vec::new();
    io::stdin().read_to_end(&mut data).map_err(|e| e.to_string())?;
    let png = image::encode_raw(width, height, channels, data, &args.settings())?;
    io::stdout().write_all(&png).map_err(|e| e.to_string())?;
    Ok(())
}

#[derive(Serialize)]
struct PngEntry {
    path: String,
    before: u64,
    after: u64,
    error: Option<String>,
}

#[derive(Serialize)]
struct PngReport {
    files: usize,
    changed: usize,
    before: u64,
    after: u64,
    seconds: f64,
    entries: Vec<PngEntry>,
}

fn run_png(args: &Args) -> Result<(), String> {
    let jobs: usize = args.number("jobs", 0);
    if jobs > 0 {
        rayon::ThreadPoolBuilder::new().num_threads(jobs).build_global().map_err(|e| e.to_string())?;
    }
    let settings = args.settings();
    let dry_run = args.flag("dry-run");
    let files = collect(&args.paths, &["png"]);
    let started = Instant::now();
    let done = AtomicUsize::new(0);
    let total = files.len();
    let entries: Vec<PngEntry> = files
        .par_iter()
        .map(|path| {
            let display = path.to_string_lossy().replace('\\', "/");
            let original = match fs::read(path) {
                Ok(data) => data,
                Err(e) => return PngEntry { path: display, before: 0, after: 0, error: Some(e.to_string()) },
            };
            let before = original.len() as u64;
            let result = image::optimize_png(&original, &settings);
            let finished = done.fetch_add(1, Ordering::Relaxed) + 1;
            let entry = match result {
                Ok(Some(optimized)) => {
                    let after = optimized.len() as u64;
                    let error = if dry_run { None } else { write_atomic(path, &optimized).err() };
                    PngEntry { path: display, before, after: if error.is_some() { before } else { after }, error }
                }
                Ok(None) => PngEntry { path: display, before, after: before, error: None },
                Err(e) => PngEntry { path: display, before, after: before, error: Some(e) },
            };
            eprintln!("[{finished}/{total}] {} {} -> {}", entry.path, entry.before, entry.after);
            entry
        })
        .collect();
    let before: u64 = entries.iter().map(|e| e.before).sum();
    let after: u64 = entries.iter().map(|e| e.after).sum();
    let report = PngReport {
        files: entries.len(),
        changed: entries.iter().filter(|e| e.after < e.before).count(),
        before,
        after,
        seconds: started.elapsed().as_secs_f64(),
        entries,
    };
    eprintln!(
        "{} of {} PNG files shrunk, {} -> {} ({:.1}% saved) in {:.1}s",
        report.changed,
        report.files,
        human(report.before),
        human(report.after),
        if report.before > 0 { 100.0 * (report.before - report.after) as f64 / report.before as f64 } else { 0.0 },
        report.seconds
    );
    if let Some(path) = args.values.get("report") {
        fs::write(path, serde_json::to_string_pretty(&report).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
    }
    Ok(())
}

fn write_atomic(path: &Path, data: &[u8]) -> Result<(), String> {
    let temp = path.with_extension("png.tmp");
    fs::write(&temp, data).map_err(|e| e.to_string())?;
    fs::rename(&temp, path).map_err(|e| {
        let _ = fs::remove_file(&temp);
        e.to_string()
    })
}

#[derive(Serialize)]
struct ScanKind {
    files: usize,
    bytes: u64,
}

#[derive(Serialize)]
struct Duplicate {
    bytes: u64,
    paths: Vec<String>,
}

#[derive(Serialize)]
struct HeavyTexture {
    path: String,
    width: u32,
    height: u32,
    bytes: u64,
}

#[derive(Serialize)]
struct ScanReport {
    files: usize,
    bytes: u64,
    kinds: BTreeMap<String, ScanKind>,
    duplicates: Vec<Duplicate>,
    duplicate_bytes: u64,
    heavy_textures: Vec<HeavyTexture>,
}

fn png_size(data: &[u8]) -> Option<(u32, u32)> {
    if data.len() < 24 || &data[..8] != b"\x89PNG\r\n\x1a\n" {
        return None;
    }
    Some((u32::from_be_bytes(data[16..20].try_into().ok()?), u32::from_be_bytes(data[20..24].try_into().ok()?)))
}

fn run_scan(args: &Args) -> Result<(), String> {
    let limit: u64 = args.number("texture-limit", 4096u64 * 4096);
    let files = collect(&args.paths, &[]);
    let hashed: Vec<(PathBuf, u64, String, Option<(u32, u32)>)> = files
        .par_iter()
        .filter_map(|path| {
            let data = fs::read(path).ok()?;
            let size = png_size(&data);
            Some((path.clone(), data.len() as u64, sha1_smol::Sha1::from(&data).digest().to_string(), size))
        })
        .collect();
    let mut kinds: BTreeMap<String, ScanKind> = BTreeMap::new();
    let mut groups: BTreeMap<String, Vec<(String, u64)>> = BTreeMap::new();
    let mut heavy = Vec::new();
    let mut bytes = 0;
    for (path, size, digest, dimensions) in hashed.iter() {
        let display = path.to_string_lossy().replace('\\', "/");
        let extension = path.extension().and_then(|e| e.to_str()).unwrap_or("").to_lowercase();
        let kind = kinds.entry(extension).or_insert(ScanKind { files: 0, bytes: 0 });
        kind.files += 1;
        kind.bytes += size;
        bytes += size;
        if *size > 0 {
            groups.entry(digest.clone()).or_default().push((display.clone(), *size));
        }
        if let Some((w, h)) = dimensions {
            if (*w as u64) * (*h as u64) > limit || *w > 8192 || *h > 8192 {
                heavy.push(HeavyTexture { path: display, width: *w, height: *h, bytes: *size });
            }
        }
    }
    let mut duplicates: Vec<Duplicate> = groups
        .into_values()
        .filter(|g| g.len() > 1)
        .map(|g| Duplicate { bytes: g[0].1, paths: g.into_iter().map(|(p, _)| p).collect() })
        .collect();
    duplicates.sort_by(|a, b| (b.bytes * (b.paths.len() as u64 - 1)).cmp(&(a.bytes * (a.paths.len() as u64 - 1))));
    let duplicate_bytes = duplicates.iter().map(|d| d.bytes * (d.paths.len() as u64 - 1)).sum();
    heavy.sort_by(|a, b| (b.width as u64 * b.height as u64).cmp(&(a.width as u64 * a.height as u64)));
    let report = ScanReport { files: hashed.len(), bytes, kinds, duplicates, duplicate_bytes, heavy_textures: heavy };
    println!("{}", serde_json::to_string_pretty(&report).map_err(|e| e.to_string())?);
    Ok(())
}

fn run_atlas(args: &Args) -> Result<(), String> {
    let Some(path) = args.paths.first() else {
        return Err("atlas needs a PNG path".into());
    };
    let options = atlas::AtlasOptions {
        xml: args.values.get("xml").cloned(),
        trim: args.flag("trim"),
        repack: args.flag("repack"),
        atlas_limit: args.number("atlas-limit", 8192),
        max_size: args.number("max-size", 0),
        area_ratio: args.number("area-ratio", 0.85),
        size_growth: args.number("size-growth", 1.1),
        dry_run: args.flag("dry-run"),
        settings: args.settings(),
    };
    let result = atlas::optimize(Path::new(path), &options)?;
    println!("{}", serde_json::to_string(&result).map_err(|e| e.to_string())?);
    Ok(())
}

fn human(bytes: u64) -> String {
    let units = ["B", "KB", "MB", "GB"];
    let mut value = bytes as f64;
    let mut unit = 0;
    while value >= 1024.0 && unit < units.len() - 1 {
        value /= 1024.0;
        unit += 1;
    }
    format!("{value:.1} {}", units[unit])
}

fn main() -> ExitCode {
    let raw: Vec<String> = std::env::args().skip(1).collect();
    let Some(command) = raw.first() else {
        eprintln!("{USAGE}");
        return ExitCode::from(2);
    };
    let args = parse_args(&raw[1..]);
    let result = match command.as_str() {
        "pack" => run_pack(),
        "encode" => run_encode(&args),
        "png" => run_png(&args),
        "scan" => run_scan(&args),
        "atlas" => run_atlas(&args),
        "version" => {
            println!("{}", env!("CARGO_PKG_VERSION"));
            Ok(())
        }
        _ => {
            eprintln!("{USAGE}");
            return ExitCode::from(2);
        }
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("error: {message}");
            ExitCode::FAILURE
        }
    }
}
