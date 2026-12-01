use rayon::prelude::*;
use serde::{Deserialize, Serialize};

#[derive(Deserialize)]
pub struct PackRequest {
    pub sizes: Vec<[u32; 2]>,
    pub widths: Vec<u32>,
    pub limit: u32,
    pub side_limit: u32,
    #[serde(default = "default_padding")]
    pub padding: u32,
}

fn default_padding() -> u32 {
    2
}

const CONTACT_LIMIT: usize = 256;

#[derive(Serialize)]
pub struct PackResult {
    pub width: u32,
    pub height: u32,
    pub spots: Vec<[u32; 2]>,
    pub packer: String,
}

#[derive(Clone, Copy)]
struct Rect {
    x: u32,
    y: u32,
    w: u32,
    h: u32,
}

impl Rect {
    fn contains(&self, other: &Rect) -> bool {
        other.x >= self.x && other.y >= self.y && other.x + other.w <= self.x + self.w && other.y + other.h <= self.y + self.h
    }

    fn intersects(&self, other: &Rect) -> bool {
        !(other.x >= self.x + self.w || other.x + other.w <= self.x || other.y >= self.y + self.h || other.y + other.h <= self.y)
    }
}

#[derive(Clone, Copy)]
enum Heuristic {
    BottomLeft,
    BottomShort,
    ShortSide,
    LongSide,
    Area,
    Contact,
}

impl Heuristic {
    fn name(&self) -> &'static str {
        match self {
            Heuristic::BottomLeft => "maxrects-bottom-left",
            Heuristic::BottomShort => "maxrects-bottom-short",
            Heuristic::ShortSide => "maxrects-short-side",
            Heuristic::LongSide => "maxrects-long-side",
            Heuristic::Area => "maxrects-area",
            Heuristic::Contact => "maxrects-contact",
        }
    }
}

#[derive(Clone, Copy)]
enum Packer {
    Skyline,
    MaxRects(Heuristic),
}

impl Packer {
    fn name(&self) -> &'static str {
        match self {
            Packer::Skyline => "skyline",
            Packer::MaxRects(heuristic) => heuristic.name(),
        }
    }
}

struct Skyline {
    width: u32,
    nodes: Vec<[u32; 3]>,
    height: u32,
}

impl Skyline {
    fn new(width: u32) -> Self {
        Skyline { width, nodes: vec![[0, 0, width]], height: 0 }
    }

    fn find(&self, w: u32, h: u32) -> Option<(usize, u32, u32)> {
        let mut best: Option<((u32, u32), usize, u32, u32)> = None;
        for index in 0..self.nodes.len() {
            let x = self.nodes[index][0];
            if x + w > self.width {
                break;
            }
            let mut y = 0;
            let mut remaining = w as i64;
            let mut cursor = index;
            while remaining > 0 && cursor < self.nodes.len() {
                let node = self.nodes[cursor];
                y = y.max(node[1]);
                remaining -= node[2] as i64;
                cursor += 1;
            }
            if remaining > 0 {
                continue;
            }
            let score = (y + h, x);
            if best.map_or(true, |b| score < b.0) {
                best = Some((score, index, x, y));
            }
        }
        best.map(|(_, index, x, y)| (index, x, y))
    }

    fn place(&mut self, w: u32, h: u32) -> Option<(u32, u32)> {
        let (index, x, y) = self.find(w, h)?;
        self.nodes.insert(index, [x, y + h, w]);
        let cursor = index + 1;
        while cursor < self.nodes.len() {
            let previous = self.nodes[cursor - 1];
            let overlap = previous[0] as i64 + previous[2] as i64 - self.nodes[cursor][0] as i64;
            if overlap <= 0 {
                break;
            }
            let node = &mut self.nodes[cursor];
            let shrink = overlap.min(node[2] as i64) as u32;
            node[0] += shrink;
            node[2] -= shrink;
            if node[2] == 0 {
                self.nodes.remove(cursor);
            } else {
                break;
            }
        }
        let mut merged: Vec<[u32; 3]> = Vec::with_capacity(self.nodes.len());
        for node in self.nodes.iter() {
            if let Some(last) = merged.last_mut() {
                if last[1] == node[1] {
                    last[2] += node[2];
                    continue;
                }
            }
            merged.push(*node);
        }
        self.nodes = merged;
        self.height = self.height.max(y + h);
        Some((x, y))
    }
}

