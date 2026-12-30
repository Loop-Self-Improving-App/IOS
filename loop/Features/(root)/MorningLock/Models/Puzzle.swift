/// A multiplication with four answers, one of them right.
nonisolated struct Puzzle: Hashable, Sendable {
    let left: Int
    let right: Int
    let answers: [Int]

    var solution: Int { left * right }

    static func random() -> Puzzle {
        let left = Int.random(in: 3 ... 9)
        let right = Int.random(in: 3 ... 9)
        let solution = left * right
        let wrong = [-8, -2, -1, 1, 2, 7, 10].shuffled().prefix(3).map { solution + $0 }
        return Puzzle(left: left, right: right, answers: (wrong + [solution]).shuffled())
    }
}
