use crate::image::{self, Decoded, EncodeSettings};
use crate::pack::{self, PackRequest};
use rayon::prelude::*;
use serde::Serialize;
use std::collections::HashMap;
use std::fs;
use std::path::Path;

const PADDING: u32 = 2;

pub struct AtlasOptions {
    pub xml: Option<String>,
    pub trim: bool,
    pub repack: bool,
    pub atlas_limit: u32,
    pub max_size: u32,
    pub area_ratio: f64,
    pub size_growth: f64,
    pub dry_run: bool,
    pub settings: EncodeSettings,
}

#[derive(Serialize)]
pub struct AtlasResult {
    pub status: String,
    pub before: u64,
    pub after: u64,
    pub changed: bool,
    pub xml_written: bool,
    pub notes: String,
}

#[derive(Clone)]
struct Pixels {
    width: u32,
    height: u32,
    data: Vec<u8>,
}

impl Pixels {
    fn crop(&self, x: u32, y: u32, w: u32, h: u32) -> Pixels {
        let mut data = Vec::with_capacity((w * h * 4) as usize);
        for row in y..y + h {
            let start = ((row * self.width + x) * 4) as usize;
            data.extend_from_slice(&self.data[start..start + (w * 4) as usize]);
        }
        Pixels { width: w, height: h, data }
    }

    fn blit(&mut self, source: &Pixels, x: u32, y: u32) {
        for row in 0..source.height {
            let from = (row * source.width * 4) as usize;
            let to = (((y + row) * self.width + x) * 4) as usize;
            self.data[to..to + (source.width * 4) as usize].copy_from_slice(&source.data[from..from + (source.width * 4) as usize]);
        }
    }

    fn content_box(&self) -> Option<(u32, u32, u32, u32)> {
        let mut left = self.width;
        let mut top = self.height;
        let mut right = 0;
        let mut bottom = 0;
        for y in 0..self.height {
            let row = ((y * self.width) * 4) as usize;
            for x in 0..self.width {
                if self.data[row + (x * 4) as usize + 3] != 0 {
                    left = left.min(x);
                    right = right.max(x + 1);
                    top = top.min(y);
                    bottom = bottom.max(y + 1);
                }
            }
        }
        if right == 0 {
            None
        } else {
            Some((left, top, right, bottom))
        }
    }

    fn clean_alpha(&mut self) {
        for pixel in self.data.chunks_exact_mut(4) {
            if pixel[3] == 0 {
                pixel[0] = 0;
                pixel[1] = 0;
                pixel[2] = 0;
            }
        }
    }

    fn opaque(&self) -> bool {
        self.data.chunks_exact(4).all(|p| p[3] == 255)
    }
}

#[derive(Clone)]
struct Frame {
    start: usize,
    end: usize,
    x: i64,
    y: i64,
    w: i64,
    h: i64,
    frame_x: Option<i64>,
    frame_y: Option<i64>,
    frame_w: Option<i64>,
    frame_h: Option<i64>,
}

fn attribute(tag: &str, name: &str) -> Option<(f64, usize, usize)> {
    let bytes = tag.as_bytes();
    let mut search = 0;
    while let Some(found) = tag[search..].find(name) {
        let index = search + found;
        search = index + name.len();
        let before_ok = index == 0 || !(bytes[index - 1].is_ascii_alphanumeric() || bytes[index - 1] == b'_');
        if !before_ok {
            continue;
        }
        let mut cursor = index + name.len();
        while cursor < bytes.len() && bytes[cursor].is_ascii_whitespace() {
            cursor += 1;
        }
        if cursor >= bytes.len() || bytes[cursor] != b'=' {
            continue;
        }
        cursor += 1;
        while cursor < bytes.len() && bytes[cursor].is_ascii_whitespace() {
            cursor += 1;
        }
        if cursor >= bytes.len() || bytes[cursor] != b'"' {
            continue;
        }
        let value_start = cursor + 1;
        let value_end = value_start + tag[value_start..].find('"')?;
        let value: f64 = tag[value_start..value_end].trim().parse().ok()?;
        return Some((value, value_start, value_end));
    }
    None
}