fn skyline_pack(sizes: &[[u32; 2]], order: &[usize], width: u32, limit: u32, padding: u32) -> Option<Vec<[u32; 2]>> {
    let mut skyline = Skyline::new(width);
    let mut spots = vec![[0u32; 2]; sizes.len()];
    for &i in order {
        let (x, y) = skyline.place(sizes[i][0] + padding, sizes[i][1] + padding)?;
        if skyline.height > limit {
            return None;
        }
        spots[i] = [x, y];
    }
    Some(spots)
}

fn overlap(a0: u32, a1: u32, b0: u32, b1: u32) -> u32 {
    if a1 < b0 || b1 < a0 {
        0
    } else {
        a1.min(b1) - a0.max(b0)
    }
}

fn contact_score(x: u32, y: u32, w: u32, h: u32, width: u32, used: &[Rect]) -> u32 {
    let mut score = 0;
    if x == 0 || x + w == width {
        score += h;
    }
    if y == 0 {
        score += w;
    }
    for rect in used {
        if rect.x == x + w || rect.x + rect.w == x {
            score += overlap(rect.y, rect.y + rect.h, y, y + h);
        }
        if rect.y == y + h || rect.y + rect.h == y {
            score += overlap(rect.x, rect.x + rect.w, x, x + w);
        }
    }
    score
}

fn maxrects_pack(sizes: &[[u32; 2]], order: &[usize], width: u32, limit: u32, padding: u32, heuristic: Heuristic) -> Option<Vec<[u32; 2]>> {
    let mut free = vec![Rect { x: 0, y: 0, w: width, h: limit }];
    let mut used: Vec<Rect> = Vec::with_capacity(sizes.len());
    let mut spots = vec![[0u32; 2]; sizes.len()];
    for &i in order {
        let w = sizes[i][0] + padding;
        let h = sizes[i][1] + padding;
        let mut best: Option<((i64, i64, i64), u32, u32)> = None;
        for f in free.iter() {
            if w > f.w || h > f.h {
                continue;
            }
            let leftover_w = (f.w - w) as i64;
            let leftover_h = (f.h - h) as i64;
            let short = leftover_w.min(leftover_h);
            let long = leftover_w.max(leftover_h);
            let score = match heuristic {
                Heuristic::BottomLeft => ((f.y + h) as i64, f.x as i64, 0),
                Heuristic::BottomShort => ((f.y + h) as i64, short, f.x as i64),
                Heuristic::ShortSide => (short, long, (f.y + h) as i64),
                Heuristic::LongSide => (long, short, (f.y + h) as i64),
                Heuristic::Area => ((f.w as i64 * f.h as i64) - (w as i64 * h as i64), short, (f.y + h) as i64),
                Heuristic::Contact => (-(contact_score(f.x, f.y, w, h, width, &used) as i64), (f.y + h) as i64, f.x as i64),
            };
            if best.map_or(true, |b| score < b.0) {
                best = Some((score, f.x, f.y));
            }
        }
        let (_, x, y) = best?;
        spots[i] = [x, y];
        let placed = Rect { x, y, w, h };
        used.push(placed);
        let mut kept: Vec<Rect> = Vec::with_capacity(free.len() + 4);
        let mut fresh: Vec<Rect> = Vec::new();
        for f in free.iter() {
            if !f.intersects(&placed) {
                kept.push(*f);
                continue;
            }
            if placed.x > f.x {
                fresh.push(Rect { x: f.x, y: f.y, w: placed.x - f.x, h: f.h });
            }
            if placed.x + placed.w < f.x + f.w {
                fresh.push(Rect { x: placed.x + placed.w, y: f.y, w: f.x + f.w - placed.x - placed.w, h: f.h });
            }
            if placed.y > f.y {
                fresh.push(Rect { x: f.x, y: f.y, w: f.w, h: placed.y - f.y });
            }
            if placed.y + placed.h < f.y + f.h {
                fresh.push(Rect { x: f.x, y: placed.y + placed.h, w: f.w, h: f.y + f.h - placed.y - placed.h });
            }
        }
        fresh.sort_by(|a, b| (b.w as u64 * b.h as u64).cmp(&(a.w as u64 * a.h as u64)));
        let mut accepted: Vec<Rect> = Vec::with_capacity(fresh.len());
        for rect in fresh {
            if accepted.iter().any(|other| other.contains(&rect)) || kept.iter().any(|other| other.contains(&rect)) {
                continue;
            }
            accepted.push(rect);
        }
        kept.retain(|rect| !accepted.iter().any(|other| other.contains(rect)));
        kept.extend(accepted);
        free = kept;
    }
    Some(spots)
}

