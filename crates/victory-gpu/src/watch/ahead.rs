/// Page ranges already queried for this submission, sorted by start.
/// Each end is the maximum end seen through that entry. This lets a
/// lookup find whether a single queried range covered the request.
#[derive(Default)]
pub(super) struct AheadRanges(Vec<(usize, usize)>);

impl AheadRanges {
    pub(super) const EMPTY: Self = Self(Vec::new());

    pub(super) fn new(mut ranges: Vec<(usize, usize)>) -> Self {
        ranges.sort_unstable_by_key(|range| range.0);
        let mut furthest = 0;
        for (_, end) in &mut ranges {
            furthest = furthest.max(*end);
            *end = furthest;
        }
        Self(ranges)
    }

    pub(super) fn holds(&self, start: usize, end: usize) -> bool {
        let count = self.0.partition_point(|range| range.0 <= start);
        count != 0 && self.0[count - 1].1 >= end
    }

    pub(super) fn extend(&mut self, ranges: Vec<(usize, usize)>) {
        if ranges.is_empty() {
            return;
        }
        // A summarized entry is contained by an original range. Keeping
        // those entries while rebuilding preserves the same coverage.
        let mut all = std::mem::take(&mut self.0);
        all.extend(ranges);
        *self = Self::new(all);
    }

    pub(super) fn clear(&mut self) {
        self.0.clear();
    }

    pub(super) fn is_empty(&self) -> bool {
        self.0.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::AheadRanges;

    #[test]
    fn indexed_coverage_matches_the_single_range_scan() {
        let initial = [(20, 30), (3, 9), (4, 7), (9, 16), (5, 8)];
        let later = [(12, 24), (16, 18), (4, 5), (37, 40)];
        let mut ahead = AheadRanges::new(initial.to_vec());

        let compare = |ahead: &AheadRanges, ranges: &[(usize, usize)]| {
            assert_eq!(ahead.is_empty(), ranges.is_empty());
            for start in 0..=45 {
                for end in start..=46 {
                    let expected = ranges.iter().any(|&(a, b)| a <= start && end <= b);
                    assert_eq!(ahead.holds(start, end), expected, "{start}..{end}");
                }
            }
        };
        compare(&ahead, &initial);
        ahead.extend(later.to_vec());
        compare(&ahead, &[initial.as_slice(), later.as_slice()].concat());
        ahead.clear();
        compare(&ahead, &[]);
        compare(&AheadRanges::EMPTY, &[]);
    }
}
