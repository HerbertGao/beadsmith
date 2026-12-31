import Foundation

extension BeadPatternDto {
    /// Count of grid cells that map to real beads (excludes transparent / empty cells).
    func filledCellCount() -> Int {
        guard cellEmpty.count == cells.count else { return cells.count }
        return cellEmpty.reduce(0) { partial, isEmpty in partial + (isEmpty ? 0 : 1) }
    }

    func isCellEmpty(at index: Int) -> Bool {
        guard index >= 0, index < cells.count, cellEmpty.count == cells.count else { return false }
        return cellEmpty[index]
    }
}

extension Collection where Element == ColorStatDto {
    func totalBeadCount() -> Int {
        reduce(0) { $0 + Int($1.count) }
    }
}