fn orders(sizes: &[[u32; 2]]) -> Vec<Vec<usize>> {
    let base: Vec<usize> = (0..sizes.len()).collect();
    let mut result = Vec::new();
    let keys: Vec<Box<dyn Fn(usize) -> (i64, i64)>> = vec![
        Box::new(|i| (-(sizes[i][1] as i64), -(sizes[i][0] as i64))),
        Box::new(|i| (-(sizes[i][0] as i64 * sizes[i][1] as i64), -(sizes[i][1] as i64))),
        Box::new(|i| (-(sizes[i][0].max(sizes[i][1]) as i64), -(sizes[i][0].min(sizes[i][1]) as i64))),
        Box::new(|i| (-((sizes[i][0] + sizes[i][1]) as i64), -(sizes[i][1] as i64))),
        Box::new(|i| (-(sizes[i][0] as i64), -(sizes[i][1] as i64))),
    ];
    for key in keys.iter() {
        let mut order = base.clone();
        order.sort_by_key(|&i| (key(i), i));
        result.push(order);
    }
    result
}

pub fn pack(request: &PackRequest) -> Option<PackResult> {
    if request.sizes.is_empty() {
        return Some(PackResult { width: 0, height: 0, spots: Vec::new(), packer: "empty".into() });
    }
    let orders = orders(&request.sizes);
    let mut packers = vec![
        Packer::Skyline,
        Packer::MaxRects(Heuristic::BottomLeft),
        Packer::MaxRects(Heuristic::BottomShort),
        Packer::MaxRects(Heuristic::ShortSide),
        Packer::MaxRects(Heuristic::LongSide),
        Packer::MaxRects(Heuristic::Area),
    ];
    if request.sizes.len() <= CONTACT_LIMIT {
        packers.push(Packer::MaxRects(Heuristic::Contact));
    }
    let mut attempts: Vec<(usize, Packer, usize, u32)> = Vec::new();
    for &width in request.widths.iter() {
        for (order_index, _) in orders.iter().enumerate() {
            for packer in packers.iter() {
                attempts.push((attempts.len(), *packer, order_index, width));
            }
        }
    }
    let padding = request.padding;
    let sizes = &request.sizes;
    attempts
        .par_iter()
        .filter_map(|&(index, packer, order_index, width)| {
            let order = &orders[order_index];
            let spots = match packer {
                Packer::Skyline => skyline_pack(sizes, order, width, request.limit, padding),
                Packer::MaxRects(heuristic) => maxrects_pack(sizes, order, width, request.limit, padding, heuristic),
            }?;
            let used_width = (0..sizes.len()).map(|i| spots[i][0] + sizes[i][0]).max().unwrap_or(0);
            let used_height = (0..sizes.len()).map(|i| spots[i][1] + sizes[i][1]).max().unwrap_or(0);
            let side = used_width.max(used_height);
            let score = (side.saturating_sub(request.side_limit) as u64, used_width as u64 * used_height as u64, index);
            Some((score, used_width, used_height, spots, packer))
        })
        .min_by_key(|candidate| candidate.0)
        .map(|(_, width, height, spots, packer)| PackResult { width, height, spots, packer: packer.name().into() })
}