fn integer(tag: &str, name: &str) -> Result<Option<i64>, ()> {
    match attribute(tag, name) {
        None => Ok(None),
        Some((value, _, _)) if value.fract() == 0.0 => Ok(Some(value as i64)),
        Some(_) => Err(()),
    }
}

fn read_frames(xml: &str, width: u32, height: u32) -> Option<Vec<Frame>> {
    let mut frames = Vec::new();
    let mut search = 0;
    while let Some(found) = xml[search..].find("<SubTexture") {
        let start = search + found;
        let end = start + xml[start..].find('>')? + 1;
        search = end;
        let tag = &xml[start..end];
        if tag.contains("rotated=\"true\"") || tag.contains("rotated = \"true\"") {
            return None;
        }
        let x = integer(tag, "x").ok()??;
        let y = integer(tag, "y").ok()??;
        let w = integer(tag, "width").ok()??;
        let h = integer(tag, "height").ok()??;
        let frame_x = integer(tag, "frameX").ok()?;
        let frame_y = integer(tag, "frameY").ok()?;
        let frame_w = integer(tag, "frameWidth").ok()?;
        let frame_h = integer(tag, "frameHeight").ok()?;
        if w <= 0 || h <= 0 || x < 0 || y < 0 || x + w > width as i64 || y + h > height as i64 {
            return None;
        }
        frames.push(Frame { start, end, x, y, w, h, frame_x, frame_y, frame_w, frame_h });
    }
    if frames.is_empty() {
        None
    } else {
        Some(frames)
    }
}

fn write_number(tag: &str, name: &str, value: i64) -> String {
    if let Some((_, start, end)) = attribute(tag, name) {
        return format!("{}{}{}", &tag[..start], value, &tag[end..]);
    }
    let trimmed = tag.trim_end();
    let closing = if trimmed.ends_with("/>") { "/>" } else { ">" };
    let body = trimmed[..trimmed.len() - closing.len()].trim_end();
    format!("{body} {name}=\"{value}\"{closing}")
}

fn rewrite(xml: &str, frames: &[Frame], edit: impl Fn(&Frame, &str) -> String) -> String {
    let mut output = String::with_capacity(xml.len());
    let mut cursor = 0;
    for frame in frames {
        output.push_str(&xml[cursor..frame.start]);
        output.push_str(&edit(frame, &xml[frame.start..frame.end]));
        cursor = frame.end;
    }
    output.push_str(&xml[cursor..]);
    output
}

fn trim_atlas(pixels: &Pixels, xml: &str, frames: &[Frame]) -> Option<(Pixels, String)> {
    let (cl, ct, cr, cb) = pixels.content_box()?;
    let mut left = cl as i64;
    let mut top = ct as i64;
    let mut right = cr as i64;
    let mut bottom = cb as i64;
    for frame in frames {
        left = left.min(frame.x);
        top = top.min(frame.y);
        right = right.max(frame.x + frame.w);
        bottom = bottom.max(frame.y + frame.h);
    }
    if left == 0 && top == 0 && right == pixels.width as i64 && bottom == pixels.height as i64 {
        return None;
    }
    let cropped = pixels.crop(left as u32, top as u32, (right - left) as u32, (bottom - top) as u32);
    let new_xml = rewrite(xml, frames, |frame, tag| {
        let tag = write_number(tag, "x", frame.x - left);
        write_number(&tag, "y", frame.y - top)
    });
    Some((cropped, new_xml))
}

struct Region {
    pixels: Pixels,
}

