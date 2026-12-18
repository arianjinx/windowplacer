import Testing
import PlacerCore

struct SplitMix64: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

extension SplitMix64 {
  static let seed: UInt64 = 0x57_1ACE

  mutating func box(minSize: Double, maxSize: Double) -> Box {
    Box(
      x: Double(Int.random(in: -2000...3000, using: &self)), y: Double(Int.random(in: -500...1500, using: &self)),
      width: Double(Int.random(in: Int(minSize)...Int(maxSize), using: &self)),
      height: Double(Int.random(in: Int(minSize)...Int(maxSize), using: &self)))
  }

  mutating func display() -> Display {
    let frame = box(minSize: 800, maxSize: 3000)
    let bar = Double(Int.random(in: 0...40, using: &self))
    let dock = Double(Int.random(in: 0...90, using: &self))
    let visible = Box(x: frame.x, y: frame.y + bar, width: frame.width, height: frame.height - bar - dock)
    return Display(frame: frame, visible: visible)
  }
}

@Suite struct Properties {
  static let cases = 20_000

  @Test func `a placed window is never bigger than its display's visible area`() {
    var rng = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<Self.cases {
      let displays = (0..<Int.random(in: 1...3, using: &rng)).map { _ in rng.display() }
      let window = rng.box(minSize: 1, maxSize: 4000)
      let action = Action.allCases[Int.random(in: 0..<Action.allCases.count, using: &rng)]
      var planner = Planner()
      planner.gap = Double(Int.random(in: 0...20, using: &rng))
      guard let frame = planner.plan(action, pid: 1, window: window, displays: displays) else { continue }
      #expect(frame.width > 0 && frame.height > 0)
      #expect(displays.contains { frame.isInside($0.visible) }, "\(action) \(frame)")
    }
  }

  @Test func `three presses of a half return to the first size`() {
    var rng = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<Self.cases {
      let display = rng.display()
      let half = [Action.leftHalf, .rightHalf, .topHalf, .bottomHalf][Int.random(in: 0..<4, using: &rng)]
      var planner = Planner()
      var window = rng.box(minSize: 100, maxSize: 900)
      var frames: [Box] = []
      for _ in 0..<4 {
        guard let frame = planner.plan(half, pid: 1, window: window, displays: [display]) else { return }
        frames.append(frame)
        window = frame
      }
      #expect(frames[0] == frames[3], "\(half)")
      #expect(Set(frames.prefix(3).map(\.area)).count == 3, "\(half) must change size each press")
    }
  }

  @Test func `thirds always tile the visible width`() {
    var rng = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<Self.cases {
      let area = rng.display().visible
      let parts = [Action.leftThird, .centerThird, .rightThird].map { Placement.steps($0, in: area)[0] }
      #expect(parts[0].x == area.x && parts[0].maxX == parts[1].x)
      #expect(parts[1].maxX == parts[2].x && parts[2].maxX == area.maxX)
      #expect(parts.allSatisfy { $0.y == area.y && $0.height == area.height })
    }
  }

  @Test func `flipping twice returns the box`() {
    var rng = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<Self.cases {
      let box = rng.box(minSize: 1, maxSize: 3000)
      let height = Double(Int.random(in: 600...2000, using: &rng))
      #expect(Space.flipped(Space.flipped(box, primaryHeight: height), primaryHeight: height) == box)
    }
  }

  @Test func `carrying a window to another display keeps it inside that display`() {
    var rng = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<Self.cases {
      let from = rng.display().visible
      let to = rng.display().visible
      let window = rng.box(minSize: 1, maxSize: 4000)
      let moved = Placement.carried(window, from: from, to: to)
      #expect(moved.isInside(to), "\(window) \(from) -> \(to) gave \(moved)")
    }
  }
}
