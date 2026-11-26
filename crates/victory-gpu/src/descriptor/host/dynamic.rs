//! Contiguous descriptor slots kept by command lists until their release.

pub(super) struct DynamicSlots {
    taken: Vec<u64>,
    count: usize,
    next: usize,
    free: usize,
    /// Smallest request that failed with enough free slots in total.
    /// A run of that length cannot appear until slots are released.
    too_long: usize,
}

impl DynamicSlots {
    pub(super) fn new(count: usize) -> Self {
        Self {
            taken: vec![0; count.div_ceil(64)],
            count,
            next: 0,
            free: count,
            too_long: usize::MAX,
        }
    }

    pub(super) fn take(&mut self, len: usize) -> Option<usize> {
        if len == 0 || len > self.free || len >= self.too_long {
            return None;
        }
        // The second search may finish across the cursor, but neither
        // search can allocate a run across the physical end of the heap.
        let second_end = (self.next + len - 1).min(self.count);
        let first = self
            .find(self.next, self.count, len)
            .or_else(|| self.find(0, second_end, len));
        if let Some(first) = first {
            let end = first + len;
            self.update(first, end, true);
            self.free -= len;
            self.next = if end == self.count { 0 } else { end };
        } else {
            self.too_long = len;
        }
        first
    }

    pub(super) fn release(&mut self, first: usize, len: usize) {
        let end = first.saturating_add(len).min(self.count);
        if first < end {
            self.free += self.update(first, end, false);
            self.too_long = usize::MAX;
        }
    }

    #[cfg(feature = "diagnostics")]
    pub(super) fn taken(&self, slot: usize) -> Option<bool> {
        (slot < self.count).then(|| self.taken[slot / 64] & (1 << (slot % 64)) != 0)
    }

    fn find(&self, from: usize, to: usize, len: usize) -> Option<usize> {
        if to - from < len {
            return None;
        }
        let mut across = 0;
        for i in from / 64..to.div_ceil(64) {
            let base = i * 64;
            let lo = from.saturating_sub(base);
            let hi = (to - base).min(64);
            let free = !self.taken[i] & mask(lo, hi);
            let prefix = ((free >> lo).trailing_ones() as usize).min(hi - lo);
            if across + prefix >= len {
                return Some(base + lo - across);
            }
            if prefix == hi - lo {
                across += prefix;
                continue;
            }
            if free != 0 && len <= hi - lo {
                // Each bit represents a possible start. Grow the run by
                // intersecting it with a shifted copy, doubling its width
                // until the final step reaches exactly `len`.
                let mut starts = free;
                let mut width = 1;
                while width < len && starts != 0 {
                    let step = width.min(len - width);
                    starts &= starts >> step;
                    width += step;
                }
                if starts != 0 {
                    return Some(base + starts.trailing_zeros() as usize);
                }
            }
            across = (free << (64 - hi)).leading_ones() as usize;
        }
        None
    }

    fn update(&mut self, from: usize, to: usize, taken: bool) -> usize {
        let mut occupied = 0;
        for i in from / 64..to.div_ceil(64) {
            let base = i * 64;
            let mask = mask(from.saturating_sub(base), (to - base).min(64));
            let word = &mut self.taken[i];
            if taken {
                *word |= mask;
            } else {
                occupied += (*word & mask).count_ones() as usize;
                *word &= !mask;
            }
        }
        occupied
    }
}

/// Bits of a nonempty half-open interval within a word.
fn mask(lo: usize, hi: usize) -> u64 {
    (u64::MAX << lo) & (u64::MAX >> (64 - hi))
}

#[cfg(test)]
mod tests {
    use super::DynamicSlots;

    #[test]
    fn word_search_matches_a_slot_by_slot_search() {
        let mut seed = 7u64;
        let mut next = || {
            seed ^= seed << 13;
            seed ^= seed >> 7;
            seed ^= seed << 17;
            seed as usize
        };
        for count in [1, 63, 64, 65, 129, 511] {
            for _ in 0..64 {
                let mut slots = DynamicSlots::new(count);
                let mut taken = vec![false; count];
                let mut cursor = 0;
                for _ in 0..256 {
                    if next() % 3 == 0 {
                        let first = next() % count;
                        let len = next() % (count + 1);
                        slots.release(first, len);
                        taken[first..(first + len).min(count)].fill(false);
                    } else {
                        let len = 1 + next() % count;
                        let can_start = |&first: &usize| {
                            first + len <= count
                                && taken[first..first + len].iter().all(|&bit| !bit)
                        };
                        let expected = (cursor..count).chain(0..cursor).find(can_start);
                        assert_eq!(
                            slots.take(len),
                            expected,
                            "{count} slots, cursor {cursor}, need {len}"
                        );
                        if let Some(first) = expected {
                            taken[first..first + len].fill(true);
                            cursor = (first + len) % count;
                        }
                    }
                    assert_eq!(slots.free, taken.iter().filter(|&&bit| !bit).count());
                }
            }
        }
    }
}