fn repack_atlas(pixels: &Pixels, xml: &str, frames: &[Frame], limit: u32, target: u32) -> Option<(Pixels, String)> {
    let mut unique: HashMap<[u8; 20], usize> = HashMap::new();
    let mut regions: Vec<Region> = Vec::new();
    let mut placements: HashMap<(i64, i64, i64, i64), (usize, u32, u32)> = HashMap::new();
    for frame in frames {
        let key = (frame.x, frame.y, frame.w, frame.h);
        if placements.contains_key(&key) {
            continue;
        }
        let region = pixels.crop(frame.x as u32, frame.y as u32, frame.w as u32, frame.h as u32);
        let (left, top, content) = match region.content_box() {
            Some((l, t, r, b)) => (l, t, region.crop(l, t, r - l, b - t)),
            None => (0, 0, Pixels { width: 1, height: 1, data: vec![0, 0, 0, 0] }),
        };
        let mut hasher = sha1_smol::Sha1::new();
        hasher.update(&content.data);
        hasher.update(format!("{}x{}", content.width, content.height).as_bytes());
        let digest = hasher.digest().bytes();
        let index = *unique.entry(digest).or_insert_with(|| {
            regions.push(Region { pixels: content });
            regions.len() - 1
        });
        placements.insert(key, (index, left, top));
    }

    let sizes: Vec<[u32; 2]> = regions.iter().map(|r| [r.pixels.width, r.pixels.height]).collect();
    let area: f64 = sizes.iter().map(|s| ((s[0] + PADDING) as f64) * ((s[1] + PADDING) as f64)).sum();
    let widest = sizes.iter().map(|s| s[0]).max().unwrap_or(1) + PADDING;
    let side = widest.max(area.sqrt() as u32);
    let factors = [0.5, 0.6, 0.7, 0.8, 0.85, 0.9, 0.95, 1.0, 1.05, 1.1, 1.2, 1.35, 1.5, 1.75, 2.0];
    let mut widths: Vec<u32> = factors.iter().map(|f| limit.min(widest.max((side as f64 * f) as u32))).collect();
    widths.push(limit.min(widest.max(pixels.width)));
    let side_limit = if target > 0 { limit.min(target) } else { limit };
    if widest > side_limit {
        return None;
    }
    widths.push(side_limit);
    widths.retain(|w| *w <= side_limit);
    widths.sort_unstable();
    widths.dedup();
    let packed = pack::pack(&PackRequest { sizes: sizes.clone(), widths, limit: side_limit, side_limit, padding: PADDING })?;
    if packed.width.max(packed.height) > side_limit {
        return None;
    }
    if pixels.width.max(pixels.height) <= limit && (packed.width as u64) * (packed.height as u64) >= ((pixels.width as u64) * (pixels.height as u64)) * 97 / 100 {
        return None;
    }

    let mut atlas = Pixels { width: packed.width.max(1), height: packed.height.max(1), data: vec![0; (packed.width.max(1) * packed.height.max(1) * 4) as usize] };
    for (index, region) in regions.iter().enumerate() {
        let spot = packed.spots[index];
        atlas.blit(&region.pixels, spot[0], spot[1]);
    }

    let new_xml = rewrite(xml, frames, |frame, tag| {
        let (index, left, top) = placements[&(frame.x, frame.y, frame.w, frame.h)];
        let region = &regions[index].pixels;
        let spot = packed.spots[index];
        let (fx, fy, fw, fh) = match (frame.frame_x, frame.frame_y, frame.frame_w, frame.frame_h) {
            (Some(x), Some(y), Some(w), Some(h)) => (x, y, w, h),
            _ => (0, 0, frame.w, frame.h),
        };
        let tag = write_number(tag, "x", spot[0] as i64);
        let tag = write_number(&tag, "y", spot[1] as i64);
        let tag = write_number(&tag, "width", region.width as i64);
        let tag = write_number(&tag, "height", region.height as i64);
        let tag = write_number(&tag, "frameX", fx - left as i64);
        let tag = write_number(&tag, "frameY", fy - top as i64);
        let tag = write_number(&tag, "frameWidth", fw);
        write_number(&tag, "frameHeight", fh)
    });

    for (key, (index, left, top)) in placements.iter() {
        let region = &regions[*index].pixels;
        let empty = region.width == 1 && region.height == 1 && region.data[3] == 0;
        if empty {
            continue;
        }
        let spot = packed.spots[*index];
        let source = pixels.crop(key.0 as u32 + left, key.1 as u32 + top, region.width, region.height);
        let placed = atlas.crop(spot[0], spot[1], region.width, region.height);
        if source.data != placed.data {
            return None;
        }
    }

    Some((atlas, new_xml))
}

fn encode(pixels: &Pixels, settings: &EncodeSettings) -> Result<Vec<u8>, String> {
    let mut cleaned = pixels.clone();
    cleaned.clean_alpha();
    if cleaned.opaque() {
        let rgb: Vec<u8> = cleaned.data.chunks_exact(4).flat_map(|p| [p[0], p[1], p[2]]).collect();
        image::encode_raw(cleaned.width, cleaned.height, 3, rgb, settings)
    } else {
        image::encode_raw(cleaned.width, cleaned.height, 4, cleaned.data, settings)
    }
}

fn decode_rgba8(data: &[u8]) -> Option<Pixels> {
    let decoded: Decoded = image::decode(data)?;
    let bytes: Vec<u8> = decoded.rgba.iter().map(|v| (v >> 8) as u8).collect();
    Some(Pixels { width: decoded.width, height: decoded.height, data: bytes })
}

fn matches(data: &[u8], expected: &Pixels) -> bool {
    match decode_rgba8(data) {
        Some(decoded) => {
            decoded.width == expected.width
                && decoded.height == expected.height
                && decoded.data.chunks_exact(4).zip(expected.data.chunks_exact(4)).all(|(a, b)| a[3] == b[3] && (b[3] == 0 || a[..3] == b[..3]))
        }
        None => false,
    }
}

fn minify_xml(text: &str) -> String {
    let mut without_comments = String::with_capacity(text.len());
    let mut rest = text;
    while let Some(start) = rest.find("<!--") {
        without_comments.push_str(&rest[..start]);
        match rest[start..].find("-->") {
            Some(end) => rest = &rest[start + end + 3..],
            None => {
                rest = "";
                break;
            }
        }
    }
    without_comments.push_str(rest);
    let trimmed = without_comments.trim();
    let bytes = trimmed.as_bytes();
    let mut output: Vec<u8> = Vec::with_capacity(bytes.len());
    let mut index = 0;
    while index < bytes.len() {
        let c = bytes[index];
        output.push(c);
        index += 1;
        if c == b'>' {
            let mut look = index;
            while look < bytes.len() && bytes[look].is_ascii_whitespace() {
                look += 1;
            }
            if look > index && look < bytes.len() && bytes[look] == b'<' {
                index = look;
            }
        }
    }
    String::from_utf8(output).unwrap_or_else(|_| trimmed.to_string())
}

fn fallback(before: u64) -> AtlasResult {
    AtlasResult { status: "fallback".into(), before, after: before, changed: false, xml_written: false, notes: String::new() }
}

pub fn optimize(path: &Path, options: &AtlasOptions) -> Result<AtlasResult, String> {
    let original = fs::read(path).map_err(|e| e.to_string())?;
    let before = original.len() as u64;
    let Some(mut pixels) = decode_rgba8(&original) else {
        return Ok(fallback(before));
    };
    let xml_text: Option<String> = match &options.xml {
        Some(xml_path) if Path::new(xml_path).exists() => {
            let raw = fs::read(xml_path).map_err(|e| e.to_string())?;
            let text = String::from_utf8_lossy(&raw).to_string();
            Some(text.trim_start_matches('\u{feff}').to_string())
        }
        _ => None,
    };

    let mut notes: Vec<String> = Vec::new();
    let mut new_xml: Option<String> = None;

    if let Some(xml) = &xml_text {
        if options.trim || options.repack {
            if let Some(frames) = read_frames(xml, pixels.width, pixels.height) {
                let mut candidates: Vec<((Pixels, String), &str)> = Vec::new();
                if options.repack {
                    if let Some(result) = repack_atlas(&pixels, xml, &frames, options.atlas_limit, options.max_size) {
                        candidates.push((result, "repacked"));
                    } else if options.max_size > 0 && pixels.width.max(pixels.height) > options.max_size {
                        return Ok(fallback(before));
                    }
                }
                if options.trim {
                    if let Some(result) = trim_atlas(&pixels, xml, &frames) {
                        candidates.push((result, "trimmed"));
                    }
                }
                if !candidates.is_empty() {
                    let oversized = pixels.width.max(pixels.height) > options.atlas_limit;
                    let mut chosen: Option<usize> = None;
                    if oversized {
                        chosen = candidates.iter().position(|(r, _)| r.0.width.max(r.0.height) <= options.atlas_limit);
                    }
                    if chosen.is_none() {
                        let mut base_encoded = encode(&pixels, &options.settings)?.len() as u64;
                        base_encoded = base_encoded.min(before);
                        let area = (pixels.width as f64) * (pixels.height as f64);
                        let sizes: Vec<Result<u64, String>> = candidates.par_iter().map(|(r, _)| encode(&r.0, &options.settings).map(|d| d.len() as u64)).collect();
                        for (index, size) in sizes.into_iter().enumerate() {
                            let size = size?;
                            let candidate = &candidates[index].0 .0;
                            let ratio = (candidate.width as f64 * candidate.height as f64) / area;
                            if size <= base_encoded || (ratio <= options.area_ratio && (size as f64) <= base_encoded as f64 * options.size_growth) {
                                chosen = Some(index);
                                break;
                            }
                        }
                    }
                    if let Some(index) = chosen {
                        let ((result_pixels, result_xml), label) = candidates.swap_remove(index);
                        notes.push(format!("{label} {}x{} -> {}x{}", pixels.width, pixels.height, result_pixels.width, result_pixels.height));
                        pixels = result_pixels;
                        new_xml = Some(result_xml);
                    }
                }
            }
        }
    }

    if options.max_size > 0 && pixels.width.max(pixels.height) > options.max_size {
        return Ok(fallback(before));
    }

    pixels.clean_alpha();
    let best = encode(&pixels, &options.settings)?;
    if !matches(&best, &pixels) {
        return Ok(fallback(before));
    }

    let changed_layout = new_xml.is_some();
    let xml_output: Option<String> = match (&xml_text, &new_xml) {
        (Some(original_xml), _) if original_xml.contains("<SubTexture") => {
            let source = new_xml.as_deref().unwrap_or(original_xml);
            let minified = minify_xml(source);
            if new_xml.is_none() && &minified == original_xml {
                None
            } else {
                Some(minified)
            }
        }
        (_, Some(generated)) => Some(generated.clone()),
        _ => None,
    };

    let xml_path = options.xml.clone();
    if !changed_layout && best.len() as u64 >= before {
        if let (Some(xml), Some(target)) = (&xml_output, &xml_path) {
            if !options.dry_run {
                fs::write(target, xml).map_err(|e| e.to_string())?;
            }
            return Ok(AtlasResult { status: "ok".into(), before, after: before, changed: true, xml_written: true, notes: String::new() });
        }
        return Ok(AtlasResult { status: "ok".into(), before, after: before, changed: false, xml_written: false, notes: String::new() });
    }

    if !options.dry_run {
        let temp = path.with_extension("png.tmp");
        fs::write(&temp, &best).map_err(|e| e.to_string())?;
        fs::rename(&temp, path).map_err(|e| e.to_string())?;
        if let (Some(xml), Some(target)) = (&xml_output, &xml_path) {
            fs::write(target, xml).map_err(|e| e.to_string())?;
        }
    }

    Ok(AtlasResult {
        status: "ok".into(),
        before,
        after: best.len() as u64,
        changed: true,
        xml_written: xml_output.is_some(),
        notes: notes.join(", "),
    })
}